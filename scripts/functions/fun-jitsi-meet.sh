#!/usr/bin/env bash

# Jitsi Meet for the Webship Workspace: make the video meeting server (from its official Docker images) in a project of
# its own, with its meetings at the project's address and hosts who sign in; read its state, the meetings it holds,
# its hosts and its log; and wire its step pack into the testing setup.
#
# Placed by `plugins.sh --install jitsi-meet` in core/scripts/plugins/jitsi-meet/functions/, where bootstrap sources
# it after the core's own functions. Everything runs in the project's containers (DDEV by default), never on the host:
#   web         nginx, sending the project's address to the web app (websockets included);
#   meetweb     the web app (official "web" image): the meeting page, the XMPP websocket;
#   meetxmpp    the XMPP server (official "prosody" image): the hosts' accounts, the rooms, the chat;
#   meetfocus   the conference focus (official "jicofo" image);
#   meetbridge  the video bridge (official "jvb" image): the media over UDP 10000 on the project's network address.
# A meeting starts once a host signs in; guests join with a name. No STUN server, no third-party request, no
# analytics, no peer-to-peer calls. Each container is capped at 1 GB; the two Java services keep their heap at 512 MB.
#
# DDEV has no project type for it, so a project is recognised by a file (.ddev/config.jitsi-meet.yaml, written by the
# builder), and four names are the ones the core's tools look for (the core asks for the user tools by the plugin's
# name, with its dash or with an underscore, so each has both; it runs every testing_configure_* function, so that one
# has one name only):
#   set_jitsi_meet_users          the default hosts: host and cohost
#   add_jitsi_meet_users          make them (accounts of the XMPP server)
#   cancel_jitsi_meet_users       remove them
#   testing_configure_jitsi_meet  the step pack in the testing stack (cmd-tools-testing.sh <project>)

# The step pack the server is tested with and the release line it is required at.
readonly JITSI_MEET_STEPS_PACKAGE='@webship-js/jitsi-meet-steps';
readonly JITSI_MEET_STEPS_VERSION='^2.0.0';

# The release of the official images.
readonly JITSI_MEET_VERSION="${JITSI_MEET_VERSION:-stable-11653}";

# The XMPP domain of the meetings (the images' default); the hosts' accounts live in it.
readonly JITSI_MEET_DOMAIN='meet.jitsi';

# The default hosts: an account of the XMPP server each, with the password of the step pack's test settings (a test
# site only; JITSI_MEET_HOST_PASSWORD sets another).
function set_jitsi_meet_users() {
  users=(host cohost);
}
function set_jitsi-meet_users() { set_jitsi_meet_users "$@" ; }

# The XMPP server's own command line in the project (its config is written at start, under /run).
function jitsi_meet_prosodyctl() {
  ddev exec -s meetxmpp "prosodyctl --config /run/prosody/config/prosody.cfg.lua $*" < /dev/null ;
}

# The hosts the XMPP server has, one per line (user@domain).
function jitsi_meet_accounts() {
  jitsi_meet_prosodyctl "shell user list ${JITSI_MEET_DOMAIN}" 2>/dev/null | grep '@' | sort ;
}

# The core's user tools call these from the sites folder or from the project: the work runs in the project's folder
# (a subshell, so the caller's folder stays).
function jitsi_meet_go_project() {
  [ -f .ddev/config.jitsi-meet.yaml ] && return 0 ;
  jitsi_meet_enter_project ;
}

function add_jitsi_meet_users() {
  (
    local user password="${JITSI_MEET_HOST_PASSWORD:-meeting-host-1234}" ;
    jitsi_meet_go_project || exit 1 ;
    set_jitsi_meet_users ;
    for user in "${users[@]}" ; do
      if jitsi_meet_accounts | grep -qx "${user}@${JITSI_MEET_DOMAIN}" ; then
        echo "  the host ${user} is there already" ;
      else
        # The password goes through a file of the project that the container reads: never on a command line.
        ( umask 077 ; printf '%s' "${password}" > .ddev/.host-password ) ;
        ddev exec -s meetxmpp "prosodyctl --config /run/prosody/config/prosody.cfg.lua shell user create ${user}@${JITSI_MEET_DOMAIN} \"\$(cat /mnt/ddev_config/.host-password)\"" < /dev/null > /dev/null 2>&1 ;
        rm -f .ddev/.host-password ;
        if jitsi_meet_accounts | grep -qx "${user}@${JITSI_MEET_DOMAIN}" ; then
          echo "  the host ${user} can sign in" ;
        else
          echo "  the host ${user} could not be made" ;
        fi
      fi
    done
  )
}
function add_jitsi-meet_users() { add_jitsi_meet_users "$@" ; }

