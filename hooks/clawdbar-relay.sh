#!/bin/bash
# Clawdbar hook relay — Claude Code runs this for each hook event and pipes
# the event JSON on stdin. We keep only the handful of fields the bar shows
# and forward them to Clawdbar's private socket.
#
#   • minimised: prompt text, file contents, full paths, full commands and
#     URLs never leave this script (file names, project folder name, first
#     command word, web host, and the bundle id of the app Claude runs in)
#   • fails closed: if jq can't filter the event, nothing is sent
#   • exit status is always 0, so Clawdbar can never block or fail a session
#   • at most ~1s spent (nc -w 1), and only when Clawdbar is running
#   • nothing is written to disk unless "diagnostics": true — and then only
#     the event name and a timestamp
umask 077   # anything this script writes is readable by you only
home="$HOME/.clawdbar"
sock="$home/clawdbar.sock"
jq=""
for c in /usr/bin/jq /opt/homebrew/bin/jq /usr/local/bin/jq; do [ -x "$c" ] && { jq="$c"; break; }; done
[ -n "$jq" ] || exit 0

# macOS tells every process which app launched it; Claude's host app (Cursor,
# Terminal, …) lets a tap on the bar bring the right window forward.
event=$("$jq" -c --arg host "${__CFBundleIdentifier:-}" '
  def str(f): if type == "string" then f else null end;
  {
    hook_event_name, session_id, tool_name, message, action,
    notification_type: (.notification_type | str(.)),
    project: (.cwd | str(split("/") | last)),
    host: (if $host == "" then null else $host end),
    mode: (.permission_mode | str(.)),
    effort: (.effort.level? | str(.)),
    tool_input: ((.tool_input // {}) | {
      file_path: (.file_path | str(split("/") | last)),
      notebook_path: (.notebook_path | str(split("/") | last)),
      description: (.description | str(.[0:80])),
      pattern: (.pattern | str(.[0:40])),
      command: (.command | str(split(" ")[0])),
      skill: (.skill | str(.)),
      url: (.url | str((capture("^(?<u>[A-Za-z]+://[^/?#]+)") | .u) // null))
    } | with_entries(select(.value != null)))
  } | with_entries(select(.value != null))' 2>/dev/null) || exit 0

result="not-running"
if [ -S "$sock" ]; then
  printf '%s' "$event" | /usr/bin/nc -U -w 1 "$sock" 2>/dev/null && result="sent" || result="error"
fi

if "$jq" -e '.diagnostics == true' "$home/config.json" >/dev/null 2>&1; then
  log="$home/events.log"
  printf '%s %s %s\n' "$(date '+%F %T')" "$(printf '%s' "$event" | "$jq" -r '.hook_event_name // "?"')" "$result" >> "$log"
  tail -n 200 "$log" > "$log.tmp" 2>/dev/null && mv "$log.tmp" "$log"
fi
exit 0
