<p align="center"><img src="https://raw.githubusercontent.com/webship/jitsi-meet-steps/2.0.x/assets/logo.svg" alt="Jitsi Meet logo" width="120"></p>

# @webship.co/workspace-jitsi-meet

<!-- links:start -->
**Links:** [npm](https://www.npmjs.com/package/@webship.co/workspace-jitsi-meet) · [GitHub](https://github.com/webship/workspace-jitsi-meet) · [Issues](https://github.com/webship/workspace-jitsi-meet/issues) · [Releases](https://github.com/webship/workspace-jitsi-meet/releases) · [Webship Workspace](https://webship.co/docs/webship-workspace/1.0.x)
<!-- links:end -->

Jitsi Meet for the [Webship Workspace](https://github.com/webship/workspace) dashboard: a builder that makes the video
meeting server in containers (from its official images: the web app, the XMPP server, the conference focus and the
video bridge), with hosts who sign in to start a meeting and guests who join with a name; the test settings of the
step pack; a tool that reads its state, the meetings it holds, its hosts, a service's log and what it holds; the
[Jitsi Meet step pack](https://github.com/webship/jitsi-meet-steps) wired into the workspace's testing setup (with
Chromium's fake camera and microphone); and its AI items (two agents, a skill, a command and two prompts), each listed
in the workspace folder of its kind.

The workspace is container-based (DDEV by default): a site is a row like any other, so the row menus the core draws
(start, stop, launch, clone, remove, tests) work on it unchanged. The plugin claims its sites with a file of its own
(`.ddev/config.jitsi-meet.yaml`). The Tests menu's test users are the hosts `host` and `cohost`.

It is made from the reference platform plugin, `@webship.co/workspace-wordpress`.

## Install

```bash
cd ~/workspace
bash core/scripts/plugins.sh --require @webship.co/workspace-jitsi-meet --with-needs   # npm install into the dashboard
bash core/scripts/plugins.sh --activate jitsi-meet --with-needs                        # plugins.jitsi-meet in settings.yml
bash core/scripts/plugins.sh --install jitsi-meet                                      # commands, functions, args, AI items
bash core/scripts/plugins.sh --configure jitsi-meet                                    # nothing to configure: it has no settings file
```

Or the same steps with the core's command line, from the workspace: `webship-workspace plugin require jitsi-meet --with-needs`, then `plugin activate`, `plugin install` (and `plugin configure`) with the same name.

The same four steps are buttons on the dashboard's **Settings → Plugins** page. `--install` is idempotent.
`--uninstall` removes what it placed; an AI item you edited stays. `--remove jitsi-meet` then takes the package out
of the dashboard.

Everything the plugin carries lands in the folder it belongs to, when that folder is an active workspace folder:

| What | Lands in |
| --- | --- |
| `cmd-jitsi-meet-project.sh`, `cmd-tools-jitsi-meet-cli.sh` | every active sites folder: `dev/`, `test/`, `sandboxes/`, `demos/` |
| The agents `jitsi-meet-site-builder`, `jitsi-meet-tester` | `ai-agents/` |
| The skill `jitsi-meet-scenarios` | `ai-skills/` |
| The command `/jitsi-meet-test` | `ai-commands/` |
| The prompts `jitsi-meet-build-and-test`, `jitsi-meet-scenarios-for-an-area` | `ai-prompts/` |

There they are listed like any other item of the folder, and installed into Claude Code from there.

## What it needs

A workspace starts empty, so the manifest says what else this plugin needs (`needs`):

- one sites folder, for the builder and the tool: `dev`, `test`, `sandboxes`, `demos` (`dev` is the one added when none is there). The folder also carries `cmd-tools-testing.sh`, which this plugin's testing hook answers to.
- `ai-agents`, `ai-skills`, `ai-commands` and `ai-prompts`: the AI folders its agents, its skill, its command and its prompts are placed in.

`--require` says so, `--activate` and `--install` stop until the workspace has them, and `--with-needs` adds what is missing first:

```bash
bash core/scripts/plugins.sh --activate jitsi-meet --with-needs   # dev and the four AI folders are required, activated and installed first
bash core/scripts/plugins.sh --install jitsi-meet
```

Everything the builder runs for a site runs in containers, through the container tool the workspace already needs: the
four services are services of the project, and every call to them runs in a container of the project. The plugin
asks for no command of its own on the machine. Its sites run on DDEV, the workspace's default runtime; the builder
does not offer the other runtimes of the workspace yet.

A site is five containers, each capped at 1 GB: the web container (nginx in front of the web app), `meetweb` (the web
app), `meetxmpp` (the XMPP server), `meetfocus` (the conference focus) and `meetbridge` (the video bridge); the two Java
services keep their heap at 512 MB. About 600 MB are in use while a meeting runs. Nothing is published on the machine:
the browser reaches the bridge's media port on the project's network address.

## A local server

- **Hosts sign in** with accounts of the XMPP server (`--add-users` makes `host` and `cohost`, with a test password;
  `JITSI_MEET_HOST_PASSWORD` sets another); guests join with a name; a guest who comes first waits for the host.
- **Nothing calls out:** no STUN server, no third-party request (gravatar and the like), no analytics, no peer-to-peer
  calls, no account of any vendor service.
- The two internal passwords (the focus's and the bridge's XMPP accounts) are made at a site's first build and kept in
  the project (`.ddev/meet-passwords`, and the services' file, both readable by the owner only): never copy them into a
  repository.

## What the package holds

| File | What it is |
| --- | --- |
| `commands/cmd-jitsi-meet-project.sh` | The builder, in the Build list as **Jitsi Meet (video meetings, hosts sign in)**, installed in every sites folder |
| `commands/cmd-tools-jitsi-meet-cli.sh` | The run of a site: what it is, the meetings it holds, its hosts, a restart, a service's log, what it holds |
| `scripts/functions/fun-jitsi-meet.sh` | The functions both call, and the hooks the core's tools look for (`set_jitsi_meet_users`, `add_jitsi_meet_users`, `cancel_jitsi_meet_users`, each also under its dashed name, and `testing_configure_jitsi_meet`) |
| `scripts/args/arg-jitsi-meet.sh`, `scripts/args/arg-jitsi-meet-cli.sh` | Their arguments |
| `testing/site.feature` | The first feature a site gets when testing is set up |
| `ai/agents/`, `ai/skills/`, `ai/commands/`, `ai/prompts/` | The AI items |
| `features/jitsi-meet.feature` | The plugin's own webship-js feature, run against a dashboard with the plugin installed |
| `src/index.ts` | What the dashboard's assistant is told about Jitsi Meet |
| `i18n/en.json`, `i18n/ar.json` | The strings the plugin draws, and their Arabic |

## What is different from a CMS

| | WordPress (the reference plugin) | Jitsi Meet |
| --- | --- | --- |
| Project | `--project-type=wordpress` | `--project-type=php --webserver-type=nginx-fpm`, no database container; nginx sends every request to the web app |
| Recognised by | The DDEV project type | The file `.ddev/config.jitsi-meet.yaml`, the plugin's claim on the project (it tells the web container where the web app answers) |
| Getting the code | `wp core download` | The official images `ghcr.io/jitsi/web`, `prosody`, `jicofo`, `jvb` at a pinned release (stable-11653) |
| Install | `wp core install` | None: the services start with their settings from the environment of the project |
| Database | MariaDB | None: the XMPP server keeps the hosts in a volume of the project |
| Accounts | WP-CLI | The XMPP server's own command line, in its container |
| Removing it | `ddev delete` | The same; the accounts volume goes with it |

No public domain and no account anywhere: the server answers at `https://<name>.ddev.site` through the container
tool's router.

## The commands

`bash <command> --help` is always safe.

### Build a site

```bash
cd ~/workspace/dev
bash cmd-jitsi-meet-project.sh meetsite --install --add-users   # the test settings and the hosts
bash cmd-jitsi-meet-project.sh meetbare                         # the server alone, no host yet
```

| Flag | What it does |
| --- | --- |
| `--install` | The test settings of the step pack: English |
| `--add-users` | The hosts `host` and `cohost` |
| `--launch` | Open the start page when it is ready |

The server answers at `https://meetsite.ddev.site`: the start page at `/`, a meeting at `/<room>`. A project of the
same name is deleted first. The first build pulls the four images (about 2.2 GB); a build after that takes about a
minute.

### Work on a site

```bash
bash cmd-tools-jitsi-meet-cli.sh meetsite                 # release, test settings, what it holds
bash cmd-tools-jitsi-meet-cli.sh meetsite --meetings      # the meetings it holds now, and how many people
bash cmd-tools-jitsi-meet-cli.sh meetsite --hosts         # the hosts who can sign in
bash cmd-tools-jitsi-meet-cli.sh meetsite --restart       # the project's containers restarted
bash cmd-tools-jitsi-meet-cli.sh meetsite --logs focus    # the end of a service's log: web, xmpp, focus or bridge
bash cmd-tools-jitsi-meet-cli.sh meetsite --counts        # the hosts, and the meetings once none is left
```

### Test a site

```bash
bash cmd-tools-testing.sh meetsite                  # webship-js, the step pack, the hosts, the fake devices, a first feature
bash cmd-tools-testing.sh meetsite --run            # run the suite in the container
bash cmd-tools-testing.sh meetsite --run --path tests/features/site.feature
```

`cmd-tools-testing.sh` is the workspace's own. For a Jitsi Meet site it also adds `@webship-js/jitsi-meet-steps` to
`package.json`, lists its step definitions in `cucumber.js` after webship-js's own, writes the hosts
(`worldParameters.users`), the pack's settings (how long joining may take), the console noise of the meeting app
(`javascript.ignore`), the tags that keep the pack's assertions that must fail out of a normal run, and the site's
address in place of the starter's `http://localhost:8080`; and gives `playwright.config.ts` Chromium's fake camera and
microphone, allowed for the site. It places `tests/features/site.feature` when the project has none. Run it again and
it adds what is missing and keeps what you changed.

A scenario of your own reads like this one, from the step pack's phrases (the skill `jitsi-meet-scenarios` lists them
by area); each person joins in a browser of their own:

```gherkin
Feature: The chat of a meeting
  Scenario: Two people write to each other
    Given I am the person "Hana"
    And I join the meeting "chat-check" as the host "host" named "Hana"
    When I send the chat message "Welcome, everyone"
    And I switch to the person "Sam"
    And I join the meeting "chat-check" as "Sam"
    And I open the chat
    Then the chat should show the message "Welcome, everyone" from "Hana"
```

`tests/features/site.feature` and the features of the step pack pass on a site built with `--install --add-users`.

## The AI items

`ai/` in the package holds one folder per kind, the manifest's `ai` block names each item, and `--install` places it
in the workspace folder of that kind.

| Kind | Item | Use it to |
| --- | --- | --- |
| Agent | `jitsi-meet-site-builder` | Build, maintain or remove a site with the commands above, in containers only |
| Agent | `jitsi-meet-tester` | Set the testing stack up, look at the app in the Playwright MCP browser first, write scenarios from the pack's steps and run them; a suite keeps nothing on the server and never writes a platform name into a step phrase |
| Skill | `jitsi-meet-scenarios` | Write a scenario from phrases that exist: the pack's steps by area, the hosts the builder makes, the traps found on a real site, and five features that pass on a site with the test settings |
| Command | `/jitsi-meet-test <site> [feature or @tag]` | Run the suite of a site from inside a session: set up when missing, match every step, run, report what failed and why |
| Prompt | `jitsi-meet-build-and-test` | Start a session that builds a site, says what it is, sets the testing stack up and runs the first feature |
| Prompt | `jitsi-meet-scenarios-for-an-area` | Start a session that writes and runs the scenarios of one area of the app |

After `--install` each is in its folder on the dashboard. **Install** there puts an agent, a skill or a command into
Claude Code (`~/.claude/agents`, `~/.claude/skills`, `~/.claude/commands`), or from the command line:

```bash
cd ~/workspace/ai-agents   && bash cmd-tools-ai-items.sh jitsi-meet-tester --install
cd ~/workspace/ai-skills   && bash cmd-tools-ai-items.sh jitsi-meet-scenarios --install
cd ~/workspace/ai-commands && bash cmd-tools-ai-items.sh jitsi-meet-test --install
```

A prompt is not installed: it is the whole `claude …` launch command of a new session, and the dashboard's
**New screen** form lists it as a template. By hand, fill the placeholders in and run the command of the file from the
folder it names.

The items are written for any AI CLI, with Claude Code as the default shape: the frontmatter and the file layout are
Claude Code's, the body of each item is plain Markdown that names no tool or feature of one CLI, a command says in
words what its arguments are, and the text between the triple quotes of a prompt can be given to another AI CLI as it
is.

Every step phrase the items show is checked against the definitions of the step pack and of webship-js
(`tests/fixtures/step-definitions.txt`), and every command and flag against the plugin's own.

## Develop it

```bash
npm install     # builds dist/ (TypeScript)
npm run lint
npm test        # the manifest, the commands, the AI items, the functions against a scaffolded project
```

CI runs the same on Node.js 24 and 26, parses every shell script, and runs the plugin's `features/jitsi-meet.feature`
against a dashboard with this plugin installed (`webship/workspace/.github/workflows/plugin-browser-suite.yml`).

## Languages

The strings this plugin draws are in `i18n/en.json`, written from the sources by the core's extractor, and translated in `i18n/ar.json`, which the manifest's `translations` ships. On a dashboard drawn in Arabic the plugin's menus, pages and settings labels are in Arabic; an older dashboard shows the English text.

After changing a text a person reads, run `WORKSPACE_APP=<core>/core/workspace-app npm run i18n` and add its translation to each catalog: `npm test` fails on a string that is not in the catalogs.

## Licence

The plugin is under the ISC licence. Jitsi Meet is under the Apache-2.0 licence; the plugin holds none of its code:
the builder runs its official images.

## Sponsor

Webship-js, its step packs, Webship Workspace and its plugins are free and open source. If they help your team, please [sponsor Webship](https://webship.co/sponsor). Sponsorship keeps them working with every new release of the platforms they test.

---

Logo: the Jitsi icon of [Simple Icons](https://simpleicons.org) (CC0-1.0), shown from the step pack's repository.
