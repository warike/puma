// Every rule has a form it finds and a form it lets through; without both, a rule may be silent or wrong.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import * as arch from './lint-arch.mjs';
import * as state from './lint-state.mjs';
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
  'glass-place': [COMPONENT, view('Text("a").glassEffect(.regular, in: .circle)'), view('Text("a").surface(.glass(.clear), in: Circle())')],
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
  'app-entry': ['apps/ios/App/PumaApp.swift', view('Text("a").padding()'), '@main\nstruct PumaApp: App {\n  var body: some Scene { WindowGroup { PhoneShell(phone: phone).task { phone.start() } } }\n}'],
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
  ['raw-look', `${KIT}/PumaUI/App/Shell/KeyboardHost.swift`, 'final class KeyboardHost {\n  func viewDidLoad() {\n    view.backgroundColor = .clear\n    view.layer.cornerRadius = 8\n  }\n}',
    'final class KeyboardHost: ClearHost<KeyboardShell> {\n  func open() { opener.action?(link) }\n}'],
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
  ['glass-place', COMPONENT, view('Text("a").background(.ultraThinMaterial)'), view('Text("a").background(Palette.card)')],
  ['glass-place', COMPONENT, view('Text("a").background(Material.bar)'), view('Text("a").background(Surface.card.fill)')],
  ['glass-place', COMPONENT, view('Text("a").background(.regularMaterial)'), view('Text("a").surface(.glass(.dark), radius: Metrics.cardRadius)')],
  ['glass-place', COMPONENT, 'final class Blur {\n  let view = UIVisualEffectView(effect: nil)\n}', 'final class Blur {\n  let view = UIView()\n}'],
  ['glass-place', COMPONENT, view('GlassEffectContainer { Text("a") }'), view('VStack { Text("a") }')],
  ['unwaivable', COMPONENT, view('// lint:allow glass-place this one is special\n    Text("a")'), view('Text("a")')],
  ['raw-shape', SCREEN, view('Image(systemName: "mic")'), view('RowIcon("mic", look: .file)')],
  ['raw-shape', SCREEN, view('Canvas { context, size in }'), view('SortingPicture()')],
  ['raw-motion', SCREEN, view('Text("a").onTapGesture { withAnimation(.spring) { isOn = true } }'), view('Text("a").onTapGesture { withAnimation { isOn = true } }')],
  ['raw-motion', SCREEN, view('Text("a").transition(.opacity)'), view('Text("a").arrives(.veil)')],
  // A transition on a screen, even a named one, would skip Reduce Motion: things come and go through `arrives`.
  ['raw-motion', SCREEN, view('Text("a").transition(.veil)'), view('Text("a").arrives(.rise)')],
  ['raw-control', SCREEN, view('Menu("More") { Button("a") { go() } }'), view('MoreMenu { Toggle("a", isOn: $on) }')],
  ['raw-control', SCREEN, view('Slider(value: $level)'), view('Dropdown("a", selection: $on, choices: choices)')],
  ['raw-control', SCREEN, view('Picker("Theme", selection: $theme) { Text("Dark") }'), view('Dropdown("Theme", selection: $theme, choices: choices)')],
  ['raw-control', SCREEN, view('Text("a").searchable(text: $text)'), view('Text("a").pageSearch("Titles and words", text: text) { text = $0 }')],
  ['raw-control', SCREEN, view('Text("a").sheet(isPresented: $isOpen) { Text("b") }'), view('SheetLayer(isShown: isOpen) { Text("b") }')],
  ['raw-control', SCREEN, view('NavigationSplitView { Text("a") } detail: { Text("b") }'), view('SplitPages { Text("a") } detail: { Text("b") }')],
  ['raw-control', SCREEN, view('Picker("Part", selection: $part) { Text("a") }.pickerStyle(.segmented)'), view('PartTabs("Part", selection: $part, parts: parts)')],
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
  assert.deepEqual(placed('import UIKit', 'apps/ios/Keyboard/KeyboardController.swift'), [], 'the iPhone app may use UIKit');
  assert.deepEqual(placed('import PumaAdapters', 'apps/ios/App/PumaApp.swift'), ['arch-import'], 'the iPhone app gets adapters through Startup only');
  assert.deepEqual(placed('import XCTest', 'apps/ios/Tests/PhoneWalkTests.swift'), []);
  assert.deepEqual(placed('import PumaStartup', 'apps/ios/Keyboard/KeyboardController.swift'), ['arch-import'], 'the keyboard links no speech or sound');
  assert.deepEqual(placed('import PumaLink', 'apps/ios/Keyboard/KeyboardController.swift'), [], 'the keyboard links the shared files');
  assert.deepEqual(placed('import PumaAdapters', `${KIT}/PumaLink/KeyboardFiles.swift`), ['arch-import']);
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

