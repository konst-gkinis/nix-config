# meeting-daemon: manage the meeting alarm daemon (launchd) and pass the rest
# through to meeting-daemond. DAEMON (the stable symlink launchd runs) and
# ALARM_SOUND are defined above this file by darwin/programs/meeting-daemon.nix.

LABEL=org.nix-config.meeting-daemon
DOMAIN="gui/$(id -u)"
SERVICE="$DOMAIN/$LABEL"
AGENT_PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
# `start` without `install` loads a plist from here: launchd doesn't read this
# directory at login, so the daemon runs until logout / `stop` only.
SESSION_PLIST="${XDG_STATE_HOME:-$HOME/.local/state}/meeting-daemon/$LABEL.plist"
# Written by `stop <duration>` (the end, in Unix seconds); read by the daemon.
PAUSE_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/meeting-daemon/paused-until"
LOG="$HOME/Library/Logs/meeting-daemon.log"
# Set in the shell to try a sound: MEETING_DAEMON_SOUND=… md test-alarm
export MEETING_DAEMON_SOUND="${MEETING_DAEMON_SOUND:-$ALARM_SOUND}"
BRAVE_DIR="$HOME/Library/Application Support/BraveSoftware/Brave-Browser"

usage() {
  cat <<EOF
usage: meeting-daemon <command>   (alias: md <command>)

  install     run at every login from now on, and start now   (md-install)
  uninstall   stop and no longer run at login                 (md-uninstall)
  start       start now (until logout if not installed)       (md start)
  stop        stop now; an installed daemon returns at login  (md-stop)
              stop <N>m / stop <N>h (e.g. 21m, 7h): keep running but do nothing that long
              (no alarms, Meet tabs, joining or invite popups; start resumes)
  restart     stop and start
  status      whether it is installed / running, and setup checks
  logs        follow the log ($LOG)
  silence     stop every ringing alarm

  upcoming [hours]          meetings the daemon would act on (default 12 h)
  skip                      pick some of today's meetings to leave alone (no alarms, tab or joining)
  unskip                    pick skipped meetings to act on again
  unanswered                invites not yet answered, next 14 days (popup every 5 min)
  mute <title>              stop the popups about that invite (whole series)
  unmute <title>            start them again
  test-alarm                ring a test alarm
  join <meet link>          join now with mic/camera off (if not already in)
  meet-status <meet link>   what the daemon sees in that Meet tab
EOF
}

is_loaded() { launchctl print "$SERVICE" >/dev/null 2>&1; }

write_plist() {
  mkdir -p "$(dirname "$1")" "$(dirname "$LOG")"
  cat >"$1" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array><string>$DAEMON</string><string>run</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ProcessType</key><string>Interactive</string>
  <key>EnvironmentVariables</key>
  <dict><key>MEETING_DAEMON_SOUND</key><string>$MEETING_DAEMON_SOUND</string></dict>
  <key>StandardOutPath</key><string>$LOG</string>
  <key>StandardErrorPath</key><string>$LOG</string>
</dict>
</plist>
EOF
}

unload() {
  is_loaded || return 0
  launchctl bootout "$SERVICE" 2>/dev/null || true
  # bootout returns before the job is gone; bootstrap would fail until it is.
  for _ in $(seq 50); do is_loaded || return 0; sleep 0.1; done
}

load() {
  unload
  launchctl bootstrap "$DOMAIN" "$1"
}

start() {
  if is_loaded; then
    launchctl kickstart "$SERVICE"
  elif [ -f "$AGENT_PLIST" ]; then
    write_plist "$AGENT_PLIST"
    load "$AGENT_PLIST"
  else
    write_plist "$SESSION_PLIST"
    load "$SESSION_PLIST"
  fi
  echo "meeting-daemon started (log: $LOG)"
}

