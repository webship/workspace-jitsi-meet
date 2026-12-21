#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The Jitsi Meet project in this workspace.')
parser.add_argument('--meetings',
                    action='store_true',
                    default=False,
                    help='Say how many meetings the server holds now, and how many people are in them (the focus and the bridge).')
parser.add_argument('--hosts',
                    action='store_true',
                    default=False,
                    help='List the hosts who can sign in (the accounts of the XMPP server).')
parser.add_argument('-r', '--restart',
                    action='store_true',
                    default=False,
                    help='Restart the project\'s containers (nginx, the web app, the XMPP server, the focus and the bridge).')
parser.add_argument('--logs',
                    default="_none_",
                    help='Show the end of a service\'s log: web, xmpp, focus or bridge. Example: --logs focus')
parser.add_argument('--counts',
                    action='store_true',
                    default=False,
                    help='Say what the server holds that a test run could change (its hosts, the meetings of the focus and the bridge), once no meeting is left, to compare test runs.')
ARGEOF
