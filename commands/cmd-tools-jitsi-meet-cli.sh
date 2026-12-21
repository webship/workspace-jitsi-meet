#!/usr/bin/env bash

# Installed by the Jitsi Meet plugin (plugins.sh --install jitsi-meet); __WORKSPACE__ is the workspace it was
# installed into.
#
# The tools of a Jitsi Meet site of this workspace, in its containers: what the server is, the meetings it holds, its
# hosts, a restart, a service's log, and what it holds that a test run could change.

# Bootstrap.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

distribution_name="jitsi-meet";

ARGPARSE_DESCRIPTION="The tools of a Jitsi Meet site of __WORKSPACE__: status, the meetings, the hosts, a restart, a log, the counts"
source ${WORKSPACE_SCRIPTS}/plugins/jitsi-meet/args/arg-jitsi-meet-cli.sh || exit 1 ;

shift $#;

jitsi_meet_cli_tool ;
