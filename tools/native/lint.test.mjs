// Every rule has a form it finds and a form it lets through; without both, a rule may be silent or wrong.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import * as arch from './lint-arch.mjs';
import * as tests from './lint-tests.mjs';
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
  'edge-token': [COMPONENT, view('Image(systemName: "mic").font(Typeface.body).padding(Space.xs).background(Palette.card, in: .circle)'),
    view('Image(systemName: "mic").font(Typeface.body).padding(Space.edge).background(Palette.card, in: .circle).padding(.trailing, Space.xs)')],
  'edge-icon': [COMPONENT, view('Image(systemName: "mic").font(Typeface.body)'), view('Image(systemName: "mic").font(Typeface.body).edgeIcon("Dictate")')],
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
  'raw-alert': [MODEL, inClass('notices.say("Copied", for: 2)\n    let box = Notices()'), inClass('toasts.show(Toast(.success, "Copied"))')],
  'no-italic': [COMPONENT, view('Text("a").italic()'), view('Text("a")')],
  'copy-style': [SCREEN, view('Text("Listening...")'), view('Text("Listening…")')],
  'foreach-indices': [SCREEN, view('ForEach(items.indices) { Text(items[$0]) }'), view('ForEach(items) { Text($0.name) }')],
  'foreach-self-id': [SCREEN, view('ForEach(names, id: \\.self) { Text($0) }'), view('ForEach(names, id: \\.id) { Text($0.name) }')],
  'geometry-reader': [COMPONENT, view('GeometryReader { _ in Text("a") }'), view('Text("a").onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }')],
  'geometry-scroll': [COMPONENT, view('Text("a").onGeometryChange(for: CGSize.self) { $0.size } action: { _ in proxy.scrollTo(1) }'), view('Text("a").onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }')],
  'state-init-call': [SCREEN, 'struct Page: View {\n  @State private var model = PageModel()\n}', 'struct Page: View {\n  let model: PageModel\n}'],
  'no-onappear-task': [SCREEN, view('Text("a").onAppear { Task { await load() } }'), view('Text("a").task { await load() }')],
  'inline-binding': [SCREEN, view('Toggle("a", isOn: Binding(get: { on }, set: { on = $0 }))'), view('Toggle("a", isOn: $model.on)')],
  'unwrapped-binding': [COMPONENT, 'struct Page: View {\n  var body: some View { if let name = Binding($model.name) { NameField(text: name) } }\n}', 'struct Page: View {\n  var body: some View { if let name = model.name { NameField(text: name) { model.name = $0 } } }\n}'],
  'global-defaults': [MODEL, inClass('UserDefaults.standard.set(1, forKey: "a")'), inClass('store.set(1, forKey: "a")')],
  'stream-buffer': [ADAPTER, inClass('let stream = AsyncStream<Int> { _ in }'), inClass('let stream = AsyncStream<Int>(bufferingPolicy: .bufferingNewest(1)) { _ in }')],
  'detached-task': [ADAPTER, inClass('Task { await run() }'), inClass('running = Task { await run() }')],
  'strong-self-in-long-task': [MODEL, inClass('running = Task { while true { await self.step() } }'), inClass('running = Task { [weak self] in while true { await self?.step() } }')],
  'observer-without-cancel': [ADAPTER, inClass('center.addObserver(forName: name, object: nil, queue: nil) { _ in }'), inClass('observer = center.addObserver(forName: name, object: nil, queue: nil) { _ in }')],
  'unchecked-sendable-doc': [ADAPTER, '/// Holds sound.\nfinal class Box: @unchecked Sendable {}', '/// Holds sound, guarded by `lock`.\nfinal class Box: @unchecked Sendable {}'],
  'raw-shape': [SCREEN, view('RoundedRectangle(cornerRadius: Metrics.radius)'), view('Text("a").surface(.card)')],
  'raw-motion': [SCREEN, view('Text("a").animation(.snappy, value: isOn)'), view('Text("a").arrives(.veil)')],
  'raw-control': [SCREEN, view('Toggle("a", isOn: $model.on)'), view('SettingSwitch("a", isOn: $model.on)')],
  'screen-token': [SCREEN, view('Hint(tone: Palette.soft)'), view('Text("a").padding(Space.s).frame(height: Metrics.control)')],
  'screen-size': [SCREEN, view('Text("a").frame(width: width)'), view('Text("a").frame(width: Metrics.control + Space.s, maxWidth: .infinity)')],
  'screen-part': [SCREEN, 'struct Look: ViewModifier {}', 'enum Step { case one }'],
  'screen-view': [SCREEN, `${view('Row()')}\nprivate struct Row: View {\n  var body: some View { Text("a") }\n}`, view('MeetingRow(app: app)')],
  'raw-scroll-view': [SCREEN, view('ScrollView { Text("a") }'), view('PageScroll { Text("a") }')],
  'raw-section-header': [SCREEN, view('Text("a").textStyle(.caps, .soft)'), view('SectionHeader("a")')],
  'raw-row-line': [SCREEN, view('HStack { Text("a")\n    Spacer()\n    Text("b") }'), view('SpreadRow { Text("a") } trailing: { Text("b") }')],
  unwaivable: [SCREEN, view('// lint:allow raw-divider it looks better\n    Text("a")'), view('// lint:allow foreach-self-id each is there once\n    Text("a")')],
};

