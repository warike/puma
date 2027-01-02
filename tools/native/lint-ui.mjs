// The rules one file can break by itself: values that bypass the theme, screens that draw a look of their own, and
// state, tasks and lists that go wrong later. docs/native-conventions.md explains each.
import { SCREEN_RULES, checkFeatureNode, checkFeatureTypes } from './lint-screen.mjs';
import { argumentsOf, callee, chainOf, childOfType, closureOf, descendants, enclosing, isInside, isName, lineOf, numberIn, parser } from './swift-tree.mjs';

export const RULES = {
  'fixed-size': 'Sizes belong in Metrics, so controls share one height',
  'font-token': 'Font sizes belong in Typeface',
  'spacing-token': 'Room between things belongs in Space',
  'edge-token': 'An icon keeps Space.edge from the border of the shape it sits in: a glyph padded inside its shape gets Space.edge or more',
  'edge-icon': 'Every glyph is measured: an Image(systemName:) carries .edgeIcon(...), and a systemImage: sits on a .filled button, which marks it, so the walk measures its room in the shape it sits in',
  'radius-token': 'Corner radii belong in Metrics',
  'opacity-token': 'Opacities belong in Opacity',
  'effect-token': 'Shadows and blurs belong in Shadow and Space',
  'motion-token': 'Durations of motion belong in Motion',
  'raw-color': 'Colours come from Palette, so light and dark match',
  'raw-look': 'A screen puts Components together and draws no look of its own',
  'raw-button': 'A button on a screen takes a design style: .filled, .capsule, .row or .words',
  'raw-divider': 'A line between groups is a Hairline',
  'raw-hover': 'The pointer is followed by hoverHighlight and onPoint in Components',
  'raw-text-field': 'Text is typed into a field from Components',
  'raw-more-menu': 'What else can be done stands in a MoreMenu',
  'raw-copy': 'Copying goes through Clipboard and CopyButton',
  'raw-markdown': 'Markdown is read in MarkdownText only',
  'raw-shimmer': 'Endless motion goes through EndlessView, which holds still when the person asked for less motion',
  'glass-place': 'Glass is drawn in one place, Surface.glass, which gives it its fallback for Reduce Transparency; no other glass, no material that stands in for it',
  'raw-timer': 'Repeated work goes through every(_:_:) and later(_:_:), which can be cancelled',
  'raw-alert': 'Puma has one kind of alert: toasts.show(Toast(...)), drawn by ToastStack',
  'no-italic': 'Italics are hard to read for dyslexic readers',
  'copy-style': 'Text for the person uses an ellipsis character, never three dots',
  'foreach-indices': 'ForEach over indices loses its place when items move',
  'foreach-self-id': 'An id of \\.self or \\.offset breaks on equal values and on moves; give the value an id',
  'geometry-reader': 'GeometryReader takes all the room there is; use containerRelativeFrame or onGeometryChange',
  'geometry-scroll': 'A geometry callback only records; a scroll moved from inside it changes the geometry again',
  'state-init-call': '@State with a model runs its initializer on every update of the parent',
  'no-onappear-task': 'A Task in onAppear is never cancelled; use .task',
  'inline-binding': 'Binding(get:set:) outside Components hides state; bind a property of a model',
  'unwrapped-binding': 'Binding($optional) stops the app when the value goes away while its view still shows; pass the value, and a closure that reports a change',
  'global-defaults': 'UserDefaults.standard is shared state; take a store at init',
  'stream-buffer': 'An AsyncStream buffers without limit unless told',
  'detached-task': 'A Task an adapter starts and drops cannot be cancelled; store it',
  'strong-self-in-long-task': 'A looping Task in a class holds it for ever; capture [weak self]',
  'observer-without-cancel': 'An observer that is not kept cannot be removed',
  'unchecked-sendable-doc': '@unchecked Sendable needs a doc comment that names, in backticks, the queue or lock that guards it',
  'app-entry': 'An app\'s entry point only hosts the shell: no view of its own and no look (colour, type, frame, room, glass); PumaUI draws',
  ...SCREEN_RULES,
  unwaivable: 'This rule cannot be waived; make a general component',
};

