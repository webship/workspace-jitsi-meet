import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import path from 'path';
import { spawnSync } from 'child_process';

import { register, assistantContext, PLATFORM, COMMANDS, AGENTS } from '../src/index';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const read = (f: string) => fs.readFileSync(path.join(PKG, f), 'utf8');
const manifest = JSON.parse(read('package.json')).workspacePlugin;

test('the manifest names the platform, and every file it names ships', () => {
  assert.strictEqual(manifest.name, PLATFORM);
  const named = [...manifest.commands.files, ...manifest.scripts.functions, ...manifest.scripts.args, ...manifest.scripts.machine,
    ...manifest.ai.agents, ...manifest.ai.skills, ...manifest.ai.commands, ...manifest.ai.prompts, ...manifest.features];
  for (const f of named) assert.ok(fs.existsSync(path.join(PKG, f)), `${f} is in the package`);
  assert.deepStrictEqual(manifest.commands.files.map((f: string) => path.basename(f)), COMMANDS);
  assert.deepStrictEqual(manifest.ai.agents.map((f: string) => path.basename(f, '.md')), AGENTS);
  assert.deepStrictEqual(manifest.commands.types, ['sites'], 'the commands go to sites folders only');
  const files: string[] = JSON.parse(read('package.json')).files;
  for (const f of named) assert.ok(files.includes(f.split('/')[0]), `${f} is published with the package`);
  // The machine files land side by side in core/scripts/plugins/jitsi-meet/: no two may share a name.
  const names = manifest.scripts.machine.map((f: string) => path.basename(f));
  assert.strictEqual(new Set(names).size, names.length, 'the machine files have names of their own');
  assert.deepStrictEqual(names, ['site.feature'], 'the first feature of an app goes beside the functions');
});

