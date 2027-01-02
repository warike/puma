// The rules for a screen, a file in PumaUI/Features: it puts components together and calls models, and draws nothing.
// They go by names, not by spellings, so an alias, `.init` or `SwiftUI.` does not hide a look. None can be waived.
import { argumentsOf, callee, childOfType, descendants, isInside, isName } from './swift-tree.mjs';

export const SCREEN_RULES = {
  'raw-shape': 'A screen draws nothing: shapes, paths, pictures, gradients, materials, type and geometry come from Components',
  'raw-motion': 'A screen names no animation, curve or transition of its own; motion comes from Components',
  'raw-control': 'A control on a screen is a component; the system controls stand in Components',
  'screen-token': 'From the theme a screen names Metrics and Space only; colour, type, opacity, shadow and motion stay in Components',
  'screen-size': 'A size on a screen is a token from Metrics or Space, or 0',
  'screen-part': 'A screen declares no modifier, shape, style, layout, protocol or alias, and extends only its own types',
  'screen-view': 'A file in Features holds one view, named as the file and open to its page, that only composes',
  'raw-scroll-view': 'A screen does not scroll by itself: a page that scrolls is a PageScroll',
  'raw-section-header': 'A screen gives no text the look of a title or a header: use Title or SectionHeader',
  'raw-row-line': 'A screen holds no Spacer: a line with something at its end is a SpreadRow, a column with a foot a SpreadColumn',
};

/** Names a screen never writes. A colour is reported as `raw-color`. */
const DRAWN = new Set(['Path', 'Canvas', 'Rectangle', 'RoundedRectangle', 'UnevenRoundedRectangle', 'Circle', 'Ellipse', 'Capsule', 'Image',
  'EdgeInsets', 'CGFloat', 'CGSize', 'CGRect', 'CGPoint', 'CGAffineTransform', 'GraphicsContext', 'Spring', 'BlendMode', 'Angle', 'UnitPoint',
  'AttributedString', 'AttributeContainer', 'GeometryReader', 'GeometryProxy', 'AnyView', 'Layout']);
const DRAWN_KIND = /^[A-Z]\w*(Color|Font|Gradient|Shape|ShapeStyle|Material|Paint|Image|Style|Modifier|Effect|Transition|Animation|Animator|Representable|Renderer)$/;
const COLOUR_NAME = /^[A-Z]*Color$/;
/** Colours that SwiftUI gives as `.name`. */
export const COLOUR_MEMBERS = new Set(['white', 'black', 'red', 'green', 'blue', 'gray', 'orange', 'yellow', 'pink', 'purple', 'brown', 'cyan',
  'indigo', 'mint', 'teal', 'primary', 'secondary', 'tertiary', 'quaternary', 'quinary', 'accentColor', 'clear', 'separator', 'placeholder']);
const THEME_LOOKS = new Set(['Palette', 'Typeface', 'Opacity', 'Shadow', 'Motion']);
const THEME_SIZES = new Set(['Metrics', 'Space']);

const CURVES = new Set(['easeIn', 'easeOut', 'easeInOut', 'linear', 'smooth', 'snappy', 'bouncy', 'spring', 'interpolatingSpring', 'interactiveSpring',
  'timingCurve', 'repeatForever', 'repeatCount', 'delay', 'speed', 'animation', 'transaction', 'contentTransition', 'symbolEffect', 'phaseAnimator',
  'keyframeAnimator', 'matchedGeometryEffect', 'navigationTransition', 'PhaseAnimator', 'KeyframeAnimator']);
const TRANSITIONS = new Set(['opacity', 'scale', 'slide', 'move', 'push', 'offset', 'asymmetric', 'identity', 'blurReplace', 'combined', 'modifier', 'symbolEffect']);

const CONTROLS = new Set(['Toggle', 'Picker', 'Slider', 'Stepper', 'ProgressView', 'DatePicker', 'MultiDatePicker', 'ColorPicker', 'Gauge', 'GroupBox',
  'Table', 'OutlineGroup', 'DisclosureGroup', 'ControlGroup', 'TabView', 'LabeledContent', 'Label', 'Menu', 'NavigationLink', 'NavigationSplitView']);