function cancel_jitsi_meet_users() {
  (
    local user ;
    jitsi_meet_go_project || exit 1 ;
    set_jitsi_meet_users ;
    for user in "${users[@]}" ; do
      jitsi_meet_prosodyctl "shell user delete ${user}@${JITSI_MEET_DOMAIN}" > /dev/null 2>&1 \
        && echo "  the host ${user} is removed" ;
    done
  )
}
function cancel_jitsi-meet_users() { cancel_jitsi_meet_users "$@" ; }

# Is this folder a Jitsi Meet project? The builder leaves .ddev/config.jitsi-meet.yaml in it.
function jitsi_meet_is_project() {
  [ -f "${1}/.ddev/config.jitsi-meet.yaml" ] ;
}

# Go to the project a tool was asked about, or say why not.
function jitsi_meet_enter_project() {
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}";
  if [ ! -d "${project_path}" ] ; then
    echo "No project ${PROJECT_NAME} in ${WORKSPACE_ROOT}/${doc_name}." ;
    return 1 ;
  fi
  if ! jitsi_meet_is_project "${project_path}" ; then
    echo "${doc_name}/${PROJECT_NAME} is not a Jitsi Meet project (it has no .ddev/config.jitsi-meet.yaml)." ;
    return 1 ;
  fi
  cd "${project_path}" || return 1 ;
}