/** The design system's rules: no comment silences them. */
const UNWAIVABLE = new Set(['app-entry', 'raw-look', 'raw-button', 'raw-divider', 'raw-hover', 'raw-color', 'raw-copy', 'raw-text-field', 'raw-more-menu',
  'raw-markdown', 'raw-shimmer', 'raw-alert', 'glass-place', 'unwrapped-binding', ...Object.keys(SCREEN_RULES)]);
/** On a screen the values cannot be waived either: a screen has no value of its own to explain. */
const UNWAIVABLE_ON_SCREEN = new Set(['fixed-size', 'font-token', 'spacing-token', 'edge-token', 'radius-token', 'opacity-token', 'effect-token', 'motion-token',
  'geometry-reader', 'no-italic']);
const isUnwaivable = (rule, place) => UNWAIVABLE.has(rule) || (place.isScreen && UNWAIVABLE_ON_SCREEN.has(rule));

const LOOK = new Set(['font', 'fontWeight', 'bold', 'italic', 'monospaced', 'foregroundStyle', 'foregroundColor', 'background', 'tint', 'clipShape',
  'cornerRadius', 'border', 'shadow', 'blur', 'contentShape', 'textCase', 'kerning', 'tracking', 'underline', 'fill', 'stroke', 'strokeBorder',
  'scrollContentBackground', 'accentColor', 'backgroundStyle', 'listRowBackground', 'presentationBackground', 'containerBackground',
  'toolbarBackground', 'preferredColorScheme', 'colorScheme', 'fontDesign', 'fontWidth', 'strikethrough', 'baselineOffset', 'lineSpacing',
  'textScale', 'dynamicTypeSize', 'imageScale', 'symbolRenderingMode', 'symbolVariant', 'brightness', 'contrast', 'saturation', 'grayscale',
  'hueRotation', 'colorInvert', 'colorMultiply', 'luminanceToAlpha', 'blendMode', 'compositingGroup', 'drawingGroup', 'mask', 'clipped',
  'scaleEffect', 'rotationEffect', 'rotation3DEffect', 'projectionEffect', 'transformEffect', 'visualEffect', 'glassEffect',
  'glassBackgroundEffect', 'controlSize', 'buttonBorderShape', 'containerShape', 'listRowSeparatorTint', 'listSectionSeparatorTint', 'redacted',
  'transformEnvironment', 'textRenderer']);
/** The styles of SwiftUI controls, but the two that take a style from Components. */
const SYSTEM_STYLE = /^[a-z]\w*Style$/;
const OWN_STYLES = new Set(['buttonStyle', 'textStyle']);
/** What `.environment(\.key, ...)` may not set on a screen. */
const LOOK_KEYS = new Set(['font', 'colorScheme', 'colorSchemeContrast', 'backgroundStyle', 'backgroundMaterial', 'legibilityWeight', 'controlSize',
  'imageScale', 'symbolRenderingMode', 'symbolVariants', 'dynamicTypeSize', 'displayScale', 'defaultMinListRowHeight', 'tint']);
