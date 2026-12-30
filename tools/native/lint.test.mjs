// Every rule has a form it finds and a form it lets through; without both, a rule may be silent or wrong.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import * as arch from './lint-arch.mjs';
import * as ui from './lint-ui.mjs';

const KIT = 'packages/PumaKit/Sources';
const SCREEN = `${KIT}/PumaUI/Features/Library/Page.swift`, COMPONENT = `${KIT}/PumaUI/Components/Part.swift`;
const MODEL = `${KIT}/PumaUI/App/Models/Model.swift`, ADAPTER = `${KIT}/PumaAdapters/Mac/Thing.swift`, CORE = `${KIT}/PumaCore/Rule.swift`;
const CONVENTIONS = readFileSync(new URL('../../docs/native-conventions.md', import.meta.url), 'utf8');

const view = (body) => `struct Page: View {\n  var body: some View {\n    ${body}\n  }\n}`;
const inClass = (body) => `final class Model {\n  func start() {\n    ${body}\n    done()\n  }\n}`;

/** rule: [where, the form it finds, the form it lets through] */
const FIXTURES = {
  'fixed-size': [COMPONENT, view('Text("a").frame(width: 40)'), view('Text("a").frame(width: Metrics.control)')],
  'font-token': [COMPONENT, view('Text("a").font(.system(size: 13))'), view('Text("a").font(Typeface.body)')],
  'spacing-token': [COMPONENT, view('HStack(spacing: 8) { Text("a") }'), view('HStack(spacing: Space.s) { Text("a").padding(0) }')],
  'radius-token': [COMPONENT, view('RoundedRectangle(cornerRadius: 8)'), view('RoundedRectangle(cornerRadius: Metrics.radius)')],
  'opacity-token': [COMPONENT, view('Text("a").opacity(0.4)'), view('Text("a").opacity(isOn ? Opacity.pressed : 1)')],
  'effect-token': [COMPONENT, view('Text("a").shadow(radius: 4)'), view('Text("a").shadow(radius: Shadow.card)')],
  'motion-token': [COMPONENT, view('Text("a").animation(.easeOut(duration: 0.2), value: isOn)'), view('Text("a").animation(.easeOut(duration: Motion.quick), value: isOn)')],
  'raw-color': [COMPONENT, view('Text("a").foregroundStyle(Color.red)'), view('Text("a").foregroundStyle(Palette.ink)')],
  'raw-look': [SCREEN, view('Text("a").foregroundStyle(Palette.ink)'), view('Text("a").textStyle(.body)')],
  'raw-button': [SCREEN, view('Button("Go") { go() }'), view('Button("Go") { go() }.buttonStyle(.filled())')],
  'raw-divider': [SCREEN, view('Divider()'), view('Hairline()')],
  'raw-hover': [SCREEN, view('Text("a").onHover { isOn = $0 }'), view('Text("a").onPoint { isOn = $0 }')],
  'raw-text-field': [SCREEN, view('TextField("Name", text: $name)'), view('NameField(text: name) { name = $0 }')],
  'raw-more-menu': [SCREEN, view('Image(systemName: "ellipsis")'), view('MoreMenu { Text("a") }')],
  'raw-copy': [SCREEN, view('Text("\\(NSPasteboard.general)")'), view('CopyButton { text }')],
  'raw-markdown': [SCREEN, view('Text(AttributedString(markdown: text))'), view('MarkdownText(text)')],
  'raw-shimmer': [SCREEN, view('TimelineView(.animation) { _ in Text("a") }'), view('EndlessView { _ in Text("a") }')],
  'raw-timer': [MODEL, inClass('Timer.publish(every: 1)'), inClass('ticking = every(.seconds(1)) { tick() }')],
  'no-italic': [COMPONENT, view('Text("a").italic()'), view('Text("a")')],
  'copy-style': [SCREEN, view('Text("Listening...")'), view('Text("Listening…")')],
  'foreach-indices': [SCREEN, view('ForEach(items.indices) { Text(items[$0]) }'), view('ForEach(items) { Text($0.name) }')],
  'foreach-self-id': [SCREEN, view('ForEach(names, id: \\.self) { Text($0) }'), view('ForEach(names, id: \\.id) { Text($0.name) }')],
  'geometry-reader': [COMPONENT, view('GeometryReader { _ in Text("a") }'), view('Text("a").onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }')],
  'geometry-scroll': [COMPONENT, view('Text("a").onGeometryChange(for: CGSize.self) { $0.size } action: { _ in proxy.scrollTo(1) }'), view('Text("a").onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }')],
  'state-init-call': [SCREEN, 'struct Page: View {\n  @State private var model = PageModel()\n}', 'struct Page: View {\n  let model: PageModel\n}'],
  'no-onappear-task': [SCREEN, view('Text("a").onAppear { Task { await load() } }'), view('Text("a").task { await load() }')],
  'inline-binding': [SCREEN, view('Toggle("a", isOn: Binding(get: { on }, set: { on = $0 }))'), view('Toggle("a", isOn: $model.on)')],
  'global-defaults': [MODEL, inClass('UserDefaults.standard.set(1, forKey: "a")'), inClass('store.set(1, forKey: "a")')],
  'stream-buffer': [ADAPTER, inClass('let stream = AsyncStream<Int> { _ in }'), inClass('let stream = AsyncStream<Int>(bufferingPolicy: .bufferingNewest(1)) { _ in }')],
  'detached-task': [ADAPTER, inClass('Task { await run() }'), inClass('running = Task { await run() }')],
  'strong-self-in-long-task': [MODEL, inClass('running = Task { while true { await self.step() } }'), inClass('running = Task { [weak self] in while true { await self?.step() } }')],
  'observer-without-cancel': [ADAPTER, inClass('center.addObserver(forName: name, object: nil, queue: nil) { _ in }'), inClass('observer = center.addObserver(forName: name, object: nil, queue: nil) { _ in }')],
  'unchecked-sendable-doc': [ADAPTER, '/// Holds sound.\nfinal class Box: @unchecked Sendable {}', '/// Holds sound, guarded by `lock`.\nfinal class Box: @unchecked Sendable {}'],
  unwaivable: [SCREEN, view('// lint:allow raw-divider it looks better\n    Text("a")'), view('// lint:allow foreach-self-id each is there once\n    Text("a")')],
};