# The files the container tool is told about the project: the four services, nginx in front of the web app, the memory
# caps, and the plugin's claim on the project. $2 is "yes" for the step pack's test settings (English, the welcome
# page's recent meetings, no deep link to the mobile apps). The two internal passwords (the focus's and the bridge's
# XMPP accounts) are made once per project and kept in .ddev/meet-passwords.
function jitsi_meet_write_ddev_config() {
  local project_path="$1" install="$2" language focus bridge ;
  if [ "${install}" == 'yes' ] ; then language='en' ; else language='' ; fi
  mkdir -p "${project_path}/.ddev/nginx_full" "${project_path}/public" || return 1 ;
  if [ ! -f "${project_path}/.ddev/meet-passwords" ] ; then
    ( umask 077 ; printf 'FOCUS=%s\nBRIDGE=%s\n' "$(openssl rand -hex 16)" "$(openssl rand -hex 16)" > "${project_path}/.ddev/meet-passwords" ) || return 1 ;
  fi
  focus="$(sed -n 's/^FOCUS=//p' "${project_path}/.ddev/meet-passwords")" ;
  bridge="$(sed -n 's/^BRIDGE=//p' "${project_path}/.ddev/meet-passwords")" ;
  cat > "${project_path}/.ddev/config.jitsi-meet.yaml" <<YAMLEOF
# Jitsi Meet in this project. Written by the Jitsi Meet builder of the workspace; build again rather than editing by
# hand. The web container serves no files of its own: its nginx sends the project's address to the web app (the
# "meetweb" service, .ddev/docker-compose.jitsi-meet.yaml). JITSI_MEET_URL is where the web app answers inside the
# project.
web_environment:
  - JITSI_MEET_URL=http://meetweb:8000
YAMLEOF
  ( umask 077 ; cat > "${project_path}/.ddev/docker-compose.jitsi-meet.yaml" <<YAMLEOF
# Written by the Jitsi Meet builder of the workspace (it holds the two internal passwords of this project: not for a
# repository).
#   meetweb     the web app (official "web" image, nginx on port 8000): the meeting page and the XMPP websocket
#   meetxmpp    the XMPP server (official "prosody" image): the hosts' accounts (a volume of the project), the rooms
#   meetfocus   the conference focus (official "jicofo" image)
#   meetbridge  the video bridge (official "jvb" image): media over UDP 10000 on the project's network address
# A meeting starts once a host signs in; guests join with a name. No STUN server, no third-party request, no
# analytics, no peer-to-peer calls. Each container is capped at 1 GB; the Java services keep their heap at 512 MB.
x-meet-env: &meet-env
  TZ: UTC
  PUBLIC_URL: "https://${PROJECT_NAME}.ddev.site"
  XMPP_DOMAIN: ${JITSI_MEET_DOMAIN}
  XMPP_AUTH_DOMAIN: auth.${JITSI_MEET_DOMAIN}
  XMPP_GUEST_DOMAIN: guest.${JITSI_MEET_DOMAIN}
  XMPP_MUC_DOMAIN: muc.${JITSI_MEET_DOMAIN}
  XMPP_INTERNAL_MUC_DOMAIN: internal-muc.${JITSI_MEET_DOMAIN}
  XMPP_SERVER: meetxmpp
  XMPP_PORT: "5222"
  XMPP_BOSH_URL_BASE: http://meetxmpp:5280
  JVB_XMPP_SERVER: meetxmpp
  JICOFO_AUTH_PASSWORD: "${focus}"
  JVB_AUTH_PASSWORD: "${bridge}"
  ENABLE_AUTH: "1"
  ENABLE_GUESTS: "1"
  AUTH_TYPE: internal
  ENABLE_LOBBY: "1"
  ENABLE_PREJOIN_PAGE: "1"
  ENABLE_WELCOME_PAGE: "1"
  ENABLE_BREAKOUT_ROOMS: "1"
  ENABLE_P2P: "false"
  ENABLE_THIRD_PARTY_REQUESTS: "false"
  ENABLE_LETSENCRYPT: "0"
  ENABLE_HTTP_REDIRECT: "0"
  DISABLE_HTTPS: "1"
  DISABLE_DEEP_LINKING: "true"
  DEFAULT_LANGUAGE: "${language}"
  JVB_DISABLE_STUN: "1"
  JVB_ADVERTISE_PRIVATE_CANDIDATES: "true"
  COLIBRI_REST_ENABLED: "true"
  JICOFO_ENABLE_REST: "1"
  JICOFO_MAX_MEMORY: 512m
  VIDEOBRIDGE_MAX_MEMORY: 512m
  SENTRY_DSN: "0"
services:
  web:
    mem_limit: 1g
  meetweb:
    image: ghcr.io/jitsi/web:${JITSI_MEET_VERSION}
    container_name: ddev-\${DDEV_SITENAME}-meetweb
    restart: "no"
    environment: *meet-env
    expose:
      - "8000"
    mem_limit: 1g
    memswap_limit: 1g
    labels:
      com.ddev.site-name: \${DDEV_SITENAME}
      com.ddev.approot: \${DDEV_APPROOT}
  meetxmpp:
    image: ghcr.io/jitsi/prosody:${JITSI_MEET_VERSION}
    container_name: ddev-\${DDEV_SITENAME}-meetxmpp
    restart: "no"
    environment: *meet-env
    expose:
      - "5222"
      - "5280"
      - "5347"
    mem_limit: 1g
    memswap_limit: 1g
    labels:
      com.ddev.site-name: \${DDEV_SITENAME}
      com.ddev.approot: \${DDEV_APPROOT}
    volumes:
      - meet-accounts:/var/lib/prosody
      - .:/mnt/ddev_config:ro
  meetfocus:
    image: ghcr.io/jitsi/jicofo:${JITSI_MEET_VERSION}
    container_name: ddev-\${DDEV_SITENAME}-meetfocus
    restart: "no"
    environment: *meet-env
    expose:
      - "8888"
    mem_limit: 1g
    memswap_limit: 1g
    depends_on:
      - meetxmpp
    labels:
      com.ddev.site-name: \${DDEV_SITENAME}
      com.ddev.approot: \${DDEV_APPROOT}
  meetbridge:
    image: ghcr.io/jitsi/jvb:${JITSI_MEET_VERSION}
    container_name: ddev-\${DDEV_SITENAME}-meetbridge
    restart: "no"
    environment: *meet-env
    expose:
      - "8080"
      - "10000/udp"
    mem_limit: 1g
    memswap_limit: 1g
    depends_on:
      - meetxmpp
    labels:
      com.ddev.site-name: \${DDEV_SITENAME}
      com.ddev.approot: \${DDEV_APPROOT}
volumes:
  meet-accounts:
YAMLEOF
  ) || return 1 ;
  cat > "${project_path}/.ddev/nginx_full/nginx-site.conf" <<'NGINXEOF'
# Written by the Jitsi Meet builder of the workspace. Every request goes to the web app (the "meetweb" service, its
# plain HTTP port 8000): the meeting pages and the XMPP websocket. DDEV's router ends HTTPS and forwards plain HTTP
# here, so the app is told the scheme the router forwarded. A websocket stays open for an hour (a meeting holds its
# XMPP connection while it lasts).
map $http_x_forwarded_proto $forwarded_scheme {
    default $http_x_forwarded_proto;
    ''      $scheme;
}
map $http_upgrade $connection_upgrade {
    default upgrade;
    ''      close;
}
server {
    listen 80 default_server;
    listen 443 ssl default_server;
    ssl_certificate /etc/ssl/certs/master.crt;
    ssl_certificate_key /etc/ssl/certs/master.key;
    include /etc/nginx/monitoring.conf;
    error_log /dev/stdout info;
    access_log /var/log/nginx/access.log;
    location / {
        resolver 127.0.0.11 valid=10s ipv6=off;
        set $app http://meetweb:8000;
        proxy_pass $app;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-Proto $forwarded_scheme;
        proxy_set_header X-Forwarded-Host $host;
        proxy_set_header X-Forwarded-For $remote_addr;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection $connection_upgrade;
        proxy_http_version 1.1;
        proxy_buffering off;
        proxy_read_timeout 3600;
        proxy_send_timeout 3600;
    }
}
NGINXEOF
  printf '%s\n' '<!doctype html><title>Meetings</title><p>Every request of this project goes to the meeting server.</p>' > "${project_path}/public/index.html" ;
}

