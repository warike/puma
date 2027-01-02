// The rules between files: what a module may import, who may touch the disk, that pages do not know each other, that
// every adapter has a test, and that nothing is left unused. docs/native-conventions.md explains each.
import { childOfType, declaredTypes, descendants, isName, lineOf, parser } from './swift-tree.mjs';

const KIT = 'packages/PumaKit/Sources';
const LONGEST = 300;

export const RULES = {
  'arch-layer': 'Every module needs a row in LAYERS and in the table in docs/native-conventions.md',
  'arch-import': 'This module may not import that; see the table in docs/native-conventions.md',
  'arch-pure-domain': 'PumaCore is pure rules: no tasks, files, processes or queues',
  'arch-file-io': 'Files are read and written in PumaAdapters and PumaStartup; the rest goes through a port',
  'arch-adapter-test': 'Every public adapter needs a test in PumaAdaptersTests that names it',
  'arch-targets': 'Each Package.swift, Info.plist and project.yml name the same macOS, and the same iOS',
  'mac-only-api': 'A call only the Mac has stands inside #if os(macOS) in code the iPhone shares',
  'sim-no-mic': 'Code built for the iPhone that asks for or opens the microphone also says #if targetEnvironment(simulator): the simulator\'s microphone is the Mac\'s own, and a simulator build never reaches it',
  'debug-only': 'A stand-in for tests (RecordedMicrophone) stands inside #if DEBUG, wherever it is named, so a release build holds none',
  'mac-own-fence': 'A file in a folder of PumaKit only the Mac uses stands whole inside #if os(macOS), so the iPhone build leaves it out',
  'arch-file-length': `A file longer than ${LONGEST} lines does more than one thing`,
  'arch-dead-type': 'Nothing uses this type',
  'ui-feature-isolation': 'Pages do not know each other; a shared part moves to Components or App',
  'ui-component-isolation': 'Components do not know the pages or the app; what they show is handed to them',
};

const PURE = ['Foundation', 'PumaCore'];
const SCREEN = ['SwiftUI', 'Observation', ...PURE];

/** What each folder may import; the longest path that fits counts. The apps get mocks and adapters through Startup only. */
export const LAYERS = [
  { path: `${KIT}/PumaCore/`, allow: ['Foundation'] },
  { path: `${KIT}/PumaAdapters/Speech/`, allow: [...PURE, 'CTinyASR', 'FluidAudio'] },
  { path: `${KIT}/PumaAdapters/Sound/`, allow: [...PURE, 'AVFoundation', 'CoreAudio'] },
  { path: `${KIT}/PumaAdapters/Writing/`, allow: [...PURE, 'FoundationModels'] },
  { path: `${KIT}/PumaAdapters/Meaning/`, allow: [...PURE, 'NaturalLanguage'] },
  { path: `${KIT}/PumaAdapters/Phone/`, allow: [...PURE, 'UIKit', 'AVFoundation'] },
  { path: `${KIT}/PumaAdapters/Mac/`, allow: [...PURE, 'AppKit', 'AVFoundation', 'Carbon.HIToolbox', 'EventKit'] },
  { path: `${KIT}/PumaLink/`, allow: PURE },
  { path: `${KIT}/PumaMocks/`, allow: PURE },
  { path: `${KIT}/PumaUI/Theme/`, allow: ['SwiftUI', 'AppKit', 'UIKit'] },
  { path: `${KIT}/PumaUI/Components/`, allow: [...SCREEN, 'AppKit', 'UIKit'] },
  { path: `${KIT}/PumaUI/Features/`, allow: SCREEN },
  { path: `${KIT}/PumaUI/App/Models/`, allow: ['Observation', ...PURE] },
  // The signposts the bench reads (docs/bench.md): the one file of the models that may import os.
  { path: `${KIT}/PumaUI/App/Models/Signposts.swift`, allow: ['Observation', ...PURE, 'os'] },
  { path: `${KIT}/PumaUI/App/Shell/`, allow: [...SCREEN, 'AppKit'] },
  { path: `${KIT}/PumaStartup/`, allow: [...PURE, 'PumaUI', 'PumaAdapters', 'PumaLink'] },
  { path: `${KIT}/PumaCheck/`, allow: [...PURE, 'AppKit', 'PumaUI', 'PumaAdapters', 'PumaMocks', 'PumaStartup'] },
  { path: 'apps/', allow: ['AppKit', 'SwiftUI', 'PumaUI', 'PumaStartup'] },
  { path: 'apps/ios/', allow: ['UIKit', 'SwiftUI', 'PumaUI', 'PumaStartup'] },
  { path: 'apps/ios/Tests/', allow: ['XCTest', 'Foundation'] },
  // The keyboard: the shared files and the pages, never the speech or the sound (ADR 0005).
  { path: 'apps/ios/Keyboard/', allow: ['UIKit', 'SwiftUI', 'PumaUI', 'PumaLink'] },
];