/** Other spellings of a look that a rule finds too, as [rule, where, a form it finds, a form it lets through]. */
const SPELLINGS = [
  ['raw-look', SCREEN, view('Text("a").scaleEffect(2)'), view('Text("a").textStyle(.figure)')],
  ['raw-look', SCREEN, view('Text("a").opacity(dim)'), view('Text("a").opacity(isOn ? 1 : 0)')],
  ['raw-look', SCREEN, view('Text("a").environment(\\.colorScheme, .dark)'), view('Text("a").environment(app)')],
  ['raw-look', SCREEN, view('Text("a").overlay(.rect.stroke())'), view('Text("a").overlay(alignment: .bottom) { Hairline() }')],
  ['raw-look', SCREEN, view('Text("a").overlay(Surface.card.fill)'), view('Text("a").overlay(Hairline().padding(Space.s), alignment: .bottom)')],
  ['raw-look', SCREEN, view('Toggle("a", isOn: $on).toggleStyle(.switch)'), view('Button("a") { go() }.buttonStyle(.filled())')],
  ['raw-look', SCREEN, view('Text("a").mask { Text("b") }'), view('Text("a").zIndex(1)')],
  ['raw-color', COMPONENT, view('Text("a").foregroundStyle(SwiftUI.Color.red)'), view('Text("a").foregroundStyle(Palette.ink)')],
  ['raw-color', COMPONENT, view('Text("a").foregroundStyle(Color.init(white: 0.5))'), view('Text("a").foregroundStyle(Palette.soft)')],
  ['raw-color', SCREEN, view('Bars(look: .white)'), view('Bars(look: .dictating)')],
  ['raw-color', SCREEN, 'struct Page: View {\n  let shade = NSColor.systemRed\n}', 'struct Page: View {\n  let app: AppModel\n}'],
  ['raw-color', SCREEN, view('Tag(Color.primary)'), view('Tag(.soft)')],
  ['raw-button', SCREEN, view('SwiftUI.Button("Go") { go() }'), view('SwiftUI.Button("Go") { go() }.buttonStyle(.filled())')],
  ['raw-button', SCREEN, view('Button.init("Go") { go() }'), view('Button.init("Go") { go() }.buttonStyle(.words())')],
  ['raw-button', SCREEN, view('ShareLink(item: url)'), view('ShareLink(item: url).buttonStyle(.filled())')],
  ['raw-scroll-view', SCREEN, view('ScrollView.init { Text("a") }'), view('PageScroll { Text("a") }')],
  ['raw-scroll-view', SCREEN, view('SwiftUI.ScrollView(.horizontal) { Text("a") }'), view('PageScroll(scrollsTo: open) { Text("a") }')],
  ['raw-scroll-view', SCREEN, view('ScrollViewReader { proxy in Text("a") }'), view('VStack { Text("a") }')],
  ['raw-scroll-view', SCREEN, view('List(items) { Text($0.name) }'), view('LazyVStack { ForEach(items) { Text($0.name) } }')],
  ['raw-scroll-view', SCREEN, view('SwiftUI.Form { Text("a") }'), view('VStack { SettingRow("a") }')],
  ['raw-section-header', SCREEN, view('Text("a").textStyle(.pageTitle)'), view('Title("a", .page)')],
  ['raw-section-header', SCREEN, view('Text("a").textStyle(TextStyle.sheetTitle)'), view('Text("a").textStyle(.body, .soft)')],
  ['raw-section-header', SCREEN, view('Text("a").textStyle(isOn ? .heading : .body)'), view('Text("a").textStyle(isOn ? .bodyStrong : .body)')],
  ['raw-section-header', SCREEN, 'struct Page: View {\n  let style: TextStyle = .brand\n}', 'struct Page: View {\n  let app: AppModel\n}'],
  ['raw-row-line', SCREEN, view('Spacer.init()'), view('SpreadColumn { Text("a") } bottom: { Text("b") }')],
  ['raw-row-line', SCREEN, view('VStack { Text("a")\n    SwiftUI.Spacer(minLength: 0) }'), view('SpreadColumn { Text("a") }')],
  ['raw-divider', SCREEN, view('Divider.init()'), view('Hairline()')],
  ['raw-alert', SCREEN, view('Text("a").alert("Delete?", isPresented: $isAsking) {}'), view('ToastStack(toasts, in: .window, act: act, dismiss: dismiss)')],
  ['raw-alert', SCREEN, view('Text("a").confirmationDialog("Delete?", isPresented: $isAsking) {}'), view('Text("a").task { toasts.show(.copied) }')],
  ['raw-alert', ADAPTER, inClass('NSAlert().runModal()'), inClass('access.open(.accessibility)')],
  ['raw-alert', SCREEN, view('DoneNote("Saved")'), view('Text("Saved").textStyle(.body)')],
  ['raw-alert', CORE, inClass('UNUserNotificationCenter.current().add(request)'), inClass('queue.add(toast, at: now)')],
  ['raw-divider', SCREEN, view('SwiftUI.Divider()'), view('Hairline(.down)')],
  ['raw-hover', SCREEN, view('Text("a").hoverEffect(.highlight)'), view('Text("a").hoverHighlight()')],
  ['raw-hover', SCREEN, view('Text("a").pointerStyle(.link)'), view('Text("a").onPoint { _ in }')],
  ['raw-copy', SCREEN, view('PasteButton(payloadType: String.self) { _ in }'), view('CopyButton("Copy") { text }')],
  ['raw-copy', SCREEN, view('Text("a").copyable([text])'), view('Text("a").textSelection(.enabled)')],
  ['raw-text-field', SCREEN, view('TextField.init("Name", text: $name)'), view('NameField(text: name) { name = $0 }')],
  ['raw-more-menu', SCREEN, view('IconButton("ellipsis.circle", "More") {}'), view('IconButton("trash", "Trash") {}')],
  ['raw-more-menu', SCREEN, view('Button("More", systemImage: "ellip" + "sis") {}.buttonStyle(.filled())'), view('Button("Go", systemImage: isOn ? "mic" : "stop") {}.buttonStyle(.filled())')],
  ['raw-markdown', SCREEN, view('Text("Press **Return**")'), view('Text("Press Return")')],
  ['raw-shape', SCREEN, view('Text("a").frame(width: CGFloat(40))'), view('Text("a").frame(width: Metrics.control)')],
  ['raw-shape', SCREEN, view('Text("a").surface(.card).overlay(.ultraThinMaterial)'), view('Text("a").surface(.card)')],
  ['raw-shape', SCREEN, view('Image(systemName: "mic")'), view('RowIcon("mic", look: .file)')],
  ['raw-shape', SCREEN, view('Canvas { context, size in }'), view('SortingPicture()')],
  ['raw-motion', SCREEN, view('Text("a").onTapGesture { withAnimation(.spring) { isOn = true } }'), view('Text("a").onTapGesture { withAnimation { isOn = true } }')],
  ['raw-motion', SCREEN, view('Text("a").transition(.opacity)'), view('Text("a").arrives(.veil)')],
  // A transition on a screen, even a named one, would skip Reduce Motion: things come and go through `arrives`.
  ['raw-motion', SCREEN, view('Text("a").transition(.veil)'), view('Text("a").arrives(.rise)')],
  ['raw-control', SCREEN, view('Menu("More") { Button("a") { go() } }'), view('MoreMenu { Toggle("a", isOn: $on) }')],
  ['raw-control', SCREEN, view('Slider(value: $level)'), view('Dropdown("a", selection: $on, choices: choices)')],
  ['raw-control', SCREEN, view('Picker("Theme", selection: $theme) { Text("Dark") }'), view('Dropdown("Theme", selection: $theme, choices: choices)')],
  ['screen-token', SCREEN, view('Text("a").onTapGesture { withAnimation(.easeOut(duration: Motion.quick)) { go() } }'), view('Text("a").onTapGesture { go() }')],
  ['screen-size', SCREEN, view('Text("a").padding(.horizontal, gap)'), view('Text("a").padding(.horizontal, Space.s)')],
  ['screen-size', SCREEN, view('Text("a").padding(Space.s * 2)'), view('Text("a").padding([.top, .bottom], Space.s)')],
  ['screen-size', SCREEN, view('Text("a").padding(.horizontal)'), view('Text("a").padding(.horizontal, Space.m)')],
  ['screen-size', SCREEN, view('Card(radius: 12)'), view('Card(radius: Metrics.cardRadius)')],
  ['screen-size', SCREEN, view('Text("a").offset(y: isOn ? 4 : 0)'), view('Text("a").offset(y: isOn ? Space.xs : 0)')],
  ['screen-part', SCREEN, 'typealias Shade = Color', 'struct Page: View {\n  struct Choice { let name: String }\n}'],
  ['screen-part', SCREEN, 'extension View {\n  func card() -> some View { self }\n}', 'struct Page {}\nextension Page {\n  var title: String { "a" }\n}'],
  ['screen-part', SCREEN, view('`Divider`()'), view('Hairline()')],
  ['screen-part', SCREEN, 'protocol Look {}', 'enum Look { case one }'],
  ['screen-part', SCREEN, 'struct Pill: ButtonStyle {}', 'struct Pill: Identifiable { let id: Int }'],
  ['screen-part', `${KIT}/PumaUI/App/Shell/Shell.swift`, 'struct Pill: Shape {}', 'struct Shell: View {\n  var body: some View { Text("a") }\n}'],
  ['screen-view', SCREEN, 'fileprivate struct Page: View {\n  var body: some View { Text("a") }\n}', view('Text("a")')],
  ['screen-view', SCREEN, 'struct Page<Content: View>: View {\n  let content: Content\n}', 'struct Page: View {\n  let app: AppModel\n}'],
  ['screen-view', SCREEN, 'struct Page: View {\n  let content: AnyView\n}', 'struct Page: View {\n  let note: Note\n}'],
  ['screen-view', SCREEN, `${view('Text("a")')}\nenum Parts {\n  static func row() -> some View { Text("a") }\n}`, `${view('row')}\nextension Page {\n  var row: some View { Text("a") }\n}`],
  ['screen-view', SCREEN, 'func row() -> some View { Text("a") }', 'func count() -> Int { 1 }'],
  ['screen-view', SCREEN, 'struct Page {\n  struct Row: View {}\n}', 'struct Page {\n  struct Row: Identifiable { let id: Int }\n}'],
  ['geometry-reader', COMPONENT, view('GeometryReader.init { _ in Text("a") }'), view('Text("a")')],
  ['unwaivable', SCREEN, view('// lint:allow fixed-size the page needs it\n    Text("a").frame(width: 40)'), view('// lint:allow foreach-self-id each is there once\n    Text("a")')],
  ['fixed-size', SCREEN, view('// lint:allow fixed-size the page needs it\n    Text("a").frame(width: 40)'), view('Text("a").frame(width: Metrics.control)')],
  ['unwaivable', SCREEN, view('// lint:allow raw-shape it is small\n    Text("a")'), view('Text("a")')],
];