# A command in the web container, with stdin closed: an open stdin pipe keeps some tools waiting for input when a
# builder runs in the background.
function jitsi_meet_web() { ddev exec "$*" < /dev/null ; }

function jitsi_meet_json() { python3 -c "import json,sys; d=json.load(sys.stdin); $1" ; }

# The focus's and the bridge's statistics (their REST ports, on the project's network only).
function jitsi_meet_focus_stats() { jitsi_meet_web "curl -fsS --max-time 10 http://meetfocus:8888/stats" ; }
function jitsi_meet_bridge_stats() { jitsi_meet_web "curl -fsS --max-time 10 http://meetbridge:8080/colibri/stats" ; }

# Wait until the four services answer in the project.
function jitsi_meet_wait() {
  local i ;
  for i in $(seq 1 90) ; do
    if ddev exec -s meetxmpp 'curl -fsS --max-time 5 http://127.0.0.1:5280/health' < /dev/null > /dev/null 2>&1 \
      && jitsi_meet_focus_stats > /dev/null 2>&1 && jitsi_meet_bridge_stats > /dev/null 2>&1 \
      && jitsi_meet_web 'curl -fsS --max-time 5 http://meetweb:8000/config.js' > /dev/null 2>&1 ; then
      return 0 ;
    fi
    sleep 2 ;
  done
  echo "The meeting server did not come up; the last lines of the focus's log:" ;
  ddev logs -s meetfocus --tail 20 < /dev/null 2>&1 | tail -20 ;
  return 1 ;
}

# Were the step pack's test settings given (--install)? The web app then speaks English.
function jitsi_meet_is_installed() {
  grep -q 'DEFAULT_LANGUAGE: "en"' "${1:-.}/.ddev/docker-compose.jitsi-meet.yaml" 2>/dev/null ;
}

# Build a Jitsi Meet project from nothing: the containers, with --install the step pack's test settings, with
# --add-users the hosts.
function jitsi_meet_build() {
  trim_project_name ;
  if ! [[ "${PROJECT_NAME}" =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?$ ]] ; then
    echo "The project name \"${PROJECT_NAME}\" must be small letters, digits and dashes: it is the host name of the site." ;
    exit 1 ;
  fi
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;

  cd ${WORKSPACE_ROOT}/${doc_name} || exit 1 ;

  drop_database ;
  rm -rf "${PROJECT_NAME}" ;
  mkdir -p "${PROJECT_NAME}" ;
  cd "${project_path}" || exit 1 ;

  # nginx in the web container (in front of the web app), no database container.
  ddev config --project-type=php --docroot=public --webserver-type=nginx-fpm --project-name=${PROJECT_NAME} \
    --omit-containers=db --nodejs-version=$(ddev_nodejs_version) < /dev/null || exit 1 ;
  jitsi_meet_write_ddev_config "${project_path}" "${INSTALL}" || exit 1 ;
  ddev_up start -y || exit 1 ;
  jitsi_meet_wait || exit 1 ;

  if [ "${INSTALL}" == 'yes' ] ; then
    echo "  the test settings of ${JITSI_MEET_STEPS_PACKAGE}: English" ;
  fi
  if [ "${ADD_USERS}" == 'yes' ] ; then
    add_jitsi_meet_users ;
  fi
  echo "${doc_name} ${PROJECT_NAME} has been built: Jitsi Meet ${JITSI_MEET_VERSION} (hosts sign in, guests join with a name)." ;
  echo "Go to https://${PROJECT_NAME}.ddev.site" ;

  if [ "${LAUNCH}" == 'yes' ] ; then
    ddev launch ;
  fi

  cd ${WORKSPACE_ROOT}/${doc_name};
}