test('every command finds the workspace by itself, names its folder, and sources its args from where the installer puts them', () => {
  for (const f of manifest.commands.files) {
    const src = read(f);
    assert.match(src, /^#!\/usr\/bin\/env bash/, `${f} is a bash script`);
    assert.match(src, /WORKSPACE_SCRIPTS="\$\{WORKSPACE_SCRIPTS:-\$\(cd "\$\(dirname "\$\{BASH_SOURCE\[0\]\}"\)\/\.\.\/core\/scripts" && pwd\)\}"/, `${f} locates the tooling from its own path`);
    assert.match(src, /workspace\.__WORKSPACE__\.settings\.yml/, `${f} loads the settings of the folder it is installed into`);
    assert.match(src, /source \$\{WORKSPACE_SCRIPTS\}\/plugins\/jitsi-meet\/args\/arg-[a-z-]+\.sh \|\| exit 1 ;/, `${f} reads its arguments from the plugin's args`);
    assert.match(src, /^distribution_name="jitsi-meet";$/m, `${f}: the user list of the core's tools is jitsi-meet`);
    const last = src.trim().split('\n').pop() as string;
    assert.match(read('scripts/functions/fun-jitsi-meet.sh'), new RegExp(`^function ${last.replace(/ ;$/, '')}\\(\\)`, 'm'), `${f} ends by calling a function the plugin defines`);
  }
  assert.match(read('commands/cmd-jitsi-meet-project.sh'), /^# workspace-name: Jitsi Meet/m, 'the builder carries the name the Build list shows');
  assert.doesNotMatch(read('commands/cmd-tools-jitsi-meet-cli.sh'), /^# workspace-name:/m, 'a tool is not a builder');
});

test('every shell script parses', () => {
  for (const f of [...manifest.commands.files, ...manifest.scripts.functions, ...manifest.scripts.args]) {
    const r = spawnSync('bash', ['-n', path.join(PKG, f)], { encoding: 'utf8' });
    assert.strictEqual(r.status, 0, `${f}: ${r.stderr}`);
  }
});

test('the claim file is the plugin\'s own name, and is a real overlay of the container tool', () => {
  const src = read('scripts/functions/fun-jitsi-meet.sh');
  assert.match(src, /\.ddev\/config\.jitsi-meet\.yaml/, 'the file the core reads as the plugin\'s claim (#490): config.<plugin>.yaml');
  assert.match(src, /^web_environment:\n  - JITSI_MEET_URL=http:\/\/meetweb:8000$/m, 'the claim tells the web container where the web app answers');
  assert.match(src, /^function set_jitsi_meet_users\(\) \{\n  users=\(host cohost\);\n\}/m, 'the default hosts');
  for (const fn of ['set', 'add', 'cancel']) {
    assert.match(src, new RegExp(`^function ${fn}_jitsi-meet_users\\(\\) \\{ ${fn}_jitsi_meet_users "\\$@" ; \\}$`, 'm'), `the core asks for ${fn}_jitsi-meet_users, by the plugin's name`);
  }
  assert.doesNotMatch(src, /^function testing_configure_jitsi-meet\(/m, 'the core runs every testing_configure_* function: a second name would run the hook twice');
});

test('the server is the official images, hosts sign in, nothing calls out, and every container is capped', () => {
  const src = read('scripts/functions/fun-jitsi-meet.sh');
  for (const image of ['web', 'prosody', 'jicofo', 'jvb']) {
    assert.match(src, new RegExp(`image: ghcr\\.io/jitsi/${image}:\\$\\{JITSI_MEET_VERSION\\}`), `the official ${image} image`);
  }
  assert.match(src, /ENABLE_AUTH: "1"/, 'a host signs in to start a meeting');
  assert.match(src, /ENABLE_GUESTS: "1"/, 'guests join with a name');
  assert.match(src, /ENABLE_P2P: "false"/, 'no peer-to-peer call (it would ask a public STUN server)');
  assert.match(src, /JVB_DISABLE_STUN: "1"/, 'the bridge asks no STUN server');
  assert.match(src, /ENABLE_THIRD_PARTY_REQUESTS: "false"/, 'no third-party request');
  assert.doesNotMatch(src, /AMPLITUDE|GOOGLE_ANALYTICS|MATOMO|JAAS|JWT_APP_SECRET/, 'no analytics, no vendor service');
  assert.doesNotMatch(src, /docker\.sock:/, 'the host\'s Docker socket is never mounted');
  assert.strictEqual((src.match(/mem_limit: 1g/g) || []).length, 5, 'web and the four services are each capped at 1 GB');
  assert.strictEqual((src.match(/memswap_limit: 1g/g) || []).length, 4, 'the four services do not swap past their cap');
  assert.match(src, /JICOFO_MAX_MEMORY: 512m/);
  assert.match(src, /VIDEOBRIDGE_MAX_MEMORY: 512m/);
  assert.doesNotMatch(src, /\n\s+ports:/, 'nothing is published on the host: the router reaches the app through the web container');
});

test('the functions carry the names the core\'s tools look for', () => {
  const src = read('scripts/functions/fun-jitsi-meet.sh');
  for (const fn of ['set_jitsi_meet_users', 'add_jitsi_meet_users', 'cancel_jitsi_meet_users', 'testing_configure_jitsi_meet', 'jitsi_meet_build', 'jitsi_meet_cli_tool']) {
    assert.match(src, new RegExp(`^function ${fn}\\(\\) \\{`, 'm'), `${fn} is defined`);
  }
  assert.match(src, /--project-type=php --docroot=public --webserver-type=nginx-fpm/, 'nginx in the web container, in front of the app');
  assert.match(src, /--nodejs-version=\$\(ddev_nodejs_version\)/, 'the project carries the Node.js of the workspace rule');
  assert.match(src, /--omit-containers=db/, 'no database container');
  assert.doesNotMatch(src, /ddev stop -y/, 'ddev stop takes no -y');
});

test('the help of --logs says which services it takes, and shows one', () => {
  assert.match(read('scripts/args/arg-jitsi-meet-cli.sh'), /Show the end of a service\\'s log: web, xmpp, focus or bridge\. Example: --logs focus/);
  assert.ok(read('README.md').includes('--logs focus'), 'the README shows it');
  assert.ok(read('ai/agents/jitsi-meet-site-builder.md').includes('--logs focus'), 'the site-builder agent shows it');
});

test('each agent is a definition the AI Agents folder can list: named after its file, described, on the fable model', () => {
  for (const f of manifest.ai.agents) {
    const src = read(f);
    const head = src.split('\n---\n')[0];
    assert.match(head, /^---\n/, `${f} opens with frontmatter`);
    assert.match(head, new RegExp(`^name: ${path.basename(f, '.md')}$`, 'm'));
    assert.match(head, /^description: .{80,}$/m, `${f} says when to use it`);
    assert.match(head, /^model: fable$/m);
    assert.match(head, /^tools:\n(  - \S+\n?)+/m);
    assert.match(src, /cmd-tools-testing\.sh|cmd-jitsi-meet-project\.sh/, `${f} names the plugin's commands`);
  }
  const tester = read('ai/agents/jitsi-meet-tester.md');
  assert.match(tester, /A suite keeps nothing on the server/);
  assert.match(tester, /No platform name in a step phrase/);
  assert.match(tester, /Playwright MCP browser first/);
});

test('register() adds the assistant context and nothing else', () => {
  const calls: string[] = [];
  const api: any = { name: 'jitsi-meet', addAssistantContext: (fn: () => string) => calls.push(fn()) };
  register(api);
  assert.strictEqual(calls.length, 1);
  assert.strictEqual(calls[0], assistantContext());
  for (const c of COMMANDS) assert.ok(calls[0].includes(c), `the assistant is told about ${c}`);
  for (const a of AGENTS) assert.ok(calls[0].includes(a), `the assistant is told about ${a}`);
});

test('the docs say container-based, name only what ships, and carry no personal value', () => {
  const docs = ['README.md', ...manifest.ai.agents, 'scripts/functions/fun-jitsi-meet.sh'];
  for (const f of docs) {
    const src = read(f);
    assert.doesNotMatch(src, /DDEV-only/i, `${f}: the workspace is container-based, DDEV by default`);
    assert.doesNotMatch(src, /\/home\/(?!YOUR_USER)[a-z]/, `${f} carries no personal path`);
    const mails = src.match(/[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[a-z]{2,}/g) || [];
    for (const m of mails) assert.match(m, /@example\.(com|org)$/, `${f}: ${m} is not an example address`);
  }
  for (const c of COMMANDS) assert.ok(read('README.md').includes(c), `the README lists ${c}`);
});