for (const [rule, path, bad, good] of SPELLINGS) {
  test(`${rule} is found in another spelling: ${bad.split('\n').find((line) => line.startsWith('    ')) ?? bad.split('\n')[0]}`, async () => {
    const found = async (source) => (await ui.lintFile(source, path)).map((finding) => finding.rule);
    assert.ok((await found(bad)).includes(rule), `not found in:\n${bad}`);
    assert.ok(!(await found(good)).includes(rule), `found in:\n${good}`);
  });
}

test('a waived value still counts in a component', async () => {
  assert.deepEqual(await ui.lintFile(view('// lint:allow fixed-size the control needs it\n    Text("a").frame(width: 40)'), COMPONENT), []);
});

test('every rule has fixtures', () => assert.deepEqual(Object.keys(FIXTURES).sort(), Object.keys(ui.RULES).sort()));

for (const [rule, [path, bad, good]] of Object.entries(FIXTURES)) {
  test(`${rule} is found, and its right form is not`, async () => {
    const found = async (source) => (await ui.lintFile(source, path)).map((finding) => finding.rule);
    assert.ok((await found(bad)).includes(rule), `not found in:\n${bad}`);
    assert.ok(!(await found(good)).includes(rule), `found in:\n${good}`);
  });
}

test('edge-token finds no room at all inside a shape, and leaves room outside it alone', async () => {
  const found = async (chain) => (await ui.lintFile(view(chain), COMPONENT)).map((finding) => finding.rule);
  assert.ok((await found('Image(systemName: "mic").padding(0).background(Palette.card, in: .circle)')).includes('edge-token'));
  assert.ok((await found('Image(systemName: "mic").padding(6).clipShape(.circle)')).includes('edge-token'));
  assert.ok((await found('Image(systemName: "mic").modifier(Tinted()).padding(0).clipShape(.circle)')).includes('edge-token'));
  assert.ok((await found('Image(systemName: "mic").padding(.horizontal, 0).clipShape(.circle)')).includes('edge-token'));
  assert.ok(!(await found('Image(systemName: "mic").padding(8).background(Palette.card, in: .circle).padding(0)')).includes('edge-token'));
  assert.ok(!(await found('Image(systemName: "mic").padding(Space.xs).modifier(Tinted())')).includes('edge-token'));
  assert.ok(!(await found('Image(systemName: "mic").padding(0).padding(Space.edge).background(Palette.card)')).includes('edge-token'));
  assert.ok(!(await found('Image(systemName: "mic").padding(Space.xs).frame(width: Metrics.control, height: Metrics.control).background(Palette.card, in: .circle)')).includes('edge-token'));
  assert.ok((await found('Image(systemName: "mic")')).includes('edge-icon'));
  assert.ok((await found('Label("Dictate", systemImage: "mic")')).includes('edge-icon'));
  assert.ok(!(await found('Button("Dictate", systemImage: "mic") { dictate() }.buttonStyle(.filled())')).includes('edge-icon'));
});

