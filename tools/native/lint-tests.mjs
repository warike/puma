// The rules for the tests themselves: a test drives time, so a slow Mac cannot turn it red, and never opens the
// microphone nor shows a window, so it asks the person at the Mac nothing and shows them nothing. docs/native-conventions.md explains each.

export const RULES = {
  'test-fixed-wait': 'A test drives time, or waits for something to happen with `settle`; it never sleeps a fixed time',
  'test-no-mic': 'A test never opens the real microphone nor asks for it: macOS would ask the person at the Mac. Feed it sound or a list',
  'test-own-window': 'A test makes a window only through `Unseen.window`, and the app\'s own windows only with `isUnseen: true`: any other shows in Mission Control, or on the screen',
  'test-shared-board': 'A test or the walk copies onto a pasteboard of its own, `NSPasteboard.withUniqueName()`: a fixed name, or the general board, is shared with every other run on the Mac and with the person at it',
  'walk-launch': 'The phone walk and its bench start Puma in one place, `PhoneWalk.puma(hearing:)`, so every case launches it with the same arguments, the first start finished among them',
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

// Swift with its comments and the words of its strings turned to spaces, in one pass, so each is read as Swift reads it:
// a `//` inside a block comment or a string, nested block comments, raw `#"…"#` and `"""` strings. Line breaks stay, so a
// match keeps its line, and the code interpolated in a string stays: of `"at \(a.b())"` it keeps `a.b()`.
export function codeOf(source) {
  const stack = [];
  const blank = (text) => text.replace(/[^\n]/g, ' ');
  let out = '';
  for (let at = 0; at < source.length;) {
    const mode = stack[stack.length - 1];
    if (mode?.kind === 'line') {
      if (source[at] === '\n') stack.pop();
      out += blank(source[at]); at += 1; continue;
    }
    if (mode?.kind === 'block') {
      if (source.startsWith('/*', at)) { mode.depth += 1; out += '  '; at += 2; continue; }
      if (source.startsWith('*/', at)) { mode.depth -= 1; if (!mode.depth) stack.pop(); out += '  '; at += 2; continue; }
      out += blank(source[at]); at += 1; continue;
    }
    if (mode?.kind === 'string') {
      const close = (mode.multi ? '"""' : '"') + mode.hashes, escape = `\\${mode.hashes}`;
      if (source.startsWith(close, at)) { stack.pop(); out += blank(close); at += close.length; continue; }
      if (source.startsWith(`${escape}(`, at)) { stack.push({ kind: 'code', depth: 1 }); out += blank(`${escape}(`); at += escape.length + 1; continue; }
      if (source.startsWith(escape, at)) { out += blank(source.slice(at, at + escape.length + 1)); at += escape.length + 1; continue; }
      if (source[at] === '\n' && !mode.multi) stack.pop();
      out += blank(source[at]); at += 1; continue;
    }
    if (source.startsWith('//', at)) { stack.push({ kind: 'line' }); continue; }
    if (source.startsWith('/*', at)) { stack.push({ kind: 'block', depth: 1 }); out += '  '; at += 2; continue; }
    const opening = /^(#*)("""|")/.exec(source.slice(at, at + 12));
    if (opening) { stack.push({ kind: 'string', hashes: opening[1], multi: opening[2] === '"""' }); out += blank(opening[0]); at += opening[0].length; continue; }
    if (mode?.kind === 'code' && source[at] === '(') mode.depth += 1;
    if (mode?.kind === 'code' && source[at] === ')') {
      mode.depth -= 1;
      if (!mode.depth) { stack.pop(); out += ' '; at += 1; continue; }
    }
    out += source[at]; at += 1;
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
  String.raw`\bAVAudioRecorder\b`, String.raw`\bAVCaptureDeviceInput\b`, String.raw`(?<!\bis\s+|\bas[?!]?\s+)\bMicrophone\b`,
  // The app's own ways of asking, named or kept, and any source but the call's: only what is known safe is let through.
  String.raw`\baskForMicrophone\b`, String.raw`\baskEarly\b`, String.raw`\.source\b(?!\s*\(\s*for:\s*\.call\s*[,)])`,
  // Core Audio's own ways to capture input.
  String.raw`\bAudioQueueNewInput\b`, String.raw`\bkAudioOutputUnitProperty_EnableIO\b`, String.raw`\bAudioDeviceStart\b`,
  // The phone's real desk, which opens the input: a test never holds one, so it cannot hand one on.
  String.raw`\bEngineDesk\b`,
].join('|'));
/** The one way a test may name the room's source: asking what kind it is, which builds it and never starts it. */
const KIND_ONLY = /^\s*#expect\(\s*[\w.()]*\.source\s*\(\s*for:\s*\.room\b[^)]*\)\s+is\s+\w+\s*\)\s*$/;
/** The one way a test may name the real desk: asking where it runs, which makes one, opens nothing and keeps none. */
const PLACE_ONLY = /^\s*#expect\(\s*await\s+EngineDesk\s*\(\s*onChange:\s*\{\s*\}\s*\)\s*\.isOffTheMainThread\(\)\s*\)\s*$/;

/** The room's source asked of a name: `sound.source(for: .room`. */
const ROOM_OF = /\b(\w+)\s*\.source\s*\(\s*for:\s*\.room\b/g;

/** Where the parentheses or braces opened at `at` close, or -1. */
function closing(code, at) {
  const open = code[at], close = open === '(' ? ')' : '}';
  for (let depth = 0, index = at; index < code.length; index += 1) {
    depth += code[index] === open ? 1 : code[index] === close ? -1 : 0;
    if (depth === 0) return index;
  }
  return -1;
}

/** The text of each `PhoneSound(…)` call in `code`, its parentheses included, and whether a trailing closure follows. */
function phoneSoundsIn(code) {
  return [...code.matchAll(/\bPhoneSound\s*(?:\.init\s*)?\(/g)].map((match) => {
    const open = match.index + match[0].length - 1, end = closing(code, open);
    return { args: end < 0 ? '' : code.slice(open + 1, end), trailing: end >= 0 && /^\s*\{/.test(code.slice(end + 1)) };
  });
}

/** The arguments at the top of an argument list, as `{ label, text }`. */
function argumentsAt(args) {
  const parts = [];
  let depth = 0, from = 0;
  for (let index = 0; index <= args.length; index += 1) {
    const char = args[index];
    if (index === args.length || (char === ',' && depth === 0)) {
      const text = args.slice(from, index), label = /^\s*(\w+)\s*:(?!:)/.exec(text)?.[1] ?? null;
      parts.push({ label, text });
      from = index + 1;
    } else depth += '([{'.includes(char) ? 1 : ')]}'.includes(char) ? -1 : 0;
  }
  return parts;
}

/**
 * A `PhoneSound` handed a desk by the label `desk:`, written out there as a closure, so it never builds the real one
 * (`EngineDesk`, which no test may hold). A desk kept in a name, or none, is not known safe.
 */
const isHandedADesk = ({ args, trailing }) => !trailing
  && argumentsAt(args).some(({ label, text }) => label === 'desk' && /^\s*desk\s*:\s*\{[\s\S]*\}\s*$/.test(text) && !/\bEngineDesk\b/.test(text));

/** A function of the file, `func name(…) -> PhoneSound { … }`, whose every `PhoneSound` it builds is handed a desk. */
function buildsHandedSounds(code, name) {
  const declarations = [...code.matchAll(new RegExp(String.raw`\bfunc\s+${name}\s*\(`, 'g'))];
  return declarations.length > 0 && declarations.every((match) => {
    const parameters = closing(code, match.index + match[0].length - 1);
    const head = /^\s*(?:async\s+)?(?:throws\s+)?->\s*PhoneSound\s*\{/.exec(code.slice(parameters + 1));
    if (parameters < 0 || !head) return false;
    const open = parameters + head[0].length, body = code.slice(open + 1, closing(code, open));
    const built = phoneSoundsIn(body);
    return built.length > 0 && built.every(isHandedADesk) && !/\bEngineDesk\b/.test(body);
  });
}

/**
 * Every way Swift declares a name: `let`/`var`, a later name of their list, a tuple or a `case` pattern, a parameter or
 * a label, a closure's or a loop's name.
 */
const declarations = (name) => new RegExp([String.raw`\bcase\b[^=:{\n]*\b${name}\b`, String.raw`\b(?:let|var)\s*\([^=]*?\b${name}\b`,
  String.raw`\b(?:let|var)\s+${name}\b`, String.raw`,\s*${name}\s*(?::[^=,\n]*)?=(?!=)`, String.raw`\b${name}\s*:(?!:)`,
  String.raw`\b${name}\s*(?:,[\w\s,]*)?\)?\s+in\b`].join('|'), 'g');

/**
 * Whether a call of `name` can only be the file's function: anything else the file names so (a closure, a property, a
 * parameter) would be called instead. A `PhoneSound` of that name cannot be called, so `let name = name(…)` and a
 * parameter `name: PhoneSound` may stand beside it.
 */
function isOnlyAFunction(code, name) {
  const result = new RegExp(String.raw`^let\s+${name}\s*(?::\s*PhoneSound\s*)?=\s*(?:try\s+)?(?:await\s+)?${name}\s*\(`);
  const parameter = new RegExp(String.raw`^${name}\s*:\s*PhoneSound\s*[,)]`);
  return [...code.matchAll(declarations(name))].every((match) => result.test(code.slice(match.index)) || parameter.test(code.slice(match.index)));
}

/**
 * Whether the name at `at` stands for a `PhoneSound` the test handed a desk: the nearest declaration of the name before
 * it is a `let`, in a scope still open there, built as `PhoneSound(…, desk: …)` or by a function of the file that builds
 * only such. A `var`, a parameter, a closure's name or any other building is not known safe, so it stays found.
 */
function isHandedSound(code, name, at) {
  const nearest = [...code.slice(0, at).matchAll(declarations(name))].at(-1);
  if (!nearest || !nearest[0].startsWith('let')) return false;
  let depth = 0;
  for (let index = nearest.index; index < at; index += 1) {
    depth += code[index] === '{' ? 1 : code[index] === '}' ? -1 : 0;
    if (depth < 0) return false;
  }
  const built = new RegExp(String.raw`^let\s+${name}\s*(?::\s*PhoneSound\s*)?=\s*(?:try\s+)?(?:await\s+)?(\w+)\s*\(`).exec(code.slice(nearest.index));
  if (!built) return false;
  if (built[1] !== 'PhoneSound') return isOnlyAFunction(code, built[1]) && buildsHandedSounds(code, built[1]);
  const [sound] = phoneSoundsIn(code.slice(nearest.index + built[0].lastIndexOf('PhoneSound')));
  return sound !== undefined && isHandedADesk(sound);
}

/**
 * Tests that open the real microphone or ask for it. No list and no waiver: a test feeds sound or a list of devices.
 * The room's source of a `PhoneSound` the same file handed a desk (`isHandedSound`) is let through: its input is the
 * test's own desk, never the engine's.
 */
export function microphoneUse(files) {
  const everywhere = new RegExp(MICROPHONE.source, 'g');
  return files.flatMap(({ path, source }) => {
    // The whole file at once, without comments and strings: a call split over lines is still one call.
    const raw = source.split('\n');
    const lines = codeOf(source).split('\n').map((text, index) => (KIND_ONLY.test(raw[index]) || PLACE_ONLY.test(raw[index]) ? '' : text));
    const starts = lines.reduce((all, text, index) => [...all, index ? all[index - 1] + lines[index - 1].length + 1 : 0], []);
    const found = new Map();
    const code = lines.join('\n');
    // A name in backticks is the same name: `sound` and \`sound\` are one.
    const names = code.replaceAll('`', ' ');
    const handed = new Set([...names.matchAll(ROOM_OF)].filter((room) => isHandedSound(names, room[1], room.index))
      .map((room) => room.index + room[0].indexOf('.source')));
    for (const match of code.matchAll(everywhere)) {
      if (handed.has(match.index)) continue;
      const line = starts.findLastIndex((start) => start <= match.index) + 1;
      if (!found.has(line)) found.set(line, match[0].replace(/\s+/g, ' '));
    }
    return [...found].map(([line, what]) => ({ path, line, rule: 'test-no-mic', message: `${RULES['test-no-mic']}: ${what}` }));
  });
}

/**
 * A window of AppKit made by hand: `NSWindow(`, `NSPanel.init(`, `let w: NSWindow? = .init(`, a bare `.init(contentRect:`
 * handed to a window's name, or a window of the test's own, `class Mine: NSWindow`.
 */
const RAW_WINDOW = new RegExp([String.raw`\b(?:NSWindow|NSPanel)\s*(?:\.init\s*)?\(`, String.raw`:\s*(?:NSWindow|NSPanel)\s*[?!]?\s*=\s*\.init\s*\(`,
  String.raw`\.init\s*\(\s*(?:contentRect|contentViewController)\s*:`, String.raw`\b(?:class|struct|extension)\s+\w+\s*:\s*(?:[\w.]+\s*,\s*)*(?:AppKit\.)?(?:NSWindow|NSPanel)\b`].join('|'), 'g');
/** The app's own windows, and the shell that makes them: each says it is unseen, written out. */
const APP_WINDOW = /\b(?:FloatingPanel|PageWindow|IslandWindow|AppShell)\s*(?:\.init\s*)?\(/g;

/**
 * Windows a test makes outside `Unseen`, the one way to keep one from the person at the Mac: a window of AppKit made by
 * hand, or one of the app's own not told `isUnseen: true`. No list and no waiver.
 */
export function ownWindows(files) {
  return files.flatMap(({ path, source }) => {
    const code = codeOf(source), lineAt = (index) => code.slice(0, index).split('\n').length;
    const raw = [...code.matchAll(RAW_WINDOW)].map((match) => match.index);
    const app = [...code.matchAll(APP_WINDOW)].filter((match) => {
      const open = match.index + match[0].length - 1, args = code.slice(open + 1, Math.max(open + 1, closing(code, open)));
      return !argumentsAt(args).some(({ label, text }) => label === 'isUnseen' && /^\s*isUnseen\s*:\s*true\s*$/.test(text));
    }).map((match) => match.index);
    const lines = new Set([...raw, ...app].map(lineAt));
    return [...lines].sort((a, b) => a - b).map((line) => ({ path, line, rule: 'test-own-window', message: RULES['test-own-window'] }));
  });
}

// A name written out: `NSPasteboard(name: "x")`, `.init("x")`, `NSPasteboard.Name("x")`, `.init(rawValue: "x")`; a name with `\(` in it is new each run.
const FIXED_NAME = /(?:NSPasteboard\s*\(\s*name:|(?:\.init|NSPasteboard\.Name)\s*\()\s*(?:rawValue:\s*)?"(?:[^"\\]|\\[^(])*"/;
const GENERAL = /NSPasteboard\.general\b/;

/** Pasteboards that another run, or the person at the Mac, shares: one of a fixed name, or the general one. */
export function sharedBoards(files) {
  const findings = [];
  for (const { path, source } of files) {
    source.split('\n').forEach((text, index) => {
      if (!text.trim().startsWith('//') && (GENERAL.test(text) || (text.includes('NSPasteboard') && FIXED_NAME.test(text)))) findings.push({ path, line: index + 1, rule: 'test-shared-board', message: RULES['test-shared-board'] });
    });
  }
  return findings;
}

/** The one file of the phone's walk that names Puma's launch arguments. */
export const WALK_LAUNCH = 'apps/ios/Tests/PhoneWalk.swift';
const LAUNCH = /\.launch(?:Arguments|Environment)\b|XCUIApplication\s*\(\s*bundleIdentifier:\s*(?:PhoneWalk\.app\b|"tech\.warike\.puma")/;

/** Puma started by a case of the walk or the bench on its own, with arguments of its own, past `PhoneWalk.puma`. */
export function walkLaunches(files) {
  const findings = [];
  for (const { path, source } of files) {
    if (path === WALK_LAUNCH) continue;
    source.split('\n').forEach((text, index) => {
      if (!text.trim().startsWith('//') && LAUNCH.test(text)) findings.push({ path, line: index + 1, rule: 'walk-launch', message: RULES['walk-launch'] });
    });
  }
  return findings;
}