/** What the system shows over or around a page, asked for with a modifier: `SheetLayer` and `pageSearch` in Components ask for it. */
const SYSTEM_PARTS = new Set(['sheet', 'fullScreenCover', 'searchable']);
/** Where the system draws the items itself, as rows of a menu. */
const MENUS = new Set(['Menu', 'MoreMenu', 'contextMenu']);

/** What scrolls, and the lists and forms of the system that scroll by themselves. */
const SCROLLS = new Set(['ScrollView', 'ScrollViewReader', 'List', 'Form']);
/** The styles of TextStyle that make a title or a header over a group. */
const TITLE_STYLES = new Set(['noteTitle', 'sheetTitle', 'pageTitle', 'heading', 'readingTitle', 'brand', 'caps']);

const SIZE_LABELS = new Set(['width', 'height', 'minWidth', 'idealWidth', 'maxWidth', 'minHeight', 'idealHeight', 'maxHeight', 'radius',
  'cornerRadius', 'spacing', 'minLength', 'length', 'x', 'y', 'lineWidth', 'horizontalSpacing', 'verticalSpacing']);
const SIZE_CALLS = new Set(['frame', 'padding', 'offset', 'position', 'Spacer']);

const PART = /(Style|Modifier|Shape|Representable|Effect|Transition|Renderer)$|^(Layout|Animatable|ShapeStyle|VisualEffect)$/;

const lastName = (node) => node?.text.split('.').at(-1).replace(/<.*/s, '') ?? '';

/** Each name, member and call in a screen. */
export function checkFeatureNode(node, report) {
  if (isName(node) && node.text.startsWith('`')) report(node, 'screen-part', `${node.text}: a name in backticks hides what it names`);
  if (isName(node) && /^[A-Z]/.test(node.text)) {
    if (COLOUR_NAME.test(node.text)) report(node, 'raw-color', node.text);
    else if (DRAWN.has(node.text) || DRAWN_KIND.test(node.text)) report(node, 'raw-shape', node.text);
    if (THEME_LOOKS.has(node.text)) report(node, 'screen-token', node.text);
    if (SCROLLS.has(node.text)) report(node, 'raw-scroll-view', node.text);
    if (node.text === 'Spacer') report(node, 'raw-row-line', node.text);
  }
  const isMember = node.parent?.type === 'navigation_suffix' || (node.parent?.type === 'prefix_expression' && node.parent.text.startsWith('.'));
  if (isName(node) && isMember && TITLE_STYLES.has(node.text)) report(node, 'raw-section-header', `.${node.text}`);
  if (node.type === 'prefix_expression' && node.text.startsWith('.')) {
    const member = node.namedChildren.at(-1)?.text ?? '';
    if (COLOUR_MEMBERS.has(member)) report(node, 'raw-color', `.${member}`);
    if (/Material$/.test(member)) report(node, 'raw-shape', `.${member}`);
  }
  if (node.type === 'call_expression') checkFeatureCall(node, report);
}

function checkFeatureCall(call, report) {
  const { name, node, receiver } = callee(call), args = argumentsOf(call);
  if (CURVES.has(name)) report(node, 'raw-motion', name);
  if (name === 'withAnimation' && args.length > 0) report(node, 'raw-motion', 'withAnimation with a curve');
  if (name === 'transition' && [...descendants(childOfType(call, 'call_suffix'))].some((inner) => inner.type === 'prefix_expression'
      && TRANSITIONS.has(inner.namedChildren.at(-1)?.text))) report(node, 'raw-motion', 'a transition of SwiftUI');
  // Even a named one would skip Reduce Motion: what comes and goes on a screen does it through `arrives`.
  else if (name === 'transition' && receiver) report(node, 'raw-motion', 'a transition: use arrives(_:)');
  if (CONTROLS.has(name) && !receiver && !isInside(call, MENUS)) report(node, 'raw-control', name);
  if (name === 'help' && receiver) report(node, 'raw-control', 'help: a tip is a Tip');
  if (SYSTEM_PARTS.has(name) && receiver) report(node, 'raw-control', `${name}: a part of Components asks the system for it`);
  for (const { label, value } of args) {
    const isSize = label ? SIZE_LABELS.has(label) : SIZE_CALLS.has(name);
    if (isSize && value && !isTokenSize(value)) report(value, 'screen-size', `${label ?? name}: ${value.text}`);
  }
  const isEdgesOnly = args.every(({ value }) => value?.type === 'prefix_expression' || value?.type === 'array_literal');
  if (name === 'padding' && receiver && args.length < 2 && isEdgesOnly) report(node, 'screen-size', 'padding without a size takes the system\'s');
}

