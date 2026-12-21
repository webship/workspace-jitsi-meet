Write and run the webship-js scenarios of one area of a Jitsi Meet site (joining and the host, the toolbar, the people, the chat and its polls, the lobby and the password), from the step pack's own phrases.

The launch command below is for Claude Code, the default; the text between the triple quotes can be given to another AI CLI as it is.

```
claude --permission-mode bypassPermissions """
Write and run the scenarios of <area> for the Jitsi Meet site <site> of this sites folder
# ~/workspace/<dev|test|sandboxes|demos> · https://<site>.ddev.site · container-based (DDEV by default)
# the area: <joining and the host|the toolbar|the people|the chat and its polls|the lobby and the password>
# every phrase from the step pack or webship-js (the jitsi-meet-scenarios skill lists them by area): never invent a step, never name the platform in a step phrase
# a meeting starts once a host signs in (the hosts host and cohost, by handle); each person joins in a browser of their own (I switch to the person "…"); a suite keeps nothing on the server and never creates a host
# a feature to write or a run to read: the book Automated Functional Testing Recipes first (its README.md, then the matching chapter), from .claude/automated-functional-testing-recipes/ in the project, ~/.claude/automated-functional-testing-recipes/ or https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes

1. bash cmd-tools-testing.sh <site>
   (once: webship-js, the step pack, its settings)
2. Open the pages of the area in the Playwright MCP browser, in a tab of your own; note what a person reads (the toolbar's buttons, the participants pane, the names of the dialogs) and what comes late.
3. Write tests/features/<area>.feature from those notes: one scenario per behaviour.
4. bash cmd-tools-jitsi-meet-cli.sh <site> --counts
5. bash cmd-tools-testing.sh <site> --dry-run --path tests/features/<area>.feature
6. bash cmd-tools-testing.sh <site> --run --path tests/features/<area>.feature
7. Run it a second time, then bash cmd-tools-jitsi-meet-cli.sh <site> --counts again: it must pass again, and the counts must match step 4.

If a scenario fails, read its message and its screenshot, look at the page again in the browser, then fix the scenario, not the step pack.
When the feature is green twice: the scenarios, the steps, and anything the pages did that surprised you.
"""
```