const BUTTONS = new Set(['Button', 'ShareLink', 'Link', 'EditButton', 'RenameButton']);
const HOVERS = new Set(['onHover', 'onContinuousHover', 'hoverEffect', 'pointerStyle']);
const COPIES = new Set(['PasteButton', 'copyable', 'onCopyCommand', 'onCutCommand']);
const DESIGN_STYLE = /^\.(filled|capsule|row|words)\(/;
const SYSTEM_DRAWN = new Set(['Menu', 'MoreMenu', 'contextMenu', 'alert', 'confirmationDialog']);
const FIELDS = new Set(['TextField', 'SecureField', 'TextEditor']);
const COLOURS = new Set(['white', 'black', 'red', 'green', 'blue', 'gray', 'orange', 'yellow', 'pink', 'purple', 'brown', 'cyan', 'indigo', 'mint', 'teal']);
const SIZES = new Set(['width', 'height', 'minWidth', 'minHeight', 'maxWidth', 'maxHeight', 'idealWidth', 'idealHeight']);
const ANIMATIONS = new Set(['easeIn', 'easeOut', 'easeInOut', 'linear', 'smooth', 'snappy', 'bouncy', 'spring']);
const STACKS = new Set(['HStack', 'VStack', 'LazyVStack', 'LazyHStack']);
/** Modifiers that give a view the shape whose border an icon in it keeps its room from. A `.modifier(...)` may or may
 * only tint it: one that shapes, as `SideFill`, is left to the walk, which measures every icon at rest. */
const SHAPED = new Set(['background', 'clipShape', 'surface', 'hoverHighlight']);
/** `Space.edge`, and the room smaller than it. */
const EDGE = 8;
const NARROW = new Set(['Space.xxs', 'Space.xs']);
/** Other ways to tell the person something: the old line and note of the app, and the alerts of the system. */
const ALERT_TYPES = new Set(['Notices', 'DoneNote', 'NSAlert', 'UNUserNotificationCenter', 'UNMutableNotificationContent']);
const ALERT_CALLS = new Set(['alert', 'confirmationDialog']);

/** Where a file stands, and so which rules it follows. */
function placeOf(path) {
  const isTheme = path.includes('/PumaUI/Theme/'), isComponent = path.includes('/PumaUI/Components/');
  const isUI = path.includes('/PumaUI/');
  return { isTheme, isComponent, isUI, isGlass: path.endsWith('/PumaUI/Components/Surface.swift'), isScreen: isUI && !isTheme && !isComponent, isFeature: path.includes('/PumaUI/Features/'),
    isShell: path.includes('/PumaUI/App/Shell/'), isAdapter: path.includes('/PumaAdapters/'),
    isPackage: path.startsWith('packages/'), isStartup: path.includes('/PumaStartup/') || path.includes('/PumaCheck/'),
    isEntry: (path.startsWith('apps/ios/') && !path.startsWith('apps/ios/Tests/')) || path.startsWith('apps/macos/Sources/'),
    isHost: path.startsWith('apps/ios/Host/') };
}

/** What an entry point may not hold: the calls and properties of a look, the types that are one, and what makes a view. */
const ENTRY_LOOK = new Set([...LOOK, 'frame', 'padding', 'safeAreaPadding', 'offset', 'glassEffect', 'backgroundColor', 'tintColor', 'textColor',
  'cornerRadius', 'borderColor', 'borderWidth', 'shadowColor', 'alpha']);
const ENTRY_TYPES = new Set(['Color', 'UIColor', 'NSColor', 'CGColor', 'Font', 'UIFont', 'NSFont', 'Material', 'Glass', 'UIBlurEffect', 'UIVisualEffectView',
  'LinearGradient', 'RadialGradient', 'AngularGradient', 'Gradient']);
/** What makes a view of its own in an entry point. The walk's host app keeps its one `TextField`: it stands in for another app. */
const ENTRY_DRAWN = new Set(['Text', 'Image', 'Label', 'Button', 'VStack', 'HStack', 'ZStack', 'LazyVStack', 'LazyHStack', 'Grid', 'Spacer', 'Divider',
  'Rectangle', 'RoundedRectangle', 'Circle', 'Capsule', 'Ellipse', 'Path', 'Canvas', 'List', 'ScrollView', 'Form', 'Toggle', 'Picker', 'Slider', 'Menu',
  'TextField', 'SecureField', 'TextEditor', 'UILabel', 'UIImageView', 'UIButton', 'UIStackView', 'UIView', 'UITextField', 'UITextView', 'UISwitch',
  'UITableView', 'UIScrollView']);
/** The walk's host app stands in for another maker's app: its one field is what the keyboard types into. */
const HOST_FIELD = new Set(['TextField']);
/** What gives a UIKit view a look, set as a property: a screen, and the shell, set none of it. */
const UIKIT_LOOK = new Set(['backgroundColor', 'tintColor', 'textColor', 'cornerRadius', 'borderColor', 'borderWidth', 'shadowColor', 'shadowOpacity',
  'shadowRadius', 'alpha']);
const ENTRY_VIEWS = /^(View|ViewModifier|Shape|UIViewRepresentable|NSViewRepresentable|UIViewControllerRepresentable|NSViewControllerRepresentable)$|Style$/;

/** An entry point (`apps/ios`, `apps/macos/Sources`) declares no view and gives nothing a look: it hosts the shell. */
function checkEntry(node, report, place) {
  if (node.type === 'class_declaration') {
    const parents = node.namedChildren.filter((child) => child.type === 'inheritance_specifier').map((child) => child.text.split('.').at(-1).replace(/<.*/s, ''));
    const view = parents.find((parent) => ENTRY_VIEWS.test(parent));
    if (view) report(node, 'app-entry', `${node.childForFieldName('name')?.text}: ${view}`);
  }
  if (node.type === 'call_expression') {
    const { name, node: at } = callee(node);
    const isHostField = place.isHost && HOST_FIELD.has(name);
    if (ENTRY_LOOK.has(name) || SYSTEM_STYLE.test(name) || (ENTRY_DRAWN.has(name) && !isHostField)) report(at, 'app-entry', name);
  }
  if (node.type === 'navigation_suffix' && ENTRY_LOOK.has(node.namedChildren.at(-1)?.text)) report(node, 'app-entry', node.text.slice(1));
  if (isName(node) && ENTRY_TYPES.has(node.text)) report(node, 'app-entry', node.text);
}

/** Lines each `lint:allow <rules> <reason>` comment covers: its own and the next. A rule that cannot be waived is reported. */
function waivers(tree, place) {
  const allowed = new Map(), refused = [];
  for (const node of descendants(tree.rootNode)) {
    if (!node.type.endsWith('comment')) continue;
    for (const [, words] of node.text.matchAll(/lint:allow ((?:[\w-]+ ?)+)/g)) {
      for (const word of words.split(' ')) {
        if (!(word in RULES)) break;
        if (isUnwaivable(word, place)) refused.push({ node, word });
        for (const line of [lineOf(node), lineOf(node) + 1]) allowed.set(line, (allowed.get(line) ?? new Set()).add(word));
      }
    }
  }
  return { allowed, refused };
}

/** What is wrong in one Swift file, as `{ line, rule, message }`. */
export async function lintFile(source, path) {
  const tree = (await parser()).parse(source), place = placeOf(path), { allowed, refused } = waivers(tree, place);
  const findings = new Map();
  const report = (node, rule, detail = '') => {
    const line = lineOf(node);
    if (!isUnwaivable(rule, place) && allowed.get(line)?.has(rule)) return;
    findings.set(`${line}:${rule}`, { line, rule, message: detail ? `${RULES[rule]}: ${detail}` : RULES[rule] });
  };
  refused.forEach(({ node, word }) => report(node, 'unwaivable', word));
  if (place.isFeature || place.isShell) checkFeatureTypes(tree, path, report, place);
  for (const node of descendants(tree.rootNode)) {
    if (place.isEntry) checkEntry(node, report, place);
    if (place.isFeature) checkFeatureNode(node, report);
    if (node.type === 'call_expression') {
      if (place.isUI && !place.isTheme) checkTokens(node, report);
      if (place.isUI && !place.isTheme) checkEdge(node, report);
      if (place.isScreen) checkScreen(node, report);
      checkBehaviour(node, report, place);
    }
    checkNode(node, report, place, source);
  }
  return [...findings.values()].sort((a, b) => a.line - b.line);
}

function checkTokens(call, report) {
  const { name, node, receiver } = callee(call), args = argumentsOf(call);
  const literal = (labels) => args.some(({ label, value }) => labels.has(label) && (numberIn(value) ?? 0) !== 0);
  const first = new Set([null]);
  if (name === 'frame' && literal(SIZES)) report(node, 'fixed-size');
  if ((name === 'system' || name === 'custom') && literal(new Set(['size']))) report(node, 'font-token');
  if (name === 'padding' && literal(first)) report(node, 'spacing-token');
  if (STACKS.has(name) && !receiver && literal(new Set(['spacing']))) report(node, 'spacing-token');
  if (name === 'Spacer' && literal(new Set(['minLength']))) report(node, 'spacing-token');
  if ((name === 'offset' || name === 'lineSpacing') && literal(new Set([null, 'x', 'y']))) report(node, 'spacing-token');
  if (args.some(({ label, value }) => label === 'cornerRadius' && numberIn(value) !== null)) report(node, 'radius-token');
  if (name === 'opacity' && args.some(({ value }) => ((n) => n !== null && n > 0 && n < 1)(numberIn(value)))) report(node, 'opacity-token');
  if ((name === 'shadow' || name === 'blur') && literal(new Set(['radius', 'x', 'y']))) report(node, 'effect-token');
  if (ANIMATIONS.has(name) && literal(new Set(['duration']))) report(node, 'motion-token');
  if (name === 'Color' && !receiver && args.length > 0) report(node, 'raw-color');
}

/** A glyph padded with less room than `Space.edge` inside the shape it is then given, as
 * `Image(systemName: "mic").padding(Space.xs).background(Palette.card, in: .circle)`. Only the clear case: one padding
 * between the glyph, or a frame it is set in, and its shape. Padding outside the shape is room between controls; paddings
 * that add up, and shapes from a modifier, are left to the walk, which measures every glyph: each carries `.edgeIcon`. */
function checkEdge(call, report) {
  if (call.parent?.type === 'navigation_expression') return;
  const chain = chainOf(call), base = chain.length > 0 ? callee(chain[0]).receiver : call;
  const isFilled = chain.some((link) => callee(link).name === 'buttonStyle' && argumentsOf(link)[0]?.value.text.startsWith('.filled'));
  if (base?.type === 'call_expression' && argumentsOf(base).some(({ label }) => label === 'systemImage') && !isFilled) report(callee(base).node, 'edge-icon');
  if (base?.type !== 'call_expression' || callee(base).name !== 'Image' || !argumentsOf(base).some(({ label }) => label === 'systemName')) return;
  if (!chain.some((link) => callee(link).name === 'edgeIcon')) report(callee(base).node, 'edge-icon');
  const shaped = chain.findIndex((link) => SHAPED.has(callee(link).name));
  const inner = chain.slice(0, Math.max(shaped, 0)), framed = inner.findLastIndex((link) => callee(link).name === 'frame');
  const paddings = inner.slice(framed + 1).filter((link) => callee(link).name === 'padding');
  if (paddings.length !== 1) return;
  const amount = argumentsOf(paddings[0]).at(-1)?.value, number = numberIn(amount);
  if (NARROW.has(amount?.text.replace(/\s+/g, '')) || (number !== null && number < EDGE)) report(callee(paddings[0]).node, 'edge-token', amount.text);
}

function checkScreen(call, report) {
  const { name, node, receiver } = callee(call), args = argumentsOf(call), first = args[0]?.value;
  if (LOOK.has(name) || (SYSTEM_STYLE.test(name) && !OWN_STYLES.has(name))) report(node, 'raw-look', name);
  if (name === 'opacity' && receiver && first && !isShown(first)) report(node, 'raw-look', 'opacity other than 0 or 1');
  if (name === 'environment' && LOOK_KEYS.has(first?.text.replace(/^\\\./, '') ?? '')) report(node, 'raw-look', first.text);
  if (name === 'overlay' && first && !args[0].label && !isMadeView(first)) report(node, 'raw-look', `overlay of ${first.text}`);
  if (name === 'Divider' && !receiver) report(node, 'raw-divider');
  if (HOVERS.has(name)) report(node, 'raw-hover', name);
  if (COPIES.has(name)) report(node, 'raw-copy', name);
  if (FIELDS.has(name) && !receiver) report(node, 'raw-text-field', name);
  if (name === 'buttonStyle' && receiver && !DESIGN_STYLE.test(first?.text ?? '')) report(node, 'raw-button');
  const symbol = args.find(({ label }) => label === 'systemImage')?.value;
  if (symbol && !isWritten(symbol)) report(node, 'raw-more-menu', 'a symbol is written out, so it can be read');
  if (BUTTONS.has(name) && !receiver && !isInside(call, SYSTEM_DRAWN) && !hasStyle(call)) report(node, 'raw-button', name);
}

/** Whether a value is a view made here, as `Hairline()` or `Hairline().padding(Space.s)`, and not a style. */
function isMadeView(value) {
  for (let current = value; current?.type === 'call_expression';) {
    const { name, receiver } = callee(current);
    if (!receiver) return /^[A-Z]/.test(name);
    current = receiver;
  }
  return false;
}

const isWritten = (value) => value.type === 'ternary_expression' ? ['if_true', 'if_false'].every((field) => isWritten(value.childForFieldName(field)))
  : value.type === 'line_string_literal' && !value.text.includes('\\(');

/** Whether an opacity only shows or hides: 0, 1, or `isOn ? 1 : 0`. */
function isShown(value) {
  if (value.type === 'ternary_expression') return ['if_true', 'if_false'].every((field) => isShown(value.childForFieldName(field)));
  return value.type === 'integer_literal' && (value.text === '0' || value.text === '1');
}

/** Whether a modifier after this view gives it a button style. */
function hasStyle(call) {
  for (let current = call; current.parent?.type === 'navigation_expression' && current.parent.parent?.type === 'call_expression'; current = current.parent.parent) {
    if (callee(current.parent.parent).name === 'buttonStyle') return true;
  }
  return false;
}

function checkBehaviour(call, report, { isComponent, isAdapter }) {
  const { name, node, receiver } = callee(call), args = argumentsOf(call), closure = closureOf(call);
  if (name === 'ForEach' && args.length > 0) {
    const data = args[0].value.text, id = args.find(({ label }) => label === 'id')?.value.text.replace(/\s/g, '');
    if (/\.indices$|\.\.<\s*[\w.]+\.count$/.test(data)) report(node, 'foreach-indices');
    if (id === '\\.self' || id === '\\.offset' || id === '\\.element') report(node, 'foreach-self-id');
  }
  if (name === 'GeometryReader') report(node, 'geometry-reader');
  if ((name === 'onScrollGeometryChange' || name === 'onGeometryChange') && calls(childOfType(call, 'call_suffix'), 'scrollTo')) report(node, 'geometry-scroll');
  if (name === 'onAppear' && calls(closure, 'Task')) report(node, 'no-onappear-task');
  if (name === 'Binding' && args.length === 1 && !args[0].label) report(node, 'unwrapped-binding');
  if (name === 'Binding' && !receiver && args.some(({ label }) => label === 'get') && !isComponent) report(node, 'inline-binding');
  const isDropped = call.parent?.type === 'statements';
  const isReturned = isDropped && call.parent.namedChildCount === 1 && call.parent.parent?.type === 'lambda_literal';
  if ((name === 'addObserver' && args.some(({ label }) => label === 'forName') || name === 'sink' || name.startsWith('addGlobalMonitor')) && isDropped && !isReturned
      && enclosing(call, 'function_declaration')) report(node, 'observer-without-cancel');
  if (name === 'Task' && !receiver && closure) {
    if (isAdapter && isDropped) report(node, 'detached-task');
    const loops = [...descendants(closure)].some((inner) => inner.type === 'while_statement' || (inner.type === 'for_statement' && inner.children.some((child) => child.type === 'await')));
    const isInClass = enclosing(call, 'class_declaration')?.children.some((child) => child.type === 'class');
    if (loops && isInClass && !/^\{\s*\[[^\]]*(weak self|app|sound)[^\]]*\]/.test(closure.text)) report(node, 'strong-self-in-long-task');
  }
  if (name === 'AttributedString' && args.some(({ label }) => label === 'markdown') && !isComponent) report(node, 'raw-markdown');
  if ((name === 'TimelineView' || name === 'repeatForever') && !isComponent) report(node, 'raw-shimmer');
  if (name === 'italic') report(node, 'no-italic');
}