test('the room\'s source of a PhoneSound the test handed a desk is let through; any other stays found', () => {
  const mic = (source) => tests.microphoneUse([{ path: TEST, source }]).map(({ rule, line }) => `${rule}:${line}`);
  const file = (helper, body) => `@MainActor @Suite struct PhoneSoundTests {\n    ${helper}\n    @Test func itOpens() async throws {\n        ${body}\n    }\n}`;
  const handed = 'PhoneSound(time: .system, mayListen: { true }, desk: { changed in HandDesk() })';
  const helper = `private func sound() -> PhoneSound {\n        ${handed}\n    }`;
  const opens = 'let room = try sound.source(for: .room, microphone: nil)';
  assert.deepEqual(mic(file(helper, `let sound = sound()\n        ${opens}`)), [], 'built by a function of the file that hands it a desk');
  assert.deepEqual(mic(file('', `let sound = ${handed}\n        ${opens}`)), [], 'built here with a desk');
  assert.deepEqual(mic(file(helper, `let sound = sound()\n        #expect(throws: (any Error).self) { try sound.source(for: .room, microphone: nil) }`)), [], 'in a closure of the same test');
  assert.deepEqual(mic(file('', `let sound = PhoneSound()\n        ${opens}`)), ['test-no-mic:5'], 'built without a desk: the real one');
  assert.deepEqual(mic(file('', `let sound = PhoneSound(time: .system, mayListen: { true }, desk: { EngineDesk(onChange: $0) })\n        ${opens}`)), ['test-no-mic:4', 'test-no-mic:5'], 'handed the real desk');
  assert.deepEqual(mic(file('', `let sound = PhoneSound(time: .system, mayListen: { true }) { changed in HandDesk() }\n        ${opens}`)), ['test-no-mic:5'], 'a desk the label does not name');
  assert.deepEqual(mic(file('', `let sound = PhoneSound(time: .system, mayListen: { true }) // desk: { _ in HandDesk() }\n        ${opens}`)), ['test-no-mic:5'], 'a desk in a comment');
  assert.deepEqual(mic(file('private func sound() -> PhoneSound {\n        PhoneSound()\n    }', `let sound = sound()\n        ${opens}`)), ['test-no-mic:7'], 'a function of the file that hands it none');
  assert.deepEqual(mic(file('', `var sound = ${handed}\n        sound = PhoneSound()\n        ${opens}`)), ['test-no-mic:6'], 'a var may be built again');
  assert.deepEqual(mic(file(`func other() {\n        let sound = ${handed}\n    }`, opens)), ['test-no-mic:6'], 'a binding whose scope has closed');
  assert.deepEqual(mic(file(`private func listen(_ sound: PhoneSound) throws {\n        ${opens}\n    }`, `let sound = ${handed}\n        try listen(sound)`)), ['test-no-mic:3'], 'a parameter: who built it is not known here');
  assert.deepEqual(mic(file('', `let sound = ${handed}\n        try sound.source(for: .room, microphone: nil)\n        try MacSound().source(for: .room, microphone: nil).start(onSound: { _, _ in }, onLost: {})`)), ['test-no-mic:6'], 'only that receiver is let through');
  const shadows = (inner) => mic(file('', `let sound = ${handed}\n        ${inner}\n        ${opens}`));
  assert.deepEqual(shadows('let (sound, _) = (PhoneSound(), 1)'), ['test-no-mic:6'], 'a tuple hides the handed one');
  assert.deepEqual(shadows('if case let .some(sound) = Optional(PhoneSound()) {}'), ['test-no-mic:6'], 'a case pattern hides the handed one');
  assert.deepEqual(shadows('let `sound` = PhoneSound()'), ['test-no-mic:6'], 'a name in backticks is the same name');
  assert.deepEqual(shadows('let other = 1, sound = PhoneSound()'), ['test-no-mic:6'], 'a later name of a let list hides the handed one');
  assert.deepEqual(shadows('var other = 1, sound: PhoneSound = PhoneSound()'), ['test-no-mic:6'], 'a later name of a var list hides the handed one');
  const maker = `private func make() -> PhoneSound {\n        ${handed}\n    }`;
  assert.deepEqual(mic(file(maker, `let make = { PhoneSound() }\n        let sound = make()\n        ${opens}`)), ['test-no-mic:8'], 'a closure of the same name as the function hides it');
  assert.deepEqual(mic(file(`let make: () -> PhoneSound = { PhoneSound() }\n    func make(_ x: Int) -> PhoneSound {\n        ${handed}\n    }`, `let sound = make()\n        ${opens}`)), ['test-no-mic:8'], 'a property of the same name as the function');
  assert.deepEqual(mic(file(`${helper}\n    private func opened(_ sound: PhoneSound) {}`, `let sound = sound()\n        ${opens}`)), [], 'the function\'s name also names a PhoneSound, which cannot be called');
  assert.deepEqual(mic(file('', `let real: @MainActor (@escaping @MainActor @Sendable () -> Void) -> any SoundDesk = { EngineDesk(onChange: $0) }\n        let sound = PhoneSound(time: .system, mayListen: { true }, desk: real)\n        ${opens}`)), ['test-no-mic:4', 'test-no-mic:6'], 'the real desk kept in a name');
  assert.deepEqual(mic(file('final class Wrapper: SoundDesk {\n        let inner = EngineDesk {}\n    }', `let sound = PhoneSound(time: .system, mayListen: { true }, desk: { _ in Wrapper() })\n        ${opens}`)), ['test-no-mic:3'], 'the real desk wrapped in another');
  assert.deepEqual(mic('@Suite struct EngineDeskTests {\n    @Test func itRunsOffTheMainThread() async {\n        #expect(await EngineDesk(onChange: {}).isOffTheMainThread())\n    }\n}'), [], 'asking the real desk where it runs, which opens nothing');
  assert.deepEqual(mic('@Suite struct EngineDeskTests {\n    @Test func itOpens() async throws {\n        try await EngineDesk(onChange: {}).open(Listener())\n    }\n}'), ['test-no-mic:3'], 'the real desk opened');
});

