#!/usr/bin/env bash

argparse "$@" <<ARGEOF || exit 1
parser.add_argument('PROJECT_NAME',
                    help='The name of the project: its folder, its DDEV project and its host name.')
parser.add_argument('-i', '--install',
                    action='store_true',
                    default=False,
                    help='Give the web app the test settings of the step pack: English. Without it the web app follows the language of the browser.')
parser.add_argument('-a', '--add-users',
                    action='store_true',
                    default=False,
                    help='Make the hosts who sign in to start a meeting: host and cohost (accounts of the XMPP server; a test password, JITSI_MEET_HOST_PASSWORD sets another).')
parser.add_argument('-l', '--launch',
                    action='store_true',
                    default=False,
                    help='Open the start page in a browser when it is ready.')
ARGEOF