const calls = (node, name) => node !== null && [...descendants(node)].some((inner) => inner.type === 'call_expression' && callee(inner).name === name);

/** `AsyncStream` with a type in angle brackets reads as a comparison in this grammar, so its text decides. */
const STREAM = /^AsyncStream\b\s*(?:<[^{(]*>)?(?:\.makeStream)?\s*[({]/;
const STREAM_NODES = new Set(['call_expression', 'constructor_expression', 'comparison_expression']);

/** The system's glass, and the materials that would stand in for it. */
const GLASS = new Set(['glassEffect', 'glassBackgroundEffect']);
const GLASS_KINDS = new Set(['GlassEffectContainer', 'NSVisualEffectView', 'UIVisualEffectView', 'UIBlurEffect', 'UIGlassEffect']);

function checkNode(node, report, place, source) {
  if (place.isPackage && !place.isGlass) checkGlass(node, report);
  if (STREAM_NODES.has(node.type) && STREAM.test(node.text) && !/^[^{]*bufferingPolicy/.test(node.text)) report(node, 'stream-buffer');
  if (isName(node) && node.text === 'Timer') report(node, 'raw-timer');
  if (place.isPackage && isName(node) && ALERT_TYPES.has(node.text)) report(node, 'raw-alert', node.text);
  if (place.isPackage && node.type === 'call_expression' && ALERT_CALLS.has(callee(node).name)) report(callee(node).node, 'raw-alert', callee(node).name);
  if (isName(node) && node.text === 'NSPasteboard' && place.isScreen) report(node, 'raw-copy');
  if (node.type === 'line_string_literal' && place.isScreen && /^"ellipsis(?:\.[\w.]*)?"$/.test(node.text)) report(node, 'raw-more-menu');
  if (node.type === 'line_string_literal' && place.isScreen && /\*\*|__|~~|`[^`]+`/.test(node.text)) report(node, 'raw-markdown', 'markdown in a string');
  if (node.type === 'navigation_suffix' && place.isScreen && UIKIT_LOOK.has(node.namedChildren.at(-1)?.text)) report(node, 'raw-look', node.text.slice(1));
  if (node.type === 'line_str_text' && place.isUI && /[a-z]\.\.\.$/i.test(node.text)) report(node, 'copy-style');
  if (node.type === 'navigation_expression') {
    const text = node.text.replace(/\s+/g, '').replace(/^SwiftUI\./, '');
    if (text === 'UserDefaults.standard' && place.isPackage && !place.isStartup) report(node, 'global-defaults');
    if (place.isUI && !place.isTheme && text.startsWith('Color.') && COLOURS.has(text.slice(6)) && !isInside(node, new Set(['mask']))) report(node, 'raw-color');
  }
  if (node.type === 'property_declaration' && /@State\b/.test(node.text) && /=\s*\w+(Model|Store|Service|Motion)\(/.test(node.text)) report(node, 'state-init-call');
  if (node.type === 'call_expression' && callee(node).name === 'State' && /(Model|Store|Service|Motion)\(/.test(argumentsOf(node)[0]?.value.text ?? '')) report(node, 'state-init-call');
  if (node.type === 'class_declaration' && /@unchecked\s+Sendable/.test(node.text.split('{')[0]) && !namesGuard(source, lineOf(node))) report(node, 'unchecked-sendable-doc');
}

function checkGlass(node, report) {
  if (node.type === 'call_expression' && GLASS.has(callee(node).name)) report(callee(node).node, 'glass-place', callee(node).name);
  const member = node.type === 'prefix_expression' && node.text.startsWith('.') ? node.namedChildren.at(-1)?.text
    : node.type === 'navigation_expression' ? node.text.split('.').at(-1) : '';
  if (/^\w*Material$/.test(member ?? '') && !/^[A-Z]/.test(member)) report(node, 'glass-place', `.${member}`);
  if (isName(node) && GLASS_KINDS.has(node.text)) report(node, 'glass-place', node.text);
  if (node.type === 'navigation_expression' && node.text.replace(/\s+/g, '').replace(/^SwiftUI\./, '') === 'Material.bar') report(node, 'glass-place', 'Material.bar');
}

/** Whether the doc comment above a line names a queue or a lock in backticks. */
function namesGuard(source, line) {
  const lines = source.split('\n').slice(0, line - 1), doc = [];
  while (lines.at(-1)?.trim().startsWith('///')) doc.unshift(lines.pop());
  return /`\w*(queue|lock|mutex)\w*`/i.test(doc.join(' '));
}

/** Four modifiers in the same order, at three places in two files, belong in one component. */
export async function repeatedChains(files) {
  const parse = await parser(), sites = new Map();
  for (const { path, source } of files) {
    for (const node of descendants(parse.parse(source).rootNode)) {
      if (node.type !== 'call_expression') continue;
      const chain = chainOf(node).map((call) => `.${callee(call).name}${childOfType(call, 'call_suffix')?.text.replace(/\s+/g, ' ') ?? ''}`);
      for (let start = 0; start + 4 <= chain.length; start += 1) {
        const key = chain.slice(start, start + 4).join('');
        sites.set(key, [...(sites.get(key) ?? []), { path, line: lineOf(node) }]);
      }
    }
  }
  return [...sites].filter(([, found]) => found.length >= 3 && new Set(found.map(({ path }) => path)).size >= 2)
    .flatMap(([key, found]) => found.map((site) => ({ ...site, rule: 'dup-chain', message: `The same modifiers at ${found.length} places; make one component: ${key}` })));
}
