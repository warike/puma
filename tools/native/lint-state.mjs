// No implicit state machines: a flow is one enum, with its data in the cases and one place that moves it, not Bools and
// optionals that can say two things at once. docs/native-conventions.md explains the rule and what it lets through.
import { childOfType, descendants, lineOf, parser } from './swift-tree.mjs';

export const RULES = {
  'state-bools': 'A flow is one enum with its data in its cases, not stored Bools, or a Bool and an optional moved together',
};

const UI = 'packages/PumaKit/Sources/PumaUI/';
const MODELS = `${UI}App/Models/`;

/**
 * The machines older than the rule, each named by its model and the fields the rule finds there, to be made one enum in
 * their own PR. A machine that changes is found again, and an entry that matches nothing any more is found too, so the
 * list only shrinks. New code gets no entry.
 */
export const DEBT = [
  { path: `${MODELS}MeetingModel.swift`, type: 'MeetingModel', fields: ['showsHint', 'isAssigning', 'id', 'search'],
    why: 'the look of the note on screen, reset field by field when another note comes' },
  { path: `${MODELS}NotetakerModel.swift`, type: 'NotetakerModel', fields: ['resumesNext', 'isQuitting'],
    why: 'what follows a finished note: hand it over, resume, or quit; quitting wins over a resume asked before' },
  { path: `${MODELS}Preferences.swift`, type: 'Preferences', fields: ['hasChosenWriter', 'writer'],
    why: 'not chosen, nobody, or one writer: false with a writer says two things' },
  { path: `${MODELS}ShortcutsModel.swift`, type: 'ShortcutsModel', fields: ['isShown', 'isSaved', 'listening', 'refusal'],
    why: 'the sheet: closed, or open and listening, refused or just saved' },
  { path: `${MODELS}TalkModel.swift`, type: 'TalkModel', fields: ['isBusy', 'asked', 'trouble'],
    why: 'a question: none, waiting for a writer, being answered, answered, or failed' },
];

/** The declared type's members: its stored `var`s, one per name, and its functions. */
function membersOf(type) {
  const body = childOfType(type, 'class_body'), stored = [], functions = [];
  for (const member of body?.namedChildren ?? []) {
    if (member.type === 'function_declaration') functions.push(member);
    if (member.type !== 'property_declaration') continue;
    const modifiers = childOfType(member, 'modifiers')?.namedChildren ?? [];
    if (modifiers.some((modifier) => modifier.type === 'property_modifier' && /^(?:static|class)$/.test(modifier.text))) continue;
    const isVar = childOfType(member, 'value_binding_pattern')?.text === 'var';
    let binding = null;
    const cursor = member.walk();
    for (let more = cursor.gotoFirstChild(); more; more = cursor.gotoNextSibling()) {
      const child = cursor.currentNode(), field = cursor.currentFieldName();
      if (field === 'name') stored.push(binding = { name: child.text, node: child, isVar, type: null, value: null, computed: false, didSet: null });
      else if (!binding) continue;
      else if (child.type === 'type_annotation') binding.type = child.childForFieldName('name') ?? child.namedChildren.at(-1);
      else if (field === 'value') binding.value = child;
      else if (field === 'computed_value' || child.type === 'computed_property') binding.computed = true;
      else if (child.type === 'willset_didset_block') binding.didSet = childOfType(child, 'didset_clause');
    }
    cursor.delete();
  }
  return { stored: stored.filter((binding) => binding.isVar && !binding.computed), all: stored, functions };
}

const isBool = ({ type, value }) => type?.text === 'Bool' || (!type && value?.type === 'boolean_literal');
/** An optional, but not a running `Task`: that is the handle that cancels work, not a step of the flow. */
const isOptional = ({ type }) => (type?.type === 'optional_type' || /^Optional\s*</.test(type?.text ?? '')) && !/^(?:Optional\s*<\s*)?Task\b/.test(type.text);

/** The call's name and what it is called on, as written: `set` and `store` in `store.set(...)`. */
function calleeOf(call) {
  const target = call.namedChild(0);
  if (target?.type === 'simple_identifier') return { name: target.text, receiver: null };
  if (target?.type !== 'navigation_expression') return { name: '', receiver: null };
  const receiver = target.namedChild(0)?.text ?? '';
  return { name: childOfType(target, 'navigation_suffix')?.namedChildren.at(-1)?.text ?? '', receiver };
}

