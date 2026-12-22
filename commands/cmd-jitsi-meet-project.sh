#!/usr/bin/env bash

# workspace-name: Jitsi Meet (video meetings, hosts sign in)

# Installed by the Jitsi Meet plugin (plugins.sh --install jitsi-meet); __WORKSPACE__ is the workspace it was
# installed into.
#
# Build the video meeting server in containers: Jitsi Meet from its official images (web app, XMPP server, focus,
# video bridge) at https://<name>.ddev.site. A meeting starts once a host signs in; guests join with a name. No STUN
# server, no third-party request, no analytics; each container capped at 1 GB. With --install the test settings of the
# step pack (English); with --add-users the hosts host and cohost.

# Bootstrap.
# Find the workspace tooling from this script, so a fresh clone needs no setup.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

# Distribution.
distribution_name="jitsi-meet";
distribution_title="Jitsi Meet";
distribution_webroot="public";

ARGPARSE_DESCRIPTION="Build a ${distribution_title} meeting server in __WORKSPACE__"
# The args file comes with the plugin: core/scripts/plugins/jitsi-meet/ is where plugins.sh --install puts it.
source ${WORKSPACE_SCRIPTS}/plugins/jitsi-meet/args/arg-jitsi-meet.sh || exit 1 ;

shift $#;

jitsi_meet_build ;
