# Changelog

## 1.0.0 (2026-12-22)

- First release: the builder `cmd-jitsi-meet-project.sh` (the video meeting server stable-11653 from its official
  images in a DDEV project of its own: the web app, the XMPP server, the conference focus and the video bridge; hosts
  who sign in and guests who join with a name; no STUN server, third-party request or analytics; each container capped
  at 1 GB; `--install` gives it the test settings of `@webship-js/jitsi-meet-steps`, `--add-users` the hosts), the CLI
  tool `cmd-tools-jitsi-meet-cli.sh` (state, `--meetings`, `--hosts`, `--restart`, `--logs`, `--counts`), the testing
  hook that wires the step pack into the testing setup (Chromium's fake camera and microphone included), and the AI
  items: the agents `jitsi-meet-site-builder` and `jitsi-meet-tester`, the skill `jitsi-meet-scenarios`, the command
  `/jitsi-meet-test` and two prompts.