const calls = (node) => [...descendants(node)].filter((child) => child.type === 'call_expression');

/**
 * The settings: stored values the type keeps in its `UserDefaults` at every change. The `didSet` hands the value itself
 * to `store.set`, or to a function of the type that calls it. A setting is a person's own choice, read back at the next
 * start; it describes no step of a flow.
 */
function settingsOf({ all, stored, functions }) {
  const stores = new Set(all.filter(({ type }) => type?.text === 'UserDefaults').map(({ name }) => name));
  if (stores.size === 0) return new Set();
  const writes = (call) => { const { name, receiver } = calleeOf(call); return name === 'set' && stores.has(receiver.replace(/^self\./, '')); };
  const keepers = new Set(functions.filter((fn) => calls(fn).some(writes)).map((fn) => fn.childForFieldName('name')?.text));
  const keeps = (call) => { const { name, receiver } = calleeOf(call); return writes(call) || (keepers.has(name) && (!receiver || receiver === 'self')); };
  const mentions = (node, name) => [...descendants(node)].some((child) => child.type === 'simple_identifier' && child.text === name);
  return new Set(stored.filter(({ name, didSet }) => didSet && calls(didSet).some((call) => keeps(call) && mentions(call, name))).map(({ name }) => name));
}

/** The stored names one function sets: `x = …`, `self.x = …`, `x.toggle()`, also inside the closures it starts. */
function setBy(fn) {
  const names = new Set();
  for (const node of descendants(fn)) {
    const target = node.type === 'assignment' ? node.childForFieldName('target')?.text
      : node.type === 'call_expression' && calleeOf(node).name === 'toggle' ? calleeOf(node).receiver : null;
    const name = /^(?:self\.)?(\w+)$/.exec(target ?? '')?.[1];
    if (name) names.add(name);
  }
  return names;
}

/** The fields of one type that make an implicit machine, in the order they are declared; empty when there is none. */
function machineOf(type) {
  const members = membersOf(type), settings = settingsOf(members);
  const state = members.stored.filter(({ name }) => !settings.has(name));
  const bools = state.filter(isBool), optionals = state.filter(isOptional), found = new Set();
  if (bools.length >= 2) for (const { name } of bools) found.add(name);
  for (const fn of members.functions) {
    const set = setBy(fn), movedBools = bools.filter(({ name }) => set.has(name)), movedOptionals = optionals.filter(({ name }) => set.has(name));
    if (movedBools.length > 0 && movedOptionals.length > 0) for (const { name } of [...movedBools, ...movedOptionals]) found.add(name);
  }
  const fields = [...bools, ...optionals].filter(({ name }) => found.has(name));
  return { fields: fields.map(({ name }) => name), line: Math.min(...fields.map(({ node }) => lineOf(node))) };
}

/** The types the rule reads: every one in the models, and an `@Observable` class anywhere in PumaUI. */
function readTypes(tree, path) {
  return [...descendants(tree.rootNode)].filter((node) => {
    if (node.type !== 'class_declaration' || !childOfType(node, 'class_body')) return false;
    const observable = childOfType(node, 'modifiers')?.namedChildren.some((modifier) => modifier.type === 'attribute' && /^@Observable\b/.test(modifier.text));
    return path.startsWith(MODELS) || observable;
  });
}

const same = (a, b) => a.length === b.length && a.every((name) => b.includes(name));

/** The implicit machines in PumaUI's models that `debt` does not name as they are, and entries of `debt` that match none. */
export async function stateBools(files, debt = DEBT) {
  const parse = await parser(), findings = [], used = new Set();
  for (const { path, source } of files.filter(({ path }) => path.startsWith(UI))) {
    for (const type of readTypes(parse.parse(source), path)) {
      const name = type.childForFieldName('name')?.text, { fields, line } = machineOf(type);
      if (fields.length === 0) continue;
      const entry = debt.find((known) => known.path === path && known.type === name && same(known.fields, fields));
      if (entry) used.add(entry);
      else findings.push({ path, line, rule: 'state-bools', message: `${RULES['state-bools']}: ${name}: ${fields.join(', ')}` });
    }
  }
  for (const entry of debt.filter((known) => !used.has(known))) {
    findings.push({ path: entry.path, line: 1, rule: 'state-bools', message: `${entry.type} no longer has ${entry.fields.join(', ')} as they are: take it out of DEBT in tools/native/lint-state.mjs` });
  }
  return findings;
}
