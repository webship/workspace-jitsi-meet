import test from 'node:test';
import assert from 'node:assert';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawnSync } from 'child_process';

// Compiled, these tests run from dist/tests, so the package root is one folder further up.
const PKG = fs.existsSync(path.join(__dirname, '..', 'package.json')) ? path.join(__dirname, '..') : path.join(__dirname, '..', '..');
const FUNCTIONS = path.join(PKG, 'scripts', 'functions', 'fun-jitsi-meet.sh');

// The cucumber.js webship-js scaffolds, as far as the testing hook reads it.
// The playwright.config.ts webship-js scaffolds, as far as the testing hook reads it.
const PLAYWRIGHT = `const chromiumArgs: string[] = [
  '--no-sandbox',
  '--disable-infobars',
  '--start-maximized',
];
const config = {
  contextOptions: {
    viewport: null,
    ignoreHTTPSErrors: true,
  },
};
`;

const SCAFFOLD = `module.exports = {
  default: {
    requireModule: ['tsx/cjs'],
    require: [
      'node_modules/webship-js/tests/step-definitions/**/*.js',          // Webship-js core step definitions.
      'tests/step-definitions/**/*.js',                                  // Your custom step definitions.
    ],
    paths: ['tests/features/**/*.feature'],
    worldParameters: {
      launchUrl: process.env.LAUNCH_URL || 'http://localhost:8080',
    },
  },
};
`;

/**
 * A project folder with the testing stack scaffolded, and the tooling folder the installer would have filled. An app
 * of this plugin has the builder's .ddev/config.jitsi-meet.yaml.
 */
function project(kind: 'jitsi-meet' | 'drupal') {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'jitsi-meet-plugin-'));
  const dir = path.join(root, 'dev', 'site1');
  fs.mkdirSync(path.join(dir, '.ddev'), { recursive: true });
  fs.writeFileSync(path.join(dir, '.ddev', 'config.yaml'), `name: site1\ntype: ${kind === 'drupal' ? 'drupal11' : 'php'}\n`);
  if (kind === 'jitsi-meet') {
    fs.writeFileSync(path.join(dir, '.ddev', 'config.jitsi-meet.yaml'), 'web_environment:\n  - JITSI_MEET_URL=http://meetweb:8000\n');
  }
  fs.writeFileSync(path.join(dir, 'cucumber.js'), SCAFFOLD);
  fs.writeFileSync(path.join(dir, 'playwright.config.ts'), PLAYWRIGHT);
  fs.writeFileSync(path.join(dir, 'package.json'), JSON.stringify({ name: 'site1', devDependencies: { 'webship-js': '^2.0.22' } }, null, 2));
  const scripts = path.join(root, 'core', 'scripts');
  const plugin = path.join(scripts, 'plugins', 'jitsi-meet');
  fs.mkdirSync(plugin, { recursive: true });
  fs.copyFileSync(path.join(PKG, 'testing/site.feature'), path.join(plugin, 'site.feature'));
  return { root, dir, scripts };
}

/**
 * Run bash with the plugin's functions sourced and `ddev` replaced by a recorder of its command lines.
 */
function bash(script: string, env: Record<string, string> = {}) {
  const fake = [
    'ddev() {',
    '  echo "ddev $*" >> "${DDEV_LOG:-/dev/null}" ;',
    '  local body ; body="$(printf "%s" "$*" | sed -n "s#.*--data-binary @/var/www/html/\\([^ ]*\\).*#\\1#p")" ;',
    '  if [ -n "${body}" ] && [ -f "${body}" ] ; then stat -c %a "${body}" >> "${DDEV_STDIN:-/dev/null}" ; cat "${body}" >> "${DDEV_STDIN:-/dev/null}" ; fi ;',
    '  case "$*" in',
    '    *"curl"*) echo \'{}\' ;;',
    '    *) if [ ! -t 0 ] ; then cat > /dev/null ; fi ;;',
    '  esac',
    '  return 0 ;',
    '}',
  ].join('\n');
  return spawnSync('bash', ['-c', `${fake}\nsource ${FUNCTIONS}\n${script}`], { encoding: 'utf8', env: { ...process.env, ...env } });
}

