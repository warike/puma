// The rules for the tests themselves: a test drives time, so a slow Mac cannot turn it red. docs/native-conventions.md
// explains each.

export const RULES = {
  'test-fixed-wait': 'A test drives time, or waits for something to happen with `settle`; it never sleeps a fixed time',
};

const TESTS = 'packages/PumaKit/Tests';

/**
 * The waits that stay, each with why: a file, or a declaration in it named by its enclosing types and functions.
 * A wait that proves nothing is missing; one older than the rule is named as such, to be driven when its test is next
 * touched. An entry that matches no wait any more is found too, so the list only shrinks.
 */
export const WAITS = [
  { path: `${TESTS}/PumaUITests/PointerBench.swift`, why: 'a bench: it paces the pointer as a person moves it, and measures' },
  { path: `${TESTS}/PumaUITests/ButtonTests.swift`, in: 'Stage.draw', why: 'lets AppKit lay out the windows; it shows nothing by itself' },
  { path: `${TESTS}/PumaAdaptersTests/AdapterTests.swift`, in: 'OwnAggregate.id',
    why: 'waits up to 5 s for the device macOS makes, in a test trait that cannot await; it proves the device is there, not that it is not' },
  ...[
    ['PumaUITests/ConnectTests.swift', 'ConnectTests.disconnectOrOffAndNothingIsSentAnyMore'],
    ['PumaUITests/ConnectTests.swift', 'ConnectTests.anOldLookThatEndsAfterAReconnectChangesNothing'],
    ['PumaUITests/ModelTests.swift', 'AfterCallTests.aDeletedNoteStaysDeleted'],
    ['PumaUITests/MicrophoneTests.swift', 'MicrophoneTests.told'],
    ['PumaUITests/MicrophoneTests.swift', 'MicrophoneTests.itGoesAwayByItselfButNotUnderThePointer'],
  ].map(([path, name]) => ({ path: `${TESTS}/${path}`, in: name, why: 'older than the rule: waits a fixed time to show that nothing happened' })),
];

const SLEEP = /\b(?:Task\.sleep|Thread\.sleep|usleep)\s*\(/;
const MODIFIER = String.raw`(?:private|fileprivate|public|internal|static|final|nonisolated(?:\(unsafe\))?|mutating|override)\s+`;
const DECLARATION = new RegExp(String.raw`^(\s*)(?:${MODIFIER})*(?:func|var|let|enum|struct|class|actor|extension)\s+(\w+)`);

/** The line without its attributes, however deep their parentheses: `@Test(.timeLimit(.minutes(1))) func a()` is `func a()`. */
function withoutAttributes(line) {
  let out = '', at = 0;
  while (at < line.length) {
    const attribute = /^@\w+\s*/.exec(line.slice(at));
    if (!attribute) { out += line[at]; at += 1; continue; }
    at += attribute[0].length;
    if (line[at] !== '(') continue;
    for (let depth = 0; at < line.length; at += 1) {
      depth += line[at] === '(' ? 1 : line[at] === ')' ? -1 : 0;
      if (depth === 0) { at += 1; break; }
    }
    while (line[at] === ' ') at += 1;
  }
  return out;
}

/** The declarations a line stands in, outermost first, as `Type.function`. */
function enclosing(lines, index) {
  const names = [];
  let indent = /^\s*/.exec(lines[index])[0].length;
  for (let at = index; at >= 0 && indent > 0; at -= 1) {
    const found = DECLARATION.exec(withoutAttributes(lines[at]));
    if (!found || (at !== index && found[1].length >= indent)) continue;
    names.unshift(found[2]);
    indent = found[1].length;
  }
  return names.join('.');
}

/** Fixed waits in the tests that `waits` does not name, and entries of `waits` that name no wait. */
export function fixedWaits(files, waits = WAITS) {
  const findings = [], used = new Set();
  for (const { path, source } of files) {
    const lines = source.split('\n');
    lines.forEach((text, index) => {
      if (text.trim().startsWith('//') || !SLEEP.test(text.replace(/"(?:[^"\\]|\\.)*"/g, '""'))) return;
      const name = enclosing(lines, index), wait = waits.find((entry) => entry.path === path && (!entry.in || entry.in === name));
      if (wait) used.add(wait);
      else findings.push({ path, line: index + 1, rule: 'test-fixed-wait', message: `${RULES['test-fixed-wait']}: ${name || 'at the top'}` });
    });
  }
  for (const wait of waits.filter((entry) => !used.has(entry))) {
    findings.push({ path: wait.path, line: 1, rule: 'test-fixed-wait', message: `nothing waits in ${wait.in ?? 'this file'} any more: take it out of WAITS in tools/native/lint-tests.mjs` });
  }
  return findings;
}
