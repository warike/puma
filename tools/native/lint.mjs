// Runs every rule over the Swift sources. Needs Node only, so it runs anywhere: `make lint`.
import { spawnSync } from 'node:child_process';
import { existsSync, readdirSync, readFileSync, realpathSync } from 'node:fs';
import { join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';
import { lintPlace, lintTypes, targetFindings, untestedAdapters } from './lint-arch.mjs';
import { stateBools } from './lint-state.mjs';
import { fixedWaits, microphoneUse, ownWindows, sharedBoards, walkLaunches } from './lint-tests.mjs';
import { lintFile, repeatedChains } from './lint-ui.mjs';

const ROOT = fileURLToPath(new URL('../../', import.meta.url));
const read = (path) => ({ path, source: readFileSync(join(ROOT, path), 'utf8') });

function swiftIn(folder) {
  return readdirSync(join(ROOT, folder), { recursive: true, withFileTypes: true })
    .filter((entry) => entry.isFile() && entry.name.endsWith('.swift') && !entry.parentPath.includes('.build'))
    .map((entry) => read(relative(ROOT, join(entry.parentPath, entry.name))));
}

/** What the system finds by name: the iPhone app's Info.plist files and its UI tests, which the test runner runs. */
function systemNamed() {
  if (!existsSync(join(ROOT, 'apps/ios'))) return [];
  return readdirSync(join(ROOT, 'apps/ios'), { recursive: true, withFileTypes: true })
    .filter((entry) => entry.isFile() && (entry.name.endsWith('.plist') || (entry.parentPath.endsWith('Tests') && entry.name.endsWith('.swift'))))
    .map((entry) => readFileSync(join(entry.parentPath, entry.name), 'utf8'));
}

async function main() {
  const files = [...swiftIn('packages/PumaKit/Sources'), ...swiftIn('apps/macos/Sources'), ...(existsSync(join(ROOT, 'apps/ios')) ? swiftIn('apps/ios') : [])];
  const wordsOf = (folder) => swiftIn(folder).map(({ source }) => source).join('\n');
  const findings = [];
  for (const { path, source } of files) for (const finding of [...lintPlace(source, path), ...await lintFile(source, path)]) findings.push({ path, ...finding });
  findings.push(...await lintTypes(files, [wordsOf('packages/PumaKit/Tests'), ...systemNamed()].join('\n')), ...await repeatedChains(files), ...untestedAdapters(files, wordsOf('packages/PumaKit/Tests/PumaAdaptersTests')));
  findings.push(...fixedWaits([...swiftIn('packages/PumaKit/Tests'), ...swiftIn('apps/ios/Tests')]), ...await stateBools(files));
  const appTests = readdirSync(join(ROOT, 'apps')).map((app) => `apps/${app}/Tests`).filter((folder) => existsSync(join(ROOT, folder)));
  findings.push(...microphoneUse(['packages/PumaKit/Tests', ...appTests].flatMap(swiftIn)));
  findings.push(...ownWindows(['packages/PumaKit/Tests', ...appTests].flatMap(swiftIn)));
  findings.push(...sharedBoards([...swiftIn('packages/PumaKit/Tests'), ...swiftIn('packages/PumaKit/Sources/PumaCheck')]));
  findings.push(...walkLaunches(existsSync(join(ROOT, 'apps/ios/Tests')) ? swiftIn('apps/ios/Tests') : []));
  findings.push(...targetFindings(['packages/PumaKit/Package.swift', 'apps/macos/Package.swift', 'apps/macos/Info.plist'].map(read)));
  findings.push(...targetFindings(['packages/PumaKit/Package.swift', 'apps/ios/project.yml'].filter((path) => existsSync(join(ROOT, path))).map(read), 'iOS'));
  for (const { path, line, rule, message } of findings) console.log(`${path}:${line}: error [${rule}] ${message}`);
  console.log(`${files.length} Swift files, ${findings.length} finding(s)`);
  if (findings.length > 0) process.exitCode = 1;
}

if (process.argv[1] && realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)) {
  if (process.execArgv.includes('--liftoff-only')) await main();
  else process.exitCode = spawnSync(process.execPath, ['--liftoff-only', ...process.argv.slice(1)], { stdio: 'inherit' }).status ?? 1;
}