test('the core\'s user tools: the hosts host and cohost, made and removed in the XMPP server, the password never on a command line', () => {
  const p = project('jitsi-meet');
  const log = path.join(p.root, 'ddev.log');
  const r = bash(`cd "${p.root}" ; distribution_name=jitsi-meet ; set_\${distribution_name}_users ; echo "users=\${users[*]}" ; add_\${distribution_name}_users ; cancel_\${distribution_name}_users`, { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1', DDEV_LOG: log, JITSI_MEET_HOST_PASSWORD: 'a-secret-of-the-test' });
  assert.strictEqual(r.status, 0, r.stderr + r.stdout);
  assert.match(r.stdout, /^users=host cohost$/m);
  const ran = fs.readFileSync(log, 'utf8');
  assert.match(ran, /exec -s meetxmpp prosodyctl --config \/run\/prosody\/config\/prosody\.cfg\.lua shell user create host@meet\.jitsi "\$\(cat \/mnt\/ddev_config\/\.host-password\)"/, 'the password is read from a file in the container');
  assert.match(ran, /shell user delete cohost@meet\.jitsi/);
  assert.doesNotMatch(ran, /a-secret-of-the-test/, 'the password is on no command line');
  assert.ok(!fs.existsSync(path.join(p.dir, '.ddev', '.host-password')), 'the password file is gone');
  assert.match(r.stdout, /the host host could not be made/, 'the tools ran in the project, from the sites folder\'s parent');
});

test('the builder refuses a bad name before it changes anything', () => {
  const p = project('jitsi-meet');
  const env = { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', DDEV_LOG: path.join(p.root, 'ddev.log') };
  const fn = 'trim_project_name() { : ; } ; drop_database() { echo dropped ; } ; ddev_nodejs_version() { echo 24 ; } ; ddev_up() { : ; } ;';
  const name = bash(`${fn} jitsi_meet_build`, { ...env, PROJECT_NAME: 'My_Site' });
  assert.notStrictEqual(name.status, 0);
  assert.match(name.stdout, /must be small letters, digits and dashes/);
  assert.doesNotMatch(name.stdout, /dropped/, 'nothing was dropped');
});

test('the project files: four services, nginx in front, the claim, two passwords of its own; English with --install', () => {
  const p = project('jitsi-meet');
  const r = bash(`PROJECT_NAME=site1 ; jitsi_meet_write_ddev_config "${p.dir}" yes`);
  assert.strictEqual(r.status, 0, r.stderr);
  const composeFile = path.join(p.dir, '.ddev', 'docker-compose.jitsi-meet.yaml');
  const compose = fs.readFileSync(composeFile, 'utf8');
  assert.match(compose, /image: ghcr\.io\/jitsi\/web:stable-11653/);
  assert.match(compose, /image: ghcr\.io\/jitsi\/jvb:stable-11653/);
  assert.match(compose, /PUBLIC_URL: "https:\/\/site1\.ddev\.site"/);
  assert.match(compose, /DEFAULT_LANGUAGE: "en"/);
  assert.match(compose, /container_name: ddev-\$\{DDEV_SITENAME\}-meetweb/, 'the compose variable is written for the container tool, not expanded');
  assert.match(compose, /JICOFO_AUTH_PASSWORD: "[0-9a-f]{32}"/, 'a password of its own');
  assert.strictEqual(fs.statSync(composeFile).mode & 0o777, 0o600, 'the compose file with the passwords is the owner\'s only');
  assert.strictEqual(fs.statSync(path.join(p.dir, '.ddev', 'meet-passwords')).mode & 0o777, 0o600);
  assert.doesNotMatch(compose, /docker\.sock:|\/proc:|\/sys:/, 'nothing of the host is mounted');
  const nginx = fs.readFileSync(path.join(p.dir, '.ddev', 'nginx_full', 'nginx-site.conf'), 'utf8');
  assert.match(nginx, /proxy_pass \$app;/);
  assert.match(nginx, /proxy_set_header Upgrade \$http_upgrade;/, 'websockets pass');
  assert.ok(fs.existsSync(path.join(p.dir, '.ddev', 'config.jitsi-meet.yaml')));
  const installed = bash(`jitsi_meet_is_installed "${p.dir}" && echo yes`);
  assert.match(installed.stdout, /^yes$/m);
  // A second build keeps the passwords; without --install the web app follows the browser's language.
  const bare = bash(`PROJECT_NAME=site1 ; jitsi_meet_write_ddev_config "${p.dir}" no`);
  assert.strictEqual(bare.status, 0, bare.stderr);
  const again = fs.readFileSync(composeFile, 'utf8');
  assert.match(again, /DEFAULT_LANGUAGE: ""/);
  assert.strictEqual(again.match(/JICOFO_AUTH_PASSWORD: "[0-9a-f]+"/)![0], compose.match(/JICOFO_AUTH_PASSWORD: "[0-9a-f]+"/)![0], 'the passwords stay');
  assert.strictEqual(bash(`jitsi_meet_is_installed "${p.dir}" && echo yes`).stdout, '');
});

test('the testing hook adds the pack, the tags and the pack\'s settings, once', () => {
  const p = project('jitsi-meet');
  const env = { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1' };
  const first = bash(`testing_configure_jitsi_meet "${p.dir}"`, env);
  assert.strictEqual(first.status, 0, first.stderr + first.stdout);
  const pkg = JSON.parse(fs.readFileSync(path.join(p.dir, 'package.json'), 'utf8'));
  assert.strictEqual(pkg.devDependencies['@webship-js/jitsi-meet-steps'], '^2.0.0');
  const cucumber = fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8');
  assert.match(cucumber, /'node_modules\/webship-js\/tests\/step-definitions\/\*\*\/\*\.js',.*\n\s+'node_modules\/@webship-js\/jitsi-meet-steps\/tests\/step-definitions\/\*\*\/\*\.js',/, 'the pack after webship-js');
  assert.match(cucumber, /tags: process\.env\.CUCUMBER_TAGS \|\| 'not @wip and not @must-fail',/);
  assert.match(cucumber, /meeting: \{ joinWait: Number\(process\.env\.MEETING_JOIN_WAIT\) \|\| 30000 \},/, 'the pack\'s settings');
  assert.match(cucumber, /host: \{ username: 'host', password: process\.env\.MEETING_HOST_PASSWORD \|\| 'meeting-host-1234' \},/, 'the hosts');
  assert.match(cucumber, /javascript: \{ mode: .*ignore: 'Strophe\|WebSocket connection\|xmpp/, 'the console noise of the meeting app');
  assert.match(cucumber, /process\.env\.LAUNCH_URL \|\| 'https:\/\/site1\.ddev\.site'/, 'the address of the app');
  const feature = fs.readFileSync(path.join(p.dir, 'tests', 'features', 'site.feature'), 'utf8');
  assert.match(feature, /join the meeting "site-check" as the host "host" named "Hana"/, 'a first feature');
  const playwright = fs.readFileSync(path.join(p.dir, 'playwright.config.ts'), 'utf8');
  assert.match(playwright, /'--disable-infobars',\n  '--use-fake-device-for-media-stream',\n  '--use-fake-ui-for-media-stream',/, 'the fake camera and microphone');
  assert.match(playwright, /ignoreHTTPSErrors: true,\n    permissions: browser === 'chromium' \? \['camera', 'microphone'\] : \[\],/, 'allowed for the site');
  assert.match(playwright, /viewport: \{ width: 1600, height: 1000 \},/);
  // A second run adds nothing and resets nothing.
  const again = bash(`testing_configure_jitsi_meet "${p.dir}"`, env);
  assert.strictEqual(again.status, 0, again.stderr);
  assert.strictEqual(fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8'), cucumber, 'the second run changes nothing in cucumber.js');
  assert.strictEqual(fs.readFileSync(path.join(p.dir, 'playwright.config.ts'), 'utf8'), playwright, 'nor in playwright.config.ts');
});

test('the testing hook leaves a project of another platform alone', () => {
  const p = project('drupal');
  const r = bash(`testing_configure_jitsi_meet "${p.dir}"`, { WORKSPACE_ROOT: p.root, WORKSPACE_SCRIPTS: p.scripts, doc_name: 'dev', PROJECT_NAME: 'site1' });
  assert.strictEqual(r.status, 0, r.stderr);
  assert.strictEqual(fs.readFileSync(path.join(p.dir, 'cucumber.js'), 'utf8'), SCAFFOLD);
  assert.strictEqual(fs.readFileSync(path.join(p.dir, 'playwright.config.ts'), 'utf8'), PLAYWRIGHT);
  assert.strictEqual(r.stdout, '');
});
