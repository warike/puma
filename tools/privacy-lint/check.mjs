// This repository is public. Refuses what belongs to one person or one machine: home folders, addresses, private
// hosts, keys, and pictures or recordings, which can show a real meeting.
import { execFileSync } from 'node:child_process';
import { readFileSync, realpathSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = fileURLToPath(new URL('../../', import.meta.url));

export const RULES = {
  'home-folder': { pattern: /(?:\/Users|\/home)\/[a-z][\w.-]*/i, message: 'A path in the home folder of one person' },
  'mail-address': { pattern: /[\w.+-]+@(?!example\.com\b|(?:users\.)?noreply\.)[a-z\d-]+(?:\.[a-z\d-]+)*\.[a-z]{2,}\b/i, message: 'A mail address; use one at example.com' },
  'private-host': { pattern: /\b(?:10\.\d+|192\.168|172\.(?:1[6-9]|2\d|3[01])|100\.(?:6[4-9]|[7-9]\d|1[01]\d|12[0-7]))\.\d+\.\d+\b|\b[\w-]+\.(?:ts\.net|lan|internal)\b(?!\()/, message: 'The address of a private machine' },
  secret: { pattern: /\b(?:ghp_|gho_|github_pat_|sk-|hf_|xox[abp]-|AKIA)[\w-]{12,}|BEGIN [A-Z ]*PRIVATE KEY/, message: 'A key or a token' },
};
const RECORDING = /\.(?:png|jpe?g|gif|webp|heic|pdf|mov|mp4|wav|mp3|m4a|caf|aiff?)$/i;
// Made by `make pictures`, where all that is said is invented.
const README_PICTURE = /^docs\/pictures\/[a-z]+\.png$/;
const BINARY = /\.ttf$/;
// The author of the licence, whose address is a part of its text.
const LICENCE_AUTHOR = /<sam@hocevar\.net>/;

/** What is private in one file, as `{ line, rule, message }`. */
export function check(path, source) {
  if (README_PICTURE.test(path)) return [];
  if (RECORDING.test(path)) return [{ line: 1, rule: 'recording', message: 'A picture, a film or a sound can show a real meeting' }];
  if (BINARY.test(path)) return [];
  return source.split('\n').flatMap((text, index) => Object.entries(RULES)
    .filter(([, { pattern }]) => pattern.test(path === 'LICENSE' ? text.replace(LICENCE_AUTHOR, '') : text)).map(([rule, { message }]) => ({ line: index + 1, rule, message })));
}

function main() {
  const files = execFileSync('git', ['ls-files', '-z', '--cached', '--others', '--exclude-standard'], { cwd: ROOT, encoding: 'utf8' }).split('\0').filter(Boolean);
  const findings = files.flatMap((path) => check(path, readFileSync(join(ROOT, path), 'utf8')).map((finding) => ({ path, ...finding })));
  for (const { path, line, rule, message } of findings) console.log(`${path}:${line}: error [${rule}] ${message}`);
  console.log(`${files.length} files, ${findings.length} private thing(s)`);
  if (findings.length > 0) process.exitCode = 1;
}

if (process.argv[1] && realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)) main();