# What the server holds that a test run could change, one line each, to compare test runs. A meeting ends a moment
# after its last participant leaves, and the bridge lets it go once its media has timed out, so this waits (up to three
# minutes) until neither holds a meeting.
function jitsi_meet_counts() {
  local i conferences='' ;
  for i in $(seq 1 90) ; do
    conferences="$(jitsi_meet_focus_stats | jitsi_meet_json 'print(d.get("conferences", 0))'):$(jitsi_meet_bridge_stats | jitsi_meet_json 'print(d.get("conferences", 0))')" || return 1 ;
    [ "${conferences}" == '0:0' ] && break ;
    sleep 2 ;
  done
  echo "accounts: $(jitsi_meet_accounts | tr '\n' ' ' | sed 's/ $//')" ;
  echo "meetings (focus:bridge): ${conferences}" ;
  jitsi_meet_bridge_stats | jitsi_meet_json 'print("bridge endpoints: %s" % d.get("endpoints", d.get("participants", 0)))' ;
}

# The meetings the server holds now: the focus's and the bridge's numbers.
function jitsi_meet_meetings() {
  jitsi_meet_focus_stats | jitsi_meet_json 'print("meetings: %s, participants: %s (the focus)" % (d.get("conferences", 0), d.get("participants", 0)))' || return 1 ;
  jitsi_meet_bridge_stats | jitsi_meet_json 'print("meetings: %s, endpoints: %s (the bridge)" % (d.get("conferences", 0), d.get("endpoints", d.get("participants", 0))))' ;
}

# What cmd-tools-jitsi-meet-cli.sh does: the first of --meetings, --hosts, --restart, --logs, --counts that was asked
# for; with none of them, what the server is.
function jitsi_meet_cli_tool() {
  trim_project_name ;
  jitsi_meet_enter_project || exit 1 ;

  if ! ddev describe -j 2>/dev/null | grep -q '"status":"running"' ; then
    ddev start -y < /dev/null || exit 1 ;
  fi

  if [ "${MEETINGS}" == 'yes' ] ; then
    jitsi_meet_meetings || exit 1 ;
  elif [ "${HOSTS}" == 'yes' ] ; then
    jitsi_meet_accounts ;
  elif [ "${RESTART}" == 'yes' ] ; then
    ddev restart < /dev/null || exit 1 ;
    jitsi_meet_wait || exit 1 ;
    echo "Jitsi Meet ${JITSI_MEET_VERSION}: served again at https://${PROJECT_NAME}.ddev.site" ;
  elif [ ! "${LOGS}" == '_none_' ] ; then
    case "${LOGS}" in
      web|xmpp|focus|bridge) ddev logs -s "meet${LOGS}" --tail 100 < /dev/null ;;
      *) echo "--logs takes one of web, xmpp, focus, bridge." ; exit 1 ;;
    esac
  elif [ "${COUNTS}" == 'yes' ] ; then
    jitsi_meet_counts || exit 1 ;
  else
    echo "${doc_name}/${PROJECT_NAME}: Jitsi Meet ${JITSI_MEET_VERSION} at https://${PROJECT_NAME}.ddev.site" ;
    if jitsi_meet_is_installed . ; then echo "Test settings: ${JITSI_MEET_STEPS_PACKAGE}" ; else echo "Test settings: none (build again with --install)" ; fi
    echo "Holds:" ;
    jitsi_meet_counts ;
  fi
  cd ${WORKSPACE_ROOT}/${doc_name};
}

