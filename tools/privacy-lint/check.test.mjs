import assert from 'node:assert/strict';
import { test } from 'node:test';
import { check, RULES } from './check.mjs';

// Put together here, so this file has none of them.
const FIXTURES = {
  'home-folder': [['/Users', 'sam', 'notes'].join('/'), '~/Library/Application Support'],
  'mail-address': [['sam', 'company.com'].join('@'), 'anna.smit@example.com'],
  'private-host': [[192, 168, 1, 20].join('.'), 'version 1.2.3.4'],
  secret: ['ghp' + '_abcdefghijklmnop1234', 'risk-free'],
};

for (const rule of Object.keys(RULES)) {
  test(`${rule} is found, and its safe form is not`, () => {
    const [bad, good] = FIXTURES[rule];
    assert.deepEqual(check('a.swift', `ok\n${bad}`).map(({ line, rule: found }) => [line, found]), [[2, rule]]);
    assert.deepEqual(check('a.swift', good), []);
  });
}

test('a picture or a recording is refused, a font and the pictures of the README are not', () => {
  assert.equal(check('docs/note.png', '')[0].rule, 'recording');
  assert.equal(check('call.wav', '')[0].rule, 'recording');
  assert.equal(check('docs/pictures/call.mov', '')[0].rule, 'recording');
  assert.deepEqual(check('docs/pictures/home.png', ''), []);
  assert.deepEqual(check('Figtree.ttf', ''), []);
});

test('the address of its author is allowed in the licence, and nowhere else', () => {
  const author = `<${['sam', 'hocevar.net'].join('@')}>`;
  assert.deepEqual(check('LICENSE', author), []);
  assert.equal(check('README.md', author)[0].rule, 'mail-address');
  assert.equal(check('LICENSE', FIXTURES['mail-address'][0])[0].rule, 'mail-address');
});