test('a waiver covers its own line and the next, and only the rule it names', async () => {
  const list = 'ForEach(names, id: \\.self) { Text($0) }';
  assert.deepEqual(await ui.lintFile(view(`// lint:allow foreach-self-id each is there once\n    ${list}`), SCREEN), []);
  assert.equal((await ui.lintFile(view(`// lint:allow no-onappear-task no\n    ${list}`), SCREEN)).length, 1);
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
  assert.deepEqual(placed('#if os(macOS)\n@_exported import AppKit\n#endif', COMPONENT), ['arch-import']);
  assert.deepEqual(placed('#if os(macOS)\nimport AppKit\n#endif', COMPONENT), []);
  assert.deepEqual(placed('#if os(macOS)\nimport AppKit\n#else\nimport UIKit\n#endif', COMPONENT), []);
});

test('the domain is pure, and only adapters touch the disk', () => {
  assert.deepEqual(placed('Task { run() }', CORE), ['arch-pure-domain']);
  assert.deepEqual(placed('FileManager.default', MODEL), ['arch-file-io']);
  assert.deepEqual(placed('#if os(macOS)\nFileManager.default\n#endif', ADAPTER), []);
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

const TEST = 'packages/PumaKit/Tests/PumaUITests/PageTests.swift';
const suite = (body) => `@MainActor @Suite struct PageTests {\n    @Test func itWaits() async {\n        let bench = await Bench()\n        ${body}\n    }\n}`;
const waits = (source, list = []) => tests.fixedWaits([{ path: TEST, source }], list).map(({ rule, line }) => `${rule}:${line}`);

test('a test never sleeps a fixed time; it drives time or settles', () => {
  for (const sleep of ['try? await Task.sleep(for: .milliseconds(50))', 'Thread.sleep(forTimeInterval: 0.1)', 'usleep(1_000)']) {
    assert.deepEqual(waits(suite(sleep)), ['test-fixed-wait:4'], sleep);
  }
  assert.deepEqual(waits(suite('#expect(await bench.settle { bench.app.island.card == nil })')), []);
  assert.deepEqual(waits(suite('// not Task.sleep(for: .seconds(1))\n        print("Task.sleep(")')), []);
  assert.deepEqual(waits(suite('print("\\(try? await Task.sleep(for: .seconds(1)))")')), ['test-fixed-wait:4'], 'code in a string is code');
});

test('a wait named in WAITS stays, and an entry that names no wait is found', () => {
  const named = [{ path: TEST, in: 'PageTests.itWaits', why: 'a bench' }];
  assert.deepEqual(waits(suite('try? await Task.sleep(for: .seconds(1))'), named), []);
  assert.deepEqual(waits(suite('try? await Task.sleep(for: .seconds(1))'), [{ ...named[0], in: 'PageTests.other' }]), ['test-fixed-wait:4', 'test-fixed-wait:1']);
  assert.deepEqual(waits(suite('try? await Task.sleep(for: .seconds(1))'), [{ path: TEST, why: 'a whole file' }]), []);
  assert.deepEqual(waits(suite('#expect(true)'), named), ['test-fixed-wait:1']);
  const two = `@Suite struct PageTests {\n    @Test func prior() async {\n        try? await Task.sleep(for: .seconds(1))\n    }\n    @Test(.timeLimit(.minutes(1))) @MainActor func next() async {\n        try? await Task.sleep(for: .seconds(1))\n    }\n}`;
  assert.deepEqual(waits(two, [{ path: TEST, in: 'PageTests.prior', why: 'a bench' }]), ['test-fixed-wait:6']);
});

test('a test never opens the real microphone nor asks for it', () => {
  const mic = (body) => tests.microphoneUse([{ path: TEST, source: suite(body) }]).map(({ rule, line }) => `${rule}:${line}`);
  for (const opens of ['_ = AVAudioEngine().inputNode.outputFormat(forBus: 0)', 'AVAudioApplication.requestRecordPermission { _ in }',
    'await AVCaptureDevice.requestAccess(for: .audio)', 'try session.setCategory(.playAndRecord)', 'try session.setCategory(.record)',
    'let recorder = try AVAudioRecorder(url: file, settings: [:])', 'let input = try AVCaptureDeviceInput(device: device)',
    'print("\\(AVAudioEngine().inputNode.outputFormat(forBus: 0))")', 'try Microphone(nil).start(onSound: { _, _ in }, onLost: {})', 'try MacSound().source(for: .room, microphone: nil).start(onSound: { _, _ in }, onLost: {})',
    '_ = await SystemAccess().askForMicrophone()', 'SystemAccess().askEarly(onTyping: {})', 'let room = try sound.source(for: .room, microphone: nil)',
    'room = try sound.source(for: .room, microphone: nil)', 'try sound.source(for: .room, microphone: nil)\n            .start(onSound: { _, _ in }, onLost: {})']) {
    assert.deepEqual(mic(opens), ['test-no-mic:4'], opens);
  }
  assert.deepEqual(mic('let played = PlayedSound([0.3])\n        #expect(MicrophoneChoice.pickable([], app: 1).isEmpty)'), []);
  assert.deepEqual(mic('#expect(MacSound().source(for: .room, microphone: nil) is Microphone)\n        let card = NewMicrophone(phones, before: "desk")'), []);
  assert.deepEqual(mic('// not engine.inputNode\n        print(".playAndRecord")'), []);
  assert.deepEqual(mic('let room = sound.source(\n            for: .room, microphone: nil)\n        try room.start(onSound: { _, _ in }, onLost: {})'), ['test-no-mic:4'], 'a call split over lines is one call');
  assert.deepEqual(mic('let input = AVAudioEngine()\n            .inputNode'), ['test-no-mic:5'], 'a chain split over lines is found on the line that opens the input');
  assert.deepEqual(mic('let room = sound.source( // the room\n            for: .room, microphone: nil)'), ['test-no-mic:4'], 'a comment at the end of a line hides nothing');
  assert.deepEqual(mic('let room = sound.source(/* the room */ for: .room, microphone: nil)'), ['test-no-mic:4'], 'a comment inside a call hides nothing');
  assert.deepEqual(mic('let note = "/* .inputNode */" // .inputNode'), [], 'a comment or a string that names the input opens nothing');
  assert.deepEqual(mic('/* See https://example.com/audio */\n        _ = engine.inputNode\n        /* later */'), ['test-no-mic:5'], 'a web address in a comment ends nothing');
  assert.deepEqual(mic('/* a // b */ _ = engine.inputNode'), ['test-no-mic:4'], 'a // inside a block comment ends nothing');
  assert.deepEqual(mic('/* a /* nested */ still a comment */ _ = engine.inputNode'), ['test-no-mic:4'], 'comments nest as in Swift');
  assert.deepEqual(mic('let s = #"a " .inputNode "#\n        let t = \"\"\"\n        .inputNode\n        \"\"\"'), [], 'raw and multi-line strings are words');
  assert.deepEqual(mic('let s = "at \\(engine.inputNode)"'), ['test-no-mic:4'], 'code interpolated in a string is code');
  assert.deepEqual(mic('let mic: Microphone = .init(nil)'), ['test-no-mic:4'], 'the type named, however it is built');
  assert.deepEqual(mic('let mic = Microphone.init(nil)'), ['test-no-mic:4'], 'built by init');
  assert.deepEqual(mic('let mics: [Microphone] = []'), ['test-no-mic:4'], 'a list of them');
  assert.deepEqual(mic('#expect(source is Microphone)\n        let kind = MicrophoneChoice.room\n        let fake = NewMicrophone()'), [], 'asking the kind, and other types that start with the word');
  assert.deepEqual(mic('let ask = access.askForMicrophone\n        _ = await ask()'), ['test-no-mic:4'], 'the ask kept for later');
  assert.deepEqual(mic('let early = access.askEarly\n        early({})'), ['test-no-mic:4'], 'the early ask kept for later');
  assert.deepEqual(mic('let side = Side.room\n        let room = sound.source(for: side, microphone: nil)'), ['test-no-mic:5'], 'a room source without the word room');
  assert.deepEqual(mic('let make = sound.source\n        let room = make(.room, nil)'), ['test-no-mic:4'], 'the source kept for later');
  assert.deepEqual(mic('let call = sound.source(for: .call, microphone: nil)\n        #expect(fake.askedForMicrophone == 0)'), [], 'the call source and the fake count are safe');
  assert.deepEqual(mic('let room = sound.source(for: .call == side ? .room : .call, microphone: nil)'), ['test-no-mic:4'], 'only the whole argument .call is the call');
  assert.deepEqual(mic('let room = sound.source(for: .call.other, microphone: nil)'), ['test-no-mic:4'], 'a side reached from .call');
  assert.deepEqual(mic('AudioQueueNewInput(&format, callback, nil, nil, nil, 0, &queue)\n        AudioDeviceStart(device, proc)'), ['test-no-mic:4', 'test-no-mic:5'], 'Core Audio input');
  assert.deepEqual(mic('#expect(bench.access.askedForMicrophone == 1)'), [], 'counting a double\'s questions asks nothing');
});

test('every wait left in WAITS says why', () => {
  for (const wait of tests.WAITS) assert.ok(wait.why?.length > 5 && wait.path.startsWith('packages/PumaKit/Tests/'), JSON.stringify(wait));
});

test('the manifests name one iOS', () => {
  const kit = { path: 'Package.swift', source: '.macOS(.v26), .iOS(.v26)' }, project = (version) => ({ path: 'project.yml', source: `deploymentTarget:\n  iOS: "${version}"` });
  assert.deepEqual(arch.targetFindings([kit, project('26.0')], 'iOS'), [], 'iOS 26 on both sides is no finding');
  assert.deepEqual(arch.targetFindings([kit, project('18.0')], 'iOS').map(({ rule }) => rule), ['arch-targets']);
});

test('a call only the Mac has stays inside #if os(macOS) in shared code', () => {
  const call = 'struct Field: View {\n  var body: some View {\n    Text("a").onExitCommand { close() }\n  }\n}';
  const rules = (source, path = COMPONENT) => arch.lintPlace(source, path).map(({ rule }) => rule);
  assert.ok(rules(call).includes('mac-only-api'), '.onExitCommand outside #if os(macOS) is found');
  assert.ok(rules('import AppKit\n').includes('mac-only-api'));
  assert.ok(!rules(`#if os(macOS)\nimport AppKit\n${call}\n#endif\n`).includes('mac-only-api'));
  assert.ok(!rules(call, ADAPTER).includes('mac-only-api'), 'PumaAdapters/Mac is the Mac\'s own folder');
  assert.ok(rules('#if os(macOS)\nlet a = 1\n#else\nlet window = NSWindow()\n#endif\n').includes('mac-only-api'), 'the #else of a Mac fence is not the Mac\'s');
  assert.ok(!rules('#if os(macOS)\n#if DEBUG\nlet window = NSWindow()\n#endif\n#endif\n').includes('mac-only-api'), 'a fence inside a Mac fence is still the Mac\'s');
});

test('a file of PumaKit only the Mac uses stands whole inside #if os(macOS)', () => {
  const walk = `${KIT}/PumaCheck/WalkNew.swift`, rules = (source, path) => arch.lintPlace(source, path).map(({ rule }) => rule);
  assert.ok(rules('import PumaCore\nextension Walk {}\n', walk).includes('mac-own-fence'), 'an unfenced walk file is found');
  assert.ok(!rules('#if os(macOS)\nimport PumaCore\nextension Walk {}\n#endif\n', walk).includes('mac-own-fence'));
  assert.ok(!rules('import AppKit\n', 'apps/macos/Sources/Puma/App.swift').includes('mac-own-fence'), 'the Mac app is not built for the iPhone');
  assert.ok(!rules('import PumaCore\n', COMPONENT).includes('mac-own-fence'), 'shared code needs no whole-file fence');
  assert.ok(!rules('import PumaCore\n', `${KIT}/PumaAdapters/Mac/NoteFolder.swift`).includes('mac-own-fence'), 'the iPhone keeps notes the same way');
});

test('the conventions name every rule and every layer', () => {
  for (const rule of ['dup-chain', ...Object.keys(arch.RULES), ...Object.keys(ui.RULES), ...Object.keys(tests.RULES)]) assert.ok(CONVENTIONS.includes(`\`${rule}\``), rule);
  for (const { path, allow } of arch.LAYERS) {
    const row = CONVENTIONS.split('\n').find((line) => line.startsWith(`| \`${path.replace(`${KIT}/`, '')}\``));
    assert.ok(row, path);
    for (const name of allow) assert.ok(row.includes(name), `${path}: ${name}`);
  }
});