/** Whether a size names only `Metrics`, `Space`, `.members` and 0. The condition of `a ? b : c` may be anything. */
function isTokenSize(node) {
  if (node.type === 'ternary_expression') return [node.childForFieldName('if_true'), node.childForFieldName('if_false')].every((branch) => branch && isTokenSize(branch));
  if (node.type === 'call_expression' || node.type === 'lambda_literal') return false;
  if (node.type === 'integer_literal' || node.type === 'real_literal') return Number(node.text) === 0;
  if (node.type === 'simple_identifier') {
    return node.parent?.type === 'navigation_suffix' || (node.parent?.type === 'prefix_expression' && node.parent.text.startsWith('.')) || THEME_SIZES.has(node.text);
  }
  return node.namedChildren.every(isTokenSize);
}

/** The types a screen declares: views that compose, and the data they need, and nothing that draws. */
export function checkFeatureTypes(tree, path, report, { isFeature }) {
  const declarations = [...descendants(tree.rootNode)];
  const isExtension = (node) => node.children.some((child) => child.type === 'extension');
  const types = declarations.filter((node) => node.type === 'class_declaration' && !isExtension(node));
  const own = new Set(types.map((node) => node.childForFieldName('name')?.text));
  const inherits = (node) => node.namedChildren.filter((child) => child.type === 'inheritance_specifier').map((child) => lastName(child.namedChild(0)));
  const views = new Set();
  for (const node of declarations) {
    if (node.type === 'typealias_declaration') report(node, 'screen-part', 'typealias');
    if (node.type === 'protocol_declaration') report(node, 'screen-part', 'protocol');
    if (node.type !== 'class_declaration') continue;
    const name = lastName(node.childForFieldName('name'));
    for (const parent of inherits(node)) if (PART.test(parent)) report(node, 'screen-part', `${name}: ${parent}`);
    if (isExtension(node) && !own.has(name)) report(node, 'screen-part', `extension ${name}`);
    if (inherits(node).includes('View')) views.add(name);
  }
  if (!isFeature) return;
  const file = path.split('/').at(-1).replace(/\.swift$/, '');
  for (const node of declarations) {
    if (node.type !== 'function_declaration' && node.type !== 'property_declaration') continue;
    const signature = node.text.split('{')[0], owner = enclosingType(node);
    if (/\bsome View\b|\bAnyView\b/.test(signature) && !(owner && views.has(owner))) {
      report(node, 'screen-view', `${owner ?? 'the file'} builds a view; only the page view does`);
    }
  }
  for (const node of types) {
    const name = node.childForFieldName('name')?.text;
    if (!views.has(name)) continue;
    const visibility = childOfType(childOfType(node, 'modifiers'), 'visibility_modifier')?.text ?? '';
    if (name !== file) report(node, 'screen-view', `${name} is not ${file}; a part that draws is a component, a part of the page is a file of its own`);
    else if (visibility.endsWith('private')) report(node, 'screen-view', `${name} is ${visibility}`);
    if (childOfType(node, 'type_parameters')) report(node, 'screen-view', `${name} holds other views: a container is a component`);
    for (const property of node.childForFieldName('body')?.namedChildren ?? []) {
      if (property.type !== 'property_declaration' || childOfType(property, 'computed_property')) continue;
      if (/@ViewBuilder|\bAnyView\b|\bsome View\b|->\s*some View/.test(property.text)) report(property, 'screen-view', `${name} holds other views: a container is a component`);
    }
  }
}

function enclosingType(node) {
  for (let current = node.parent; current; current = current.parent) {
    if (current.type === 'class_declaration') return lastName(current.childForFieldName('name'));
  }
  return null;
}
