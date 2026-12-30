// The Swift syntax tree, and the questions the linters ask of it.
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
let loading;

/** The Swift parser, loaded once. Node needs `--liftoff-only`: V8's optimizing compiler runs out of memory on the grammar. */
export function parser() {
  loading ??= (async () => {
    const Parser = require('web-tree-sitter');
    await Parser.init();
    const swift = await Parser.Language.load(require.resolve('tree-sitter-wasms/out/tree-sitter-swift.wasm'));
    const instance = new Parser();
    instance.setLanguage(swift);
    return instance;
  })();
  return loading;
}

/** Every node under `node`, itself included, in source order. */
export function* descendants(node) {
  const stack = [node];
  while (stack.length > 0) {
    const current = stack.pop();
    yield current;
    for (let i = current.namedChildCount - 1; i >= 0; i -= 1) stack.push(current.namedChild(i));
  }
}

export const lineOf = (node) => node.startPosition.row + 1;
export const childOfType = (node, type) => node?.namedChildren.find((child) => child.type === type) ?? null;
export const isName = (node) => node.type === 'simple_identifier' || node.type === 'type_identifier';

/** The called name, its node, and what it is called on: `frame` and `x` in `x.frame(...)`. `X.init(...)` and
 * `SwiftUI.X(...)` are `X(...)`, so another spelling of a call does not hide it. */
export function callee(call) {
  const target = call.namedChild(0);
  if (target?.type === 'simple_identifier') return { name: target.text, node: target, receiver: null };
  if (target?.type === 'navigation_expression') return named(target);
  if (target?.type === 'prefix_expression') {
    const name = target.namedChildren.at(-1);
    return { name: name?.text ?? '', node: name ?? target, receiver: null };
  }
  return { name: '', node: target ?? call, receiver: null };
}

function named(target) {
  const name = childOfType(target, 'navigation_suffix')?.namedChildren.at(-1);
  let receiver = target.namedChild(0);
  if (name?.text === 'init' && receiver?.type === 'simple_identifier' && !['self', 'super', 'Self'].includes(receiver.text)) {
    return { name: receiver.text, node: receiver, receiver: null };
  }
  if (name?.text === 'init' && receiver?.type === 'navigation_expression') return named(receiver);
  if (receiver?.text === 'SwiftUI') receiver = null;
  return { name: name?.text ?? '', node: name ?? target, receiver };
}

/** `{ label, value }` for each argument in the parentheses. */
export function argumentsOf(call) {
  const list = childOfType(childOfType(call, 'call_suffix'), 'value_arguments');
  return (list?.namedChildren ?? []).filter((child) => child.type === 'value_argument')
    .map((arg) => ({ label: childOfType(arg, 'value_argument_label')?.text ?? null, value: arg.namedChildren.at(-1) }));
}

export const closureOf = (call) => childOfType(childOfType(call, 'call_suffix'), 'lambda_literal');

/** A number written out, or null. */
export function numberIn(node) {
  if (node?.type === 'integer_literal' || node?.type === 'real_literal') return Number(node.text.replaceAll('_', ''));
  if (node?.type === 'prefix_expression' && node.child(0)?.type === '-') {
    const value = numberIn(node.namedChildren.at(-1));
    return value === null ? null : -value;
  }
  return null;
}

/** Whether a node stands inside a call of one of `names`. */
export function isInside(node, names) {
  for (let current = node.parent; current; current = current.parent) {
    if (current.type === 'call_expression' && names.has(callee(current).name)) return true;
  }
  return false;
}

export function enclosing(node, type) {
  for (let current = node.parent; current; current = current.parent) if (current.type === type) return current;
  return null;
}

/** The modifiers after a view, from the view outwards: each call of `x.a().b()`. Empty for a call that others follow. */
export function chainOf(call) {
  if (call.parent?.type === 'navigation_expression') return [];
  const chain = [];
  for (let current = call; current?.type === 'call_expression'; current = callee(current).receiver) if (callee(current).receiver) chain.unshift(current);
  return chain;
}

const TYPE_WORDS = new Set(['struct', 'class', 'actor', 'enum', 'extension']);

/** The types a file declares at its top, as `{ name, node, isPrivate }`; extensions declare none. */
export function declaredTypes(tree) {
  return tree.rootNode.namedChildren.flatMap((node) => {
    const word = node.type === 'protocol_declaration' ? 'protocol'
      : node.type === 'class_declaration' ? node.children.find((child) => TYPE_WORDS.has(child.type))?.type : null;
    if (!word || word === 'extension') return [];
    const isPrivate = childOfType(childOfType(node, 'modifiers'), 'visibility_modifier')?.text.endsWith('private') ?? false;
    return [{ name: node.childForFieldName('name')?.text, node, isPrivate }];
  });
}
