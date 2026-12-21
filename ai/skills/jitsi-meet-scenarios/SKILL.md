---
name: jitsi-meet-scenarios
description: Write webship-js scenarios for a Jitsi Meet site (the video meeting server) in the Webship Workspace from phrases that exist — the step pack's steps by area (several people in one scenario, each in a browser of their own; joining, the host who signs in and the guest who waits for the host; the toolbar; the participants pane and what a moderator does there; the chat and its polls; the lobby and the password; the settings), the hosts the builder makes, the traps found on a real site, and five features that pass on a site built with the test settings. Use when writing or fixing a scenario for the meetings, choosing a step for the lobby, the chat or a poll, or turning a manual check of a meeting into a feature.
---

# jitsi-meet-scenarios

Scenarios for a site built with the Jitsi Meet plugin (`bash cmd-jitsi-meet-project.sh <site> --install --add-users`:
the video meeting server from its official images in containers of its own, hosts who sign in, guests who join with a
name) in a container-based workspace (DDEV by default), tested with webship-js and `@webship-js/jitsi-meet-steps` once
`bash cmd-tools-testing.sh <site>` set the project up (with Chromium's fake camera and microphone). Every phrase below
exists in the pack or in webship-js; a scenario names no platform.

## What the build gives the site

With `--add-users`: the hosts `host` and `cohost`, by handle in `worldParameters.users`. With `--install`:
English. A meeting starts once a host signs in; a guest who comes first waits for the host. Every person leaves the
meeting at the end of a scenario (the pack does it), so a suite keeps nothing on the server.

## People and joining

```gherkin
Given I am the person "Hana"
Given I join the meeting "weekly-sync" as the host "host" named "Hana"
When I switch to the person "Sam"
When I join the meeting "weekly-sync" as "Sam"
Then I should be waiting for the host
When I log in as the host "host"
Then I should be in the meeting
Given I am on the meeting start page
When I start the meeting "weekly-sync" from the start page
Then the meeting should be named "Weekly Sync"
When I join the meeting as "Hana"
Then the recent meetings should list "weekly-sync"
```

## The toolbar

```gherkin
When I turn off my microphone
Then my microphone should be off
When I turn on my camera
Then my camera should be on
When I enter the tile view
Then the meeting should be in the tile view
When I raise my hand
Then "Hana" should have a raised hand
When I choose "Security options" from the more actions menu
Then the meeting should tell me "Sam joined the meeting"
When I leave the meeting
Then I should be on the meeting start page
When I end the meeting for everyone
```

## The people

```gherkin
When I open the participants pane
Then the meeting should have 2 participants
Then the participants pane should list "Hana" as a moderator
Then the participants pane should not list "Lea"
Then "Sam" should be waiting in the lobby
When I admit "Sam" from the lobby
When I reject "Lea" from the lobby
When I mute "Sam"
When I make "Sam" a moderator
When I kick "Sam" out of the meeting
```

## The chat and its polls

```gherkin
When I send the chat message "Welcome, everyone"
When I open the chat
Then the chat should show the message "Welcome, everyone" from "Hana"
When I create the poll "Lunch?" with the answers "Pizza, Salad, Soup"
When I vote "Pizza" in the poll "Lunch?"
Then the poll "Lunch?" should show 1 vote for "Pizza"
```

## Security and settings

```gherkin
When I turn on the lobby
Then the lobby should be on
When I close the "Security Options" dialog
When I set the meeting password "room-secret"
Then the meeting should have a password
Then I should be asked for the meeting password
When I enter the meeting password "room-secret"
When I remove the meeting password
When I open the "General" tab of my settings
When I change my name to "Hana K."
Then my name in the meeting should be "Hana K."
```

## Traps found on a real site

- The toolbar slides away a few seconds after the mouse last moved; the pack's steps move the mouse over the meeting
  and press a toolbar control by keyboard, wherever the toolbar is. webship-js's own `I press "…"` does neither: use
  the pack's steps for the toolbar.
- A participant's row shows its buttons only while the mouse is over it; the pack's steps hover the row first.
- A host becomes the moderator a moment after joining; the pack's host steps wait for it.
- A participant's "Mute" shows once the person's microphone has reached the meeting.
- After every scenario the pack closes an open dialog and leaves each meeting, so the next scenario finds the room
  empty: two scenarios in one room one after the other are fine.
- A guest who joins a meeting whose lobby is on asks to join; one whose meeting has a password is asked for it.
- The name of a meeting shows on the screen before it, and in the meeting while others are in it.
- The meeting app logs its own connection steps at the error level: the pack's `javascript.ignore` names them.

## The book

For any automated functional testing in this work (a Gherkin feature, a step definition, choosing a
step, a test run and its failures), read the book *Automated Functional Testing Recipes* first.

- **Where.** Use the first that exists: `.claude/automated-functional-testing-recipes/` in the project,
  `~/.claude/automated-functional-testing-recipes/` (installed by webship/webship-js-ai-agent,
  webship/webship-js-skills or webship/ai-agents), or
  https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes
- **How.** Its `README.md` first, then the chapter that matches the task (one file per chapter,
  named by its subject), not the single complete file.
- **Which wins.** The installed webship-js package and the step pack are the source of truth for
  step phrasing. When they differ from the book, follow them and say so.
- **For Jitsi Meet.** Start with `ch07-waiting-dynamic-content.md` (waiting on the app's own signals, never on the clock)
  and `ch10-authentication-authorization.md` (the host who signs in, the guests who do not).

## Examples

Five features that pass on a site built with `--install --add-users`, in `examples/`: `examples/host.feature`,
`examples/chat.feature`, `examples/lobby.feature`, `examples/polls.feature`, `examples/moderation.feature`.