# The step pack in the testing stack of a Jitsi Meet project. The core's testing_configure calls this in the project
# folder once webship-js is scaffolded and before the dependencies are installed; for a project that is not Jitsi Meet
# it changes nothing.
#
# It adds the pack to package.json, lists its step definitions in cucumber.js after webship-js's own, gives
# cucumber.js the tags that keep the pack's assertions that must fail out of a normal run, the hosts, the pack's
# settings (how long joining may take), the console noise of the meeting app, and the address of the server; gives
# playwright.config.ts the fake camera and microphone a meeting asks for; and writes a first feature when the project
# has none of its own. Every part is skipped when it is already there, so a second run adds what the first missed and
# never resets a suite. The suite lives in tests/ of the project.
function testing_configure_jitsi_meet() {
  local project_path="$1";
  jitsi_meet_is_project "${project_path}" || return 0 ;
  if [ ! -f "${project_path}/cucumber.js" ] || [ ! -f "${project_path}/package.json" ] ; then
    echo "  Jitsi Meet: cucumber.js is not here yet — run the testing setup again once webship-js is scaffolded." ;
    return 1 ;
  fi

  echo "Adding the Jitsi Meet step pack (${JITSI_MEET_STEPS_PACKAGE} ${JITSI_MEET_STEPS_VERSION}).";
  local site_name ;
  site_name="$(sed -n 's/^name:[[:space:]]*"\{0,1\}\([A-Za-z0-9._-]*\)"\{0,1\}[[:space:]]*$/\1/p' "${project_path}/.ddev/config.yaml" | head -n 1)" ;

  python3 - "${project_path}" "${JITSI_MEET_STEPS_PACKAGE}" "${JITSI_MEET_STEPS_VERSION}" "https://${site_name:-${PROJECT_NAME}}.ddev.site" <<'PYEOF' || return 1
import json, os, re, sys

project, pack, version, address = sys.argv[1:5]

# package.json: the pack as a dev dependency, at the release line this plugin was proven on.
pkg_file = project + '/package.json'
pkg = json.load(open(pkg_file))
if pack not in pkg.get('dependencies', {}) and pack not in pkg.get('devDependencies', {}):
    pkg.setdefault('devDependencies', {})[pack] = version
    open(pkg_file, 'w').write(json.dumps(pkg, indent=2) + '\n')
    print('  package.json: %s %s' % (pack, version))

cucumber_file = project + '/cucumber.js'
src = open(cucumber_file).read()
before = src

if ('node_modules/%s/' % pack) not in src:
    line = "'node_modules/%s/tests/step-definitions/**/*.js'," % pack
    core = re.search(r"^([ \t]*)'node_modules/webship-js/tests/step-definitions/[^']*',.*$", src, re.M)
    opening = re.search(r"^([ \t]*)require:[ \t]*\[[ \t]*$", src, re.M)
    if core:
        src = src[:core.end()] + '\n' + core.group(1) + line + src[core.end():]
    elif opening:
        src = src[:opening.end()] + '\n' + opening.group(1) + '  ' + line + src[opening.end():]
    else:
        sys.exit("  cucumber.js has no require list this can add to. Add this line to it:\n    " + line)
    print('  cucumber.js: the step definitions of %s' % pack)

if not re.search(r"^[ \t]*tags:", src, re.M):
    default = re.search(r"^([ \t]*)default:[ \t]*\{[ \t]*$", src, re.M)
    if default:
        pad = default.group(1) + '  '
        block = [
            pad + "// The pack's assertions that must fail are no part of a normal run.",
            pad + "tags: process.env.CUCUMBER_TAGS || 'not @wip and not @must-fail',",
        ]
        src = src[:default.end()] + '\n' + '\n'.join(block) + src[default.end():]
        print('  cucumber.js: the tags that keep the assertions that must fail out of a normal run')

world = re.search(r"^([ \t]*)worldParameters:[ \t]*\{[ \t]*$", src, re.M)
if not world:
    sys.exit("  cucumber.js has no worldParameters block to add the pack's settings to.")
pad = world.group(1) + '  '
if not re.search(r"^[ \t]*meeting:[ \t]*\{", src, re.M):
    block = [
        pad + "// The settings of the meeting steps: how long a step waits for a meeting to let a person in (MEETING_JOIN_WAIT wins).",
        pad + "meeting: { joinWait: Number(process.env.MEETING_JOIN_WAIT) || 30000 },",
    ]
    src = src[:world.end()] + '\n' + '\n'.join(block) + src[world.end():]
    print('  cucumber.js: the settings of the meeting steps')
if not re.search(r"^[ \t]*users:[ \t]*\{", src, re.M):
    block = [
        pad + "// The hosts the builder made (--add-users), by handle; a test site only (WEBSHIP_USER_HOST_PASSWORD wins).",
        pad + "users: {",
        pad + "  host: { username: 'host', password: process.env.MEETING_HOST_PASSWORD || 'meeting-host-1234' },",
        pad + "  cohost: { username: 'cohost', password: process.env.MEETING_HOST_PASSWORD || 'meeting-host-1234' },",
        pad + "},",
    ]
    src = src[:world.end()] + '\n' + '\n'.join(block) + src[world.end():]
    print('  cucumber.js: the hosts')

# The console noise of the meeting app: it logs its own connection steps at the error level.
noise = 'Strophe|WebSocket connection|xmpp|authenticationRequired|WakeLock|BridgeChannel|Failed to load resource|status of 404'
if noise not in src:
    js = re.search(r"^([ \t]*)javascript:[ \t]*\{(.*)\},[ \t]*$", src, re.M)
    if js and 'ignore:' not in js.group(2):
        line = re.sub(r"\s*\},[ \t]*$", ", ignore: '%s' }," % noise, js.group(0))
        src = src[:js.start()] + line + src[js.end():]
        print('  cucumber.js: the console noise of the meeting app is ignored')
    elif not js:
        block = [
            pad + "// The meeting app logs its own connection steps at the error level.",
            pad + "javascript: { mode: process.env.WEBSHIP_JS_ERROR_MODE || 'warn', levels: ['error'], ignore: '%s' }," % noise,
        ]
        src = src[:world.end()] + '\n' + '\n'.join(block) + src[world.end():]
        print('  cucumber.js: the console noise of the meeting app is ignored')

# The address the suite opens when LAUNCH_URL is not set: the placeholder of the scaffold becomes the site's.
placeholder = "process.env.LAUNCH_URL || 'http://localhost:8080'"
if placeholder in src:
    src = src.replace(placeholder, "process.env.LAUNCH_URL || '%s'" % address)
    print('  cucumber.js: the address of the server (%s)' % address)

if src != before:
    open(cucumber_file, 'w').write(src)

# playwright.config.ts: a meeting asks for a camera and a microphone, so Chromium starts with its fake devices and
# the site may use them; the window has a size the toolbar and a side pane fit in.
config_file = project + '/playwright.config.ts'
if os.path.exists(config_file):
    cfg = open(config_file).read()
    was = cfg
    if '--use-fake-device-for-media-stream' not in cfg:
        args = re.search(r"^([ \t]*)'--disable-infobars',[ \t]*$", cfg, re.M)
        if args:
            cfg = cfg[:args.end()] + '\n' + args.group(1) + "'--use-fake-device-for-media-stream',\n" + args.group(1) + "'--use-fake-ui-for-media-stream'," + cfg[args.end():]
    if 'permissions:' not in cfg:
        ctx = re.search(r"^([ \t]*)ignoreHTTPSErrors:[ \t]*true,[ \t]*$", cfg, re.M)
        if ctx:
            cfg = cfg[:ctx.end()] + '\n' + ctx.group(1) + "permissions: browser === 'chromium' ? ['camera', 'microphone'] : []," + cfg[ctx.end():]
    cfg = re.sub(r"^([ \t]*)viewport:[ \t]*null,[ \t]*$", r"\1viewport: { width: 1600, height: 1000 },", cfg, flags=re.M)
    if cfg != was:
        open(config_file, 'w').write(cfg)
        print('  playwright.config.ts: the fake camera and microphone, allowed for the site')
PYEOF

  # A first feature, when the project has none for the app yet.
  local feature="${WORKSPACE_SCRIPTS}/plugins/jitsi-meet/site.feature" ;
  if [ -f "${feature}" ] && [ ! -f "${project_path}/tests/features/site.feature" ] ; then
    mkdir -p "${project_path}/tests/features" && cp "${feature}" "${project_path}/tests/features/site.feature" \
      && echo "  tests/features/site.feature: a first feature for the host, a guest, the chat and the lobby" ;
  fi
}
