/**
 * Jitsi Meet for Webship Workspace: a platform plugin.
 *
 * What the package carries is placed by the installer from the manifest: the builder and the CLI tool in the sites
 * folders, their functions and argparse under core/scripts/plugins/jitsi-meet/ (with the first feature of an app),
 * and its AI items (ai/ in this package) in the folder of their kind: the agents in AI Agents, the skill in AI Skills,
 * the command in AI Commands, the prompts in AI Prompts. The dashboard needs nothing drawn for it: the builder is in
 * the Build list because it is a cmd-*-project.sh, the row menus are the core's, the AI items are listed like any
 * other. What register() adds is what the assistant is told.
 *
 * Everything the dashboard is asked for goes through `api`; this package requires nothing from the dashboard's own
 * files, so it can be installed from npm and removed without a trace.
 */

import type { PluginApi } from '@webship.co/workspace-plugin-api';

/**
 * The plugin's name. A Jitsi Meet site is a DDEV project of type php (nginx in front of the web app): the plugin
 * claims it with .ddev/config.jitsi-meet.yaml, and the core's tools call its functions under jitsi-meet.
 */
export const PLATFORM = 'jitsi-meet';

/** The commands the installer places in every sites folder. */
export const COMMANDS = ['cmd-jitsi-meet-project.sh', 'cmd-tools-jitsi-meet-cli.sh'];

/** The agents the installer places in the AI Agents folder. */
export const AGENTS = ['jitsi-meet-site-builder', 'jitsi-meet-tester'];

/** The skill the installer places in the AI Skills folder (a folder each, with its SKILL.md). */
export const SKILLS = ['jitsi-meet-scenarios'];

/** The slash command the installer places in the AI Commands folder. */
export const AI_COMMANDS = ['jitsi-meet-test'];

/** The prompts the installer places in the AI Prompts folder: each a whole launch command for a new session. */
export const PROMPTS = ['jitsi-meet-build-and-test', 'jitsi-meet-scenarios-for-an-area'];

/** What the assistant is told about Jitsi Meet in this workspace. */
export function assistantContext(): string {
  return [
    'Jitsi Meet (a plugin, @webship.co/workspace-jitsi-meet): the video meeting server is built with',
    '`bash cmd-jitsi-meet-project.sh <name> --install --add-users` from a sites folder (dev, test, sandboxes, demos):',
    'a DDEV project of type php with no database container, whose nginx sends https://',
    '<name>.ddev.site to the web app; four more services from the official images (ghcr.io/jitsi web, prosody, jicofo, jvb) at a pinned release.',
    'A meeting starts once a host signs in (the XMPP server\'s own accounts: --add-users makes host and cohost); guests join with a name.',
    'No STUN server, no third-party request, no analytics; each container is capped at 1 GB.',
    '`--install` gives it the test settings of the step pack @webship-js/jitsi-meet-steps (English).',
    '`bash cmd-tools-jitsi-meet-cli.sh <name>',
    '` says what the server is; `--meetings` the meetings it holds, `--hosts` its hosts,',
    '`--restart` restarts the project, `--logs focus` shows a service\'s log, `--counts` says what it holds that a test run could change.',
    '`bash cmd-tools-testing.sh <name>',
    '` sets up webship-js with the meeting step pack (and Chromium\'s fake camera and microphone); `--run` runs the suite.',
    `For Jitsi Meet work, hand over to the agents ${AGENTS.map((a) => `\`${a}\``).join(' and ')}.`,
    `The plugin also places the skill ${SKILLS.map((a) => `\`${a}\``).join(', ')} (the step pack's phrases, by area) in ai-skills/,`,
    `the command ${AI_COMMANDS.map((a) => `\`/${a} <site>\``).join(', ')} in ai-commands/ and the prompts ${PROMPTS.map((a) => `\`${a}\``).join(' and ')} in ai-prompts/.`,
    'Never point a suite at a public meeting service, and never sign in to a vendor\'s service.',
  ].join(' ');
}

export function register(api: PluginApi): void {
  api.addAssistantContext(assistantContext);
}
