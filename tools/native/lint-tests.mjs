// The rules for the tests themselves: a test drives time, so a slow Mac cannot turn it red, and never opens the
// microphone, so it asks the person at the Mac nothing. docs/native-conventions.md explains each.

export const RULES = {
  'test-fixed-wait': 'A test drives time, or waits for something to happen with `settle`; it never sleeps a fixed time',
  'test-no-mic': 'A test never opens the real microphone nor asks for it: macOS would ask the person at the Mac. Feed it sound or a list',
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

/** A line of Swift with the words of its strings left out, but not the code interpolated in them: of `"at \(a.b())"` it keeps `a.b()`. */
export function codeOf(line) {
  let out = '', inString = false, depth = 0;
  for (let at = 0; at < line.length; at += 1) {
    const char = line[at];
    if (inString && depth === 0) {
      if (char === '\\' && line[at + 1] === '(') { depth = 1; at += 1; }
      else if (char === '\\') at += 1;
      else if (char === '"') { inString = false; out += char; }
      continue;
    }
    if (!inString && char === '/' && line[at + 1] === '/') break;
    if (char === '"' && depth === 0) inString = true;
    else if (inString && char === '(') depth += 1;
    else if (inString && char === ')') depth -= 1;
    out += char;
  }
  return out;
}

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
      if (text.trim().startsWith('//') || !SLEEP.test(codeOf(text))) return;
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

/** What opens the real microphone, or asks for it: the system's ways, and the app's own `Microphone` and the room's source. */
const MICROPHONE = new RegExp([
  String.raw`\.inputNode\b`, String.raw`\brequestRecordPermission\b`, String.raw`\brequestAccess\s*\(\s*for:\s*\.audio\b`,
  String.raw`\bAVCaptureDevice\.requestAccess\b`, String.raw`\.playAndRecord\b`, String.raw`\bsetCategory\s*\(\s*\.record\b`,
  String.raw`\bAVAudioRecorder\b`, String.raw`\bAVCaptureDeviceInput\b`, String.raw`\bMicrophone\s*\(`,
  // The app's own ways of asking, and any source of the room: however it is kept, it can be started later.
  String.raw`\baskForMicrophone\s*\(`, String.raw`\baskEarly\s*\(`, String.raw`\.source\s*\(\s*for:\s*\.room\b`,
].join('|'));
/** The one way a test may name the room's source: asking what kind it is, which builds it and never starts it. */
const KIND_ONLY = /^\s*#expect\(\s*[\w.()]*\.source\s*\(\s*for:\s*\.room\b[^)]*\)\s+is\s+\w+\s*\)\s*$/;

/** Tests that open the real microphone or ask for it. No list and no waiver: a test feeds sound or a list of devices. */
export function microphoneUse(files) {
  const everywhere = new RegExp(MICROPHONE.source, 'g');
  return files.flatMap(({ path, source }) => {
    // The whole file at once, without comments and strings: a call split over lines is still one call.
    const lines = source.split('\n').map((text) => (text.trim().startsWith('//') || KIND_ONLY.test(text) ? '' : codeOf(text)));
    const starts = lines.reduce((all, text, index) => [...all, index ? all[index - 1] + lines[index - 1].length + 1 : 0], []);
    const found = new Map();
    const code = lines.join('\n').replace(/\/\*[\s\S]*?\*\//g, (comment) => comment.replace(/[^\n]/g, ' '));
    for (const match of code.matchAll(everywhere)) {
      const line = starts.findLastIndex((start) => start <= match.index) + 1;
      if (!found.has(line)) found.set(line, match[0].replace(/\s+/g, ' '));
    }
    return [...found].map(([line, what]) => ({ path, line, rule: 'test-no-mic', message: `${RULES['test-no-mic']}: ${what}` }));
  });
}