test('every rule has fixtures', () => assert.deepEqual(Object.keys(FIXTURES).sort(), Object.keys(ui.RULES).sort()));

for (const [rule, [path, bad, good]] of Object.entries(FIXTURES)) {
  test(`${rule} is found, and its right form is not`, async () => {
    const found = async (source) => (await ui.lintFile(source, path)).map((finding) => finding.rule);
    assert.ok((await found(bad)).includes(rule), `not found in:\n${bad}`);
    assert.ok(!(await found(good)).includes(rule), `found in:\n${good}`);
  });
}

test('a waiver covers its own line and the next, and only the rule it names', async () => {
  const list = 'ForEach(names, id: \\.self) { Text($0) }';
  assert.deepEqual(await ui.lintFile(view(`// lint:allow foreach-self-id each is there once\n    ${list}`), SCREEN), []);
  assert.equal((await ui.lintFile(view(`// lint:allow fixed-size no\n    ${list}`), SCREEN)).length, 1);
});

test('the same four modifiers at three places in two files are one component', async () => {
  const chain = view('Text("a").a(1).b(2).c(3).d(4)');
  const files = ['A', 'B', 'C'].map((path) => ({ path, source: chain }));
  assert.equal((await ui.repeatedChains(files)).length, 3);
  assert.deepEqual(await ui.repeatedChains(files.slice(1)), []);
});

const placed = (source, path) => arch.lintPlace(source, path).map(({ rule }) => rule);

test('every folder of Swift has a layer', () => {
  assert.deepEqual(placed('', `${KIT}/PumaOther/A.swift`), ['arch-layer']);
  assert.deepEqual(placed('', CORE), []);
});

test('a module imports only what its layer may', () => {
  assert.deepEqual(placed('import SwiftUI', CORE), ['arch-import']);
  assert.deepEqual(placed('@preconcurrency import PumaAdapters', SCREEN), ['arch-import']);
  assert.deepEqual(placed('import PumaMocks', 'apps/macos/Sources/main.swift'), ['arch-import']);
  assert.deepEqual(placed('import SwiftUI', SCREEN), []);
});

test('the domain is pure, and only adapters touch the disk', () => {
  assert.deepEqual(placed('Task { run() }', CORE), ['arch-pure-domain']);
  assert.deepEqual(placed('FileManager.default', MODEL), ['arch-file-io']);
  assert.deepEqual(placed('FileManager.default', ADAPTER), []);
  assert.deepEqual(placed('// FileManager keeps them', MODEL), []);
});

test('a long file is found', () => {
  assert.deepEqual(placed('\n'.repeat(301), CORE), ['arch-file-length']);
  assert.deepEqual(placed('\n'.repeat(299), CORE), []);
});

test('pages do not name each other, and components name no page', async () => {
  const page = { path: `${KIT}/PumaUI/Features/Meeting/MeetingPage.swift`, source: 'struct MeetingPage {}' };
  const rules = async (path, source) => (await arch.lintTypes([page, { path, source }], 'Other')).map(({ rule }) => rule);
  assert.deepEqual(await rules(SCREEN, 'struct Other { let page: MeetingPage }'), ['ui-feature-isolation']);
  assert.deepEqual(await rules(COMPONENT, 'struct Other { let page: MeetingPage }'), ['ui-component-isolation']);
  assert.deepEqual(await rules(`${KIT}/PumaUI/App/Shell/Shell.swift`, 'struct Other { let page: MeetingPage }'), []);
});

test('a type that nothing names is dead', async () => {
  const file = { path: CORE, source: 'struct Lonely {}' };
  assert.deepEqual((await arch.lintTypes([file])).map(({ rule }) => rule), ['arch-dead-type']);
  assert.deepEqual(await arch.lintTypes([file], 'Lonely()'), []);
});

test('every public adapter is named by a test', () => {
  const files = [{ path: ADAPTER, source: 'public final class Thing {}\nfinal class Hidden {}' }];
  assert.deepEqual(arch.untestedAdapters(files, '').map(({ rule }) => rule), ['arch-adapter-test']);
  assert.deepEqual(arch.untestedAdapters(files, 'Thing()'), []);
});

test('the manifests name one macOS', () => {
  const kit = { path: 'Package.swift', source: '.macOS(.v26)' }, plist = (version) => ({ path: 'Info.plist', source: `<key>LSMinimumSystemVersion</key><string>${version}</string>` });
  assert.deepEqual(arch.targetFindings([kit, plist('26.0')]), []);
  assert.deepEqual(arch.targetFindings([kit, plist('15.0')]).map(({ rule }) => rule), ['arch-targets']);
});

test('the conventions name every rule and every layer', () => {
  for (const rule of ['dup-chain', ...Object.keys(arch.RULES), ...Object.keys(ui.RULES)]) assert.ok(CONVENTIONS.includes(`\`${rule}\``), rule);
  for (const { path, allow } of arch.LAYERS) {
    const row = CONVENTIONS.split('\n').find((line) => line.startsWith(`| \`${path.replace(`${KIT}/`, '')}\``));
    assert.ok(row, path);
    for (const name of allow) assert.ok(row.includes(name), `${path}: ${name}`);
  }
});