test('a test makes a window only through Unseen, and the app\'s own windows only unseen', () => {
  const windows = (line) => tests.ownWindows([{ path: TEST, source: suite(line) }]).map(({ rule, line: at }) => `${rule}:${at}`);
  for (const made of ['let window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)',
    'let panel = NSPanel(contentRect: .zero, styleMask: [], backing: .buffered, defer: true)', 'let window = NSWindow.init(contentViewController: host)',
    'let window: NSWindow = .init(contentRect: .zero, styleMask: [], backing: .buffered, defer: false)', 'let window = NSWindow()',
    'let panel = FloatingPanel(size: room, isUnseen: false, content: Text(""))', 'let page = PageWindow(size: room, isUnseen: isUnseen, content: Text(""), onClose: {}, onKey: { _ in })',
    'let shell = AppShell(app: bench.app)', 'let shell = AppShell(app: bench.app, isUnseen: false)', 'let island = IslandWindow(app: bench.app, isUnseen: false, room: nil)',
    'print("\\(NSWindow())")', 'window = .init(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)',
    'let window: NSWindow? = .init(contentRect: .zero, styleMask: [], backing: .buffered, defer: false)', 'final class Mine: NSWindow {}',
    'final class Mine: NSObject, NSPanel {}', 'let window = AppKit.NSWindow()']) {
    assert.deepEqual(windows(made), ['test-own-window:4'], made);
  }
  for (const unseen of ['let window = Unseen.window(size: CGSize(width: 390, height: 844))', 'let panel = FloatingPanel(size: room, isUnseen: true, content: Text(""))',
    'let shell = AppShell(app: bench.app, isUnseen: true, laysMenusOpen: true)', 'let island = IslandWindow(app: bench.app, isUnseen: true, room: nil)',
    'let windows: [NSWindow] = NSApp.windows', '// not NSWindow(contentRect: .zero)', 'print("NSPanel(")',
    'let size = CGSize.init(width: 1, height: 1)', 'final class Stage: NSObject {}', 'func look(at window: NSWindow) {}']) {
    assert.deepEqual(windows(unseen), [], unseen);
  }
});