brave_js_allowed() {
  local prefs found=1
  for prefs in "$BRAVE_DIR"/*/Preferences; do
    [ -f "$prefs" ] || continue
    case "$prefs" in */"System Profile"/* | */"Guest Profile"/*) continue ;; esac
    found=0
    [ "$(jq '.browser.allow_javascript_apple_events // false' "$prefs")" = true ] || return 1
  done
  return $found
}

# pick <list command> <header> <message when empty>: lets you pick rows that
# meeting-daemond prints as "<label>\t<value>"; prints the picked values.
pick() {
  local rows
  rows=$("$DAEMON" "$1")
  if [ -z "$rows" ]; then
    echo "$3" >&2
    return 0
  fi
  printf '%s\n' "$rows" | gum choose --no-limit --label-delimiter=$'\t' --header "$2"
}

skip_or_unskip() {
  local picked
  case "$1" in
    skip) picked=$(pick skip-candidates "Skip which meetings?" "No more meetings today.") ;;
    unskip) picked=$(pick skipped "Stop skipping which meetings?" "No skipped meetings.") ;;
  esac
  [ -n "$picked" ] || return 0
  printf '%s\n' "$picked" | "$DAEMON" "$1"
}

# upcoming [hours]: meeting-daemond prints a header and styled rows, tab-separated.
upcoming() {
  local rows
  rows=$("$DAEMON" upcoming-rows "$@")
  [ -n "$rows" ] || return 0
  printf '%s\n' "$rows" | gum table --print --separator=$'\t' --border=rounded \
    --border.foreground=240 --header.foreground=212
}

status() {
  if [ -f "$AGENT_PLIST" ]; then echo "installed:  yes (runs at login)"; else echo "installed:  no"; fi
  if is_loaded; then
    local pid
    pid=$(launchctl print "$SERVICE" | awk '/^\tpid =/ {print $3; exit}')
    if [ -n "$pid" ]; then echo "running:    yes, pid $pid"; else echo "running:    loaded but not running"; fi
  else
    echo "running:    no"
  fi
  local paused_until
  paused_until=$(cat "$PAUSE_FILE" 2>/dev/null || true)
  if [ -n "$paused_until" ] && [ "$paused_until" -gt "$(/bin/date +%s)" ] 2>/dev/null; then
    echo "paused:     until $(/bin/date -r "$paused_until" '+%a %H:%M') (md start resumes)"
  fi
  if brave_js_allowed; then
    echo "brave:      JavaScript from Apple Events allowed"
  else
    echo "brave:      JavaScript from Apple Events NOT allowed in every profile; auto-join won't work"
    echo "            (quit Brave and run build-switch, or View → Developer → Allow JavaScript from Apple Events)"
  fi
}

case "${1:-help}" in
  install)
    write_plist "$AGENT_PLIST"
    rm -f "$SESSION_PLIST"
    load "$AGENT_PLIST"
    echo "meeting-daemon installed: running now and at every login (log: $LOG)"
    ;;
  uninstall)
    unload
    rm -f "$AGENT_PLIST" "$SESSION_PLIST"
    echo "meeting-daemon uninstalled"
    ;;
  start)
    # restart (run by build-switch) goes straight to start(), keeping a pause.
    rm -f "$PAUSE_FILE"
    start
    ;;
  stop)
    if [ $# -gt 1 ]; then
      shift
      "$DAEMON" pause "$@"
      if is_loaded; then
        launchctl kill SIGUSR1 "$SERVICE" # silence whatever is ringing now
      else
        echo "(the daemon isn't running, so there is nothing to pause right now)"
      fi
    else
      unload
      echo "meeting-daemon stopped"
    fi
    ;;
  restart)
    unload
    start
    ;;
  status) status ;;
  logs) exec tail -n 50 -f "$LOG" ;;
  silence) launchctl kill SIGUSR1 "$SERVICE" ;;
  skip | unskip) skip_or_unskip "$1" ;;
  upcoming) shift && upcoming "$@" ;;
  test-alarm | join | meet-status | unanswered | mute | unmute) exec "$DAEMON" "$@" ;;
  help | -h | --help) usage ;;
  *)
    usage >&2
    exit 2
    ;;
esac