const IMPORT = /^(?:@\w+\s+)*import\s+(?:(?:struct|enum|class|protocol|func)\s+)?([\w.]+)/;
const STORAGE = /\b(FileManager|FileHandle)\b|\.write\(\s*to:/;
const IMPURE = /\bTask\s*[{(]|\b(Process|DispatchQueue|URLSession|NSLog)\b/;
const STORES = ['PumaAdapters', 'PumaLink', 'PumaStartup', 'PumaCheck'].map((module) => `${KIT}/${module}/`);
/** What only macOS has. The folders that are the Mac's own may use it freely. */
const MAC_ONLY = /^import (AppKit|Carbon|CoreAudio|EventKit)\b|\bNS(Color|Font|Image|Window|Panel|View|Application|Workspace|Pasteboard|Screen|Event|Menu|MenuItem|Hosting\w*|Appearance|Toolbar|Cursor|RunningApplication)\b|\.onExitCommand\b|\.radioGroup\b|\.borderlessButton\b|\bCGEvent\w*|\bAXIsProcessTrusted|\bProcess\(\)/;
const MAC_OWN = [`${KIT}/PumaAdapters/Mac/`, `${KIT}/PumaCheck/`, 'apps/macos/'];
/** What asks for the microphone or opens it. `RoundButton(.record, …, size: .record)` is the red dot of a button and its size, and opens nothing. */
const MICROPHONE = /\brequestRecordPermission\b|\brecordPermission\b|\.inputNode\b|\.playAndRecord\b|(?<!\bRoundButton\(\s*|\bsize:\s*)\.record\b\s*[,)]/;
/** Stand-ins for tests that the apps reach only in a build for development. */
const DEBUG_ONLY = /\bRecordedMicrophone\b/;
/** In a Mac folder, and the iPhone's too: the notes are kept in files the same way on both. */
const SHARED_IN_MAC = [`${KIT}/PumaAdapters/Mac/NoteFolder.swift`];

/** What is wrong with one file for where it stands. */
export function lintPlace(source, path) {
  const layer = LAYERS.filter((row) => path.startsWith(row.path)).sort((a, b) => b.path.length - a.path.length)[0];
  if (!layer) return [{ line: 1, rule: 'arch-layer', message: RULES['arch-layer'] }];
  const findings = [], lines = source.split('\n');
  const report = (line, rule, detail = '') => findings.push({ line, rule, message: detail ? `${RULES[rule]}: ${detail}` : RULES[rule] });
  if (lines.length > LONGEST) report(1, 'arch-file-length', `${lines.length}`);
  const fences = [];  // for each open #if: true while its branch is the Mac's only
  const debug = [];  // for each open #if: true while its branch is a build for development's only
  const isShared = !MAC_OWN.some((own) => path.startsWith(own));
  const body = source.trim();
  if (!isShared && path.startsWith(`${KIT}/`) && !SHARED_IN_MAC.includes(path) && !(body.startsWith('#if os(macOS)') && body.endsWith('#endif'))) report(1, 'mac-own-fence');
  const isMacOnly = !isShared || (body.startsWith('#if os(macOS)') && body.endsWith('#endif'));
  const reaches = lines.findIndex((text) => MICROPHONE.test(text));
  if (!isMacOnly && !path.includes('/Tests/') && reaches >= 0 && !source.includes('#if targetEnvironment(simulator)')) report(reaches + 1, 'sim-no-mic');
  lines.forEach((text, index) => {
    const directive = text.trim();
    if (directive.startsWith('#if')) {
      fences.push(/^#if os\(macOS\)\s*$/.test(directive));
      debug.push(/^#if DEBUG\s*$/.test(directive));
    } else if (directive.startsWith('#else') || directive.startsWith('#elseif')) {
      fences.splice(-1, 1, false);
      debug.splice(-1, 1, false);
    } else if (directive.startsWith('#endif')) {
      fences.pop();
      debug.pop();
    }
    const bare = directive.startsWith('//') ? '' : directive.replace(/"(?:[^"\\]|\\.)*"/g, '""');
    const said = directive.startsWith('//') ? '' : directive.replace(/"(?:[^"\\]|\\.)*"/g, '""').replace(/\/\/.*$/, '');
    if (!path.includes('/Tests/') && !debug.includes(true) && DEBUG_ONLY.test(said)) report(index + 1, 'debug-only', said.match(DEBUG_ONLY)[0]);
    if (isShared && !fences.includes(true) && MAC_ONLY.test(bare)) report(index + 1, 'mac-only-api', bare.match(MAC_ONLY)[0]);
    const imported = IMPORT.exec(text.trim())?.[1];
    if (imported && !layer.allow.includes(imported)) report(index + 1, 'arch-import', imported);
    if (/^@_exported\b/.test(text.trim())) report(index + 1, 'arch-import', `${imported}: a module passes on no import of its own`);
    const code = text.trim().startsWith('//') ? '' : text.replace(/"(?:[^"\\]|\\.)*"/g, '""');
    if (path.startsWith(`${KIT}/PumaCore/`) && IMPURE.test(code)) report(index + 1, 'arch-pure-domain');
    if (!STORES.some((store) => path.startsWith(store)) && STORAGE.test(code)) report(index + 1, 'arch-file-io');
  });
  return findings;
}

/** Which folder of the interface a file stands in: a page, `Components`, `App`, or null. */
function roomOf(path) {
  const inside = path.split('/PumaUI/')[1]?.split('/');
  if (!inside) return null;
  return inside[0] === 'Features' ? inside[1] : inside[0];
}

/** Pages that name each other, components that name a page or a model, and types that neither a file nor a test names. */
export async function lintTypes(files, tests = '') {
  const parse = await parser(), owners = new Map(), parsed = [];
  for (const { path, source } of files) {
    const tree = parse.parse(source), types = declaredTypes(tree);
    parsed.push({ path, tree, own: new Set(types.map(({ name }) => name)) });
    for (const { name, node, isPrivate } of types) owners.set(name, { path, room: roomOf(path), line: lineOf(node), isPrivate, uses: 0 });
  }
  const findings = [];
  for (const { path, tree, own } of parsed) {
    const room = roomOf(path), seen = new Set();
    for (const node of descendants(tree.rootNode)) {
      const owner = isName(node) ? owners.get(node.text) : undefined;
      if (!owner) continue;
      const isDeclaration = owner.path === path && lineOf(node) === owner.line;
      const isExtension = node.parent?.type === 'user_type' && node.parent.parent?.type === 'class_declaration' && childOfType(node.parent.parent, 'user_type')?.equals?.(node.parent);
      if (!isDeclaration && !isExtension) owner.uses += 1;
      if (own.has(node.text) || !room || !owner.room || owner.room === room || room === 'App') continue;
      const isPage = owner.room !== 'App' && owner.room !== 'Components' && owner.room !== 'Theme';
      const rule = room === 'Components' || room === 'Theme' ? (isPage || owner.room === 'App' ? 'ui-component-isolation' : null) : isPage ? 'ui-feature-isolation' : null;
      const key = `${lineOf(node)}:${node.text}`;
      if (!rule || seen.has(key)) continue;
      seen.add(key);
      findings.push({ path, line: lineOf(node), rule, message: `${RULES[rule]}: ${node.text} (${owner.room})` });
    }
  }
  for (const [name, { path, line, uses }] of owners) {
    if (uses === 0 && !new RegExp(`\\b${name}\\b`).test(tests)) findings.push({ path, line, rule: 'arch-dead-type', message: `${RULES['arch-dead-type']}: ${name}` });
  }
  return findings;
}

/** Public adapters that no test names. */
export function untestedAdapters(files, tests) {
  return files.filter(({ path }) => path.includes('/PumaAdapters/')).flatMap(({ path, source }) =>
    [...source.matchAll(/^public (?:final )?(?:struct|class|actor|enum) (\w+)/gm)].map((match) => match[1])
      .filter((type) => !new RegExp(`\\b${type}\\b`).test(tests))
      .map((type) => ({ path, line: 1, rule: 'arch-adapter-test', message: `${RULES['arch-adapter-test']}: ${type}` })));
}

/** Where each manifest names the system it needs, for each system. */
const TARGETS = {
  macOS: [/\.macOS\(\.v(\d+)\)/, /LSMinimumSystemVersion<\/key>\s*<string>(\d+)/],
  iOS: [/\.iOS\(\.v(\d+)\)/, /^\s*iOS:\s*"?(\d+)/m],
};

/** The system each manifest names; one finding for each that differs from the first. */
export function targetFindings(manifests, system = 'macOS') {
  const versions = manifests.map(({ path, source }) => ({
    path, version: TARGETS[system].map((form) => source.match(form)?.[1]).find(Boolean),
  }));
  return versions.filter(({ version }) => !version || version !== versions[0].version)
    .map(({ path, version }) => ({ path, line: 1, rule: 'arch-targets', message: `${RULES['arch-targets']}: ${version ?? 'none'}` }));
}