test('a test copies onto a board of its own, never one of a fixed name or the general one', () => {
  const boards = (line) => tests.sharedBoards([{ path: TEST, source: suite(line) }]).map(({ rule, line: at }) => `${rule}:${at}`);
  for (const shared of ['Clipboard.board = NSPasteboard(name: .init("puma-tests"))', 'let board = NSPasteboard(name: NSPasteboard.Name("puma-check"))',
    'let board = NSPasteboard(name: "puma")', 'Clipboard.board = NSPasteboard.general',
    'let board = NSPasteboard(name: NSPasteboard.Name(rawValue: "puma"))', 'let name = NSPasteboard.Name("puma")']) {
    assert.deepEqual(boards(shared), ['test-shared-board:4'], shared);
  }
  for (const own of ['let board = NSPasteboard.withUniqueName()', 'let board = NSPasteboard(name: .init("puma-test-\\(UUID().uuidString)"))',
    '// not NSPasteboard(name: .init("puma-tests"))', 'let words = String.init("not a board")']) {
    assert.deepEqual(boards(own), [], own);
  }
});

test('the walk and its bench start Puma only through PhoneWalk.puma', () => {
  const launches = (path, line) => tests.walkLaunches([{ path, source: `import XCTest\n\nfinal class X: XCTestCase {\n    func testIt() {\n        ${line}\n    }\n}` }]).map(({ rule, line: at }) => `${rule}:${at}`);
  const bench = 'apps/ios/Tests/PhoneBenchTests.swift';
  for (const own of ['app.launchArguments = ["-PumaSoundFile", clip]', 'let app = XCUIApplication(bundleIdentifier: PhoneWalk.app)',
    'app.launchEnvironment["PUMA_CLIP"] = clip', 'let app = XCUIApplication(bundleIdentifier: "tech.warike.puma")']) {
    assert.deepEqual(launches(bench, own), ['walk-launch:5'], own);
    assert.deepEqual(launches(tests.WALK_LAUNCH, own), [], `${own} in the one place`);
  }
  for (const through of ['let app = PhoneWalk.puma(hearing: PhoneWalk.clip)', 'let host = XCUIApplication(bundleIdentifier: PhoneWalk.host)',
    'let host = XCUIApplication(bundleIdentifier: "tech.warike.puma.host")', '// not app.launchArguments']) {
    assert.deepEqual(launches(bench, through), [], through);
  }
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

test('code built for the iPhone that reaches the microphone never does so in the simulator', () => {
  const phone = `${KIT}/PumaAdapters/Sound/PhoneSound.swift`, rules = (source, path) => arch.lintPlace(source, path).map(({ rule }) => rule);
  assert.ok(rules('import AVFoundation\nlet a = await AVAudioApplication.requestRecordPermission()\n', phone).includes('sim-no-mic'), 'an unguarded question is found');
  assert.ok(rules('import AVFoundation\nlet input = engine.inputNode\n', phone).includes('sim-no-mic'), 'an unguarded input is found');
  assert.ok(rules('import AVFoundation\ntry session.setCategory(.record, mode: .measurement)\n', phone).includes('sim-no-mic'), 'a session that records is found');
  const button = `${KIT}/PumaUI/Components/NoteRows.swift`;
  assert.ok(!rules('RoundButton(.record, "Record", tone: .dark, size: .record, act: act)\n', button).includes('sim-no-mic'), 'the red dot of a button opens nothing');
  assert.ok(!rules('import AVFoundation\n#if targetEnvironment(simulator)\nlet may = false\n#endif\nlet input = engine.inputNode\n', phone).includes('sim-no-mic'));
  assert.ok(!rules('#if os(macOS)\nimport AVFoundation\nlet input = engine.inputNode\n#endif\n', `${KIT}/PumaAdapters/Sound/Microphone.swift`).includes('sim-no-mic'), 'the Mac\'s own microphone is not the simulator\'s');
});

/** Each place of the phone's interface, with a file that breaks its rules and one that keeps them: [path, rule, bad, good]. */
const PHONE_PLACES = [
  [`${KIT}/PumaUI/Features/Phone/Page.swift`, 'raw-look', view('Text("a").foregroundStyle(.white).padding(Space.s)'), view('Text("a").textStyle(.body).padding(Space.s)')],
  [`${KIT}/PumaUI/Features/Keyboard/Page.swift`, 'raw-look', view('Image(systemName: "mic").glassEffect()'), view('Text("a").textStyle(.body)')],
  [`${KIT}/PumaUI/App/Shell/PhoneShell.swift`, 'raw-look', view('NotesPage(phone: phone).background(Palette.page)'), view('NotesPage(phone: phone).pane(.page)')],
  ['apps/ios/App/PumaApp.swift', 'app-entry', '@main\nstruct PumaApp: App {\n  var body: some Scene { WindowGroup { PhoneShell(phone: phone).font(.title).frame(width: 300) } }\n}',
    '@main\nstruct PumaApp: App {\n  var body: some Scene { WindowGroup { PhoneShell(phone: phone).onOpenURL { url in phone.open(url) } } }\n}'],
  ['apps/ios/Keyboard/KeyboardController.swift', 'app-entry',
    'final class KeyboardController: UIInputViewController {\n  override func viewDidLoad() {\n    let shown = UIHostingController(rootView: KeyboardShell(keyboard: keyboard))\n    shown.view.backgroundColor = .clear\n  }\n}\nstruct Root: View {\n  var body: some View { Text("a") }\n}',
    'final class KeyboardController: UIInputViewController {\n  override func viewDidLoad() {\n    let shown = KeyboardHost(keyboard: keyboard)\n    addChild(shown)\n    view.addSubview(shown.view)\n  }\n}'],
  ['apps/macos/Sources/main.swift', 'app-entry', 'let shade = NSColor.systemRed\nNSApplication.shared.run()', 'let delegate = AppDelegate()\nNSApplication.shared.run()'],
];

for (const [path, rule, bad, good] of PHONE_PLACES) {
  test(`${path.replace(`${KIT}/`, '')}: a look of its own is found, and a file that only hosts is let through`, async () => {
    const found = async (source) => (await ui.lintFile(source, path)).map((finding) => finding.rule);
    assert.ok((await found(bad)).includes(rule), `not found in:\n${bad}`);
    assert.deepEqual(await found(good), []);
  });
}

test('an entry point finds each kind of look, and a test of the walk is no entry point', async () => {
  const found = async (source, path = 'apps/ios/Keyboard/KeyboardController.swift') => (await ui.lintFile(source, path)).map((finding) => finding.rule);
  for (const look of ['let tint = Color.red', 'let type = UIFont.systemFont(ofSize: 12)', 'struct Look: ViewModifier {}', 'let a = b.textFieldStyle(.roundedBorder)',
    'let a = b.padding()', 'shown.view.layer.cornerRadius = 8', 'let shown = UIHostingController(rootView: Text("a"))', 'view.addSubview(UILabel())', 'let field = TextField("a", text: $a)',
    'view.addSubview(UITextField())', 'let list = List { Text("a") }', 'let on = Toggle("a", isOn: $on)']) assert.ok((await found(look)).includes('app-entry'), look);
  assert.ok((await found('let a = b.padding()', 'apps/ios/Host/HostApp.swift')).includes('app-entry'), 'the walk\'s host app is an entry point too');
  assert.deepEqual(await found('WindowGroup { TextField("Message", text: $text).focused($isTyping) }', 'apps/ios/Host/HostApp.swift'), [], 'its one field stands in for another app');
  assert.deepEqual(await found('let a = app.buttons["Dictate"].frame', 'apps/ios/Tests/PhoneWalkTests.swift'), []);
  assert.ok((await found('// lint:allow app-entry the keyboard needs it\nlet a = b.padding()')).includes('unwaivable'));
});

test('a stand-in for tests stands inside #if DEBUG wherever it is named', () => {
  const sound = `${KIT}/PumaAdapters/Sound/PhoneSound.swift`;
  assert.ok(placed('let m = try RecordedMicrophone(file)\n', sound).includes('debug-only'), 'a stand-in in a release build is found');
  assert.ok(placed('#if DEBUG\nlet a = 1\n#else\nlet m = RecordedMicrophone(sound: [])\n#endif\n', sound).includes('debug-only'), 'the #else of DEBUG is a release build');
  assert.ok(placed('public final class RecordedMicrophone: SoundSource {}\n', `${KIT}/PumaAdapters/Sound/RecordedMicrophone.swift`).includes('debug-only'), 'an unfenced declaration is found');
  assert.ok(!placed('#if DEBUG\nlet m = try RecordedMicrophone(file)\n#endif\n', sound).includes('debug-only'));
  assert.ok(!placed('/// Plays like `RecordedMicrophone`.\nlet a = 1 // not RecordedMicrophone\n', sound).includes('debug-only'), 'a comment is no code');
  assert.ok(!placed('let m = RecordedMicrophone(sound: [])\n', 'packages/PumaKit/Tests/PumaAdaptersTests/PhoneAdapterTests.swift').includes('debug-only'), 'tests build for development');
});

test('only the signposts among the models may import os', () => {
  assert.deepEqual(placed('import os', `${KIT}/PumaUI/App/Models/Signposts.swift`), []);
  assert.deepEqual(placed('import os', MODEL), ['arch-import']);
});

test('the conventions name every rule and every layer', () => {
  for (const rule of ['dup-chain', ...Object.keys(arch.RULES), ...Object.keys(ui.RULES), ...Object.keys(tests.RULES), ...Object.keys(state.RULES)]) assert.ok(CONVENTIONS.includes(`\`${rule}\``), rule);
  for (const { path, allow } of arch.LAYERS) {
    const row = CONVENTIONS.split('\n').find((line) => line.startsWith(`| \`${path.replace(`${KIT}/`, '')}\``));
    assert.ok(row, path);
    for (const name of allow) assert.ok(row.includes(name), `${path}: ${name}`);
  }
});

const MODELS = `${KIT}/PumaUI/App/Models/TalkModel.swift`;
const model = (body, head = '@MainActor @Observable final class TalkModel') => `${head} {\n${body}\n}`;
const PREFERENCES = `${KIT}/PumaUI/App/Models/Preferences.swift`;
const machines = async (source, path = MODELS, debt = []) => (await state.stateBools([{ path, source }], debt))
  .map(({ rule, line, message }) => `${rule}:${line} ${message.split(': ').at(-1)}`);

test('two stored Bools of one type are one machine, written or inferred', async () => {
  assert.deepEqual(await machines(model('    var isBusy = false\n    private(set) var hasAnswer: Bool')), ['state-bools:2 isBusy, hasAnswer']);
  assert.deepEqual(await machines(model('    var isBusy = false, wasAsked = true')), ['state-bools:2 isBusy, wasAsked']);
  assert.deepEqual(await machines(model('    var isBusy: Swift.Bool\n    var hasAnswer = Bool(false)')), ['state-bools:2 isBusy, hasAnswer']);
  assert.deepEqual(await machines(model('    var isBusy = false', '@MainActor final class TalkModel')), [], 'one Bool is no machine');
});

test('a Bool derived from an enum, a constant, a static and a setting kept in the store are let through', async () => {
  const derived = '    enum Phase { case idle, busy }\n    private(set) var phase = Phase.idle\n    var isBusy: Bool { phase == .busy }\n    var hasAnswer: Bool { false }';
  assert.deepEqual(await machines(model(derived)), []);
  assert.deepEqual(await machines(model('    let isMac = true\n    static var isTesting = false\n    var isBusy = false')), []);
  const settings = '    private let store: UserDefaults\n    var liveText: Bool { didSet { keep(liveText, .liveText) } }\n    var hearsMac: Bool { didSet { keep(hearsMac, .hearsMac) } }\n    private func keep(_ value: Any?, _ key: Key) { store.set(value, forKey: key.rawValue) }';
  assert.deepEqual(await machines(model(settings, 'final class Preferences'), PREFERENCES), [], 'each is the person\'s own choice, kept as it changes');
  const unkept = '    var liveText: Bool { didSet { keep(liveText, .liveText) } }\n    var hearsMac: Bool { didSet { keep(hearsMac, .hearsMac) } }';
  assert.deepEqual(await machines(model(unkept, 'final class Preferences'), PREFERENCES), ['state-bools:2 liveText, hearsMac'], 'no store, no setting');
  assert.deepEqual(await machines(model(settings, 'final class TalkModel')), ['state-bools:3 liveText, hearsMac'], 'Preferences owns the settings; a flow kept in the store is a flow');
  const more = '    private let store: UserDefaults\n    var isBusy = false { didSet { store.set(isBusy, forKey: "b"); start() } }\n    var hasAnswer: Bool { didSet { self.store.set(hasAnswer, forKey: "a") } }\n    var wasAsked = false';
  assert.deepEqual(await machines(model(more, 'final class Preferences'), PREFERENCES), ['state-bools:3 isBusy, wasAsked'], 'a didSet that also starts work keeps no setting');
  const other = '    private let store: UserDefaults\n    var isBusy = false { didSet { note(isBusy) } }\n    var hasAnswer = false\n    private func note(_ value: Any?) { store.set(0, forKey: "n") }';
  assert.deepEqual(await machines(model(other, 'final class Preferences'), PREFERENCES), ['state-bools:3 isBusy, hasAnswer'], 'a function that keeps something else keeps no setting');
  assert.deepEqual(await machines(model(settings, '@Observable final class Preferences'), COMPONENT), ['state-bools:3 liveText, hearsMac'], 'another Preferences is no owner');
  assert.deepEqual(await machines(model(`    final class Preferences {\n${settings}\n    }`, 'enum Outer'), PREFERENCES), ['state-bools:4 liveText, hearsMac'], 'nor one inside another type');
  const second = '    private let store: UserDefaults\n    var isBusy = false { didSet { keep(isBusy, true) } }\n    var hasAnswer = false\n    private func keep(_ value: Bool, _ other: Bool) { store.set(other, forKey: "k") }';
  assert.deepEqual(await machines(model(second, 'final class Preferences'), PREFERENCES), ['state-bools:3 isBusy, hasAnswer'], 'the value goes where the function keeps');
  const told = '    private let store: UserDefaults\n    var isBusy = false { didSet { log(isBusy) } }\n    var hasAnswer = false\n    private func keep(_ value: Any?, _ key: Key) { store.set(value, forKey: key.rawValue) }';
  assert.deepEqual(await machines(model(told, 'final class Preferences'), PREFERENCES), ['state-bools:3 isBusy, hasAnswer'], 'a didSet that does not keep the value is no setting');
});

test('a Bool and an optional that one function moves together are one machine', async () => {
  const talk = '    private(set) var asked: String?\n    private(set) var isBusy = false\n    func ask(_ question: String) {\n        asked = question\n        Task { self.isBusy = true }\n    }';
  assert.deepEqual(await machines(model(talk)), ['state-bools:2 isBusy, asked']);
  const apart = '    private(set) var canPaste: Bool\n    private var used: String?\n    init() { canPaste = false; used = nil }\n    func paste() { canPaste = true }\n    func pick(_ id: String) { used = id }';
  assert.deepEqual(await machines(model(apart)), [], 'set apart, and together only in init: two facts');
  const handle = '    private(set) var isSaved = false\n    private var hiding: Task<Void, Never>?\n    func save() {\n        isSaved = true\n        hiding = later(.seconds(2)) { self.isSaved = false }\n    }';
  assert.deepEqual(await machines(model(handle)), [], 'a running task is the handle that cancels work, not a step of the flow');
  const kept = '    private let store: UserDefaults\n    var microphone: String? { didSet { keep(microphone, .microphone) } }\n    var hasChosen = false\n    func choose(_ id: String) { microphone = id; hasChosen = true }\n    private func keep(_ value: Any?, _ key: Key) { store.set(value, forKey: key.rawValue) }';
  assert.deepEqual(await machines(model(kept, 'final class Preferences'), PREFERENCES), [], 'an optional setting is a setting');
});

test('the models, and an @Observable class anywhere in PumaUI, are read; other types are not', async () => {
  const two = '    var isOpen = false\n    var isShown = false';
  assert.deepEqual(await machines(model(two, 'struct Look'), `${KIT}/PumaUI/App/Models/Look.swift`), ['state-bools:2 isOpen, isShown']);
  assert.deepEqual(await machines(model(two, '@Observable final class Stage'), COMPONENT), ['state-bools:2 isOpen, isShown']);
  assert.deepEqual(await machines(model(two, 'struct Stage'), COMPONENT), [], 'a view\'s own parts are not a model');
  assert.deepEqual(await machines(model(two, '@Observable final class Stage'), `${KIT}/PumaCore/Stage.swift`), [], 'outside PumaUI');
  assert.deepEqual(await machines(model(`    struct Inner {\n${two}\n    }`, 'enum Outer'), `${KIT}/PumaUI/App/Models/Look.swift`), ['state-bools:3 isOpen, isShown']);
});

test('a machine named in DEBT stays only as it is, and an entry that matches nothing is found', async () => {
  const two = model('    var isBusy = false\n    var hasAnswer = false');
  const entry = { path: MODELS, type: 'TalkModel', fields: ['isBusy', 'hasAnswer'], why: 'older than the rule' };
  assert.deepEqual(await machines(two, MODELS, [entry]), []);
  assert.deepEqual((await machines(model('    var isBusy = false\n    var hasAnswer = false\n    var wasAsked = false'), MODELS, [entry])).length, 2, 'a Bool more is found');
  assert.deepEqual(await machines(model('    var isBusy = false'), MODELS, [entry]), ['state-bools:1 take it out of DEBT in tools/native/lint-state.mjs']);
});

test('no machine is left in DEBT: each model is one enum, and new code gets no entry', () => {
  assert.deepEqual(state.DEBT.map(({ type }) => type), []);
});

