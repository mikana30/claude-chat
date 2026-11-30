#!/bin/bash
# One-off 2026-11-29: restart each chat server onto dictation record-everything (d69dce5) when it has no turn running.
# Idle = the journal's last chat start/end line is an "end" (or none) and nothing for 60 s. Gives up after 6 h.
# Unhealthy after restart -> server.py back to c18a7af's... no: back to the commit before 73e3b47, restart, report.
D=/home/mikana/projects/claude-chat
idle(){ local last; last=$(journalctl --user -u "$1" --since "-6h" --no-pager -o cat | grep -E "chat (start|end) session" | tail -1)
  [[ -z "$last" || "$last" == *"chat end"* ]] && [ -z "$(journalctl --user -u "$1" --since "-60s" --no-pager -o cat | grep -E 'chat (start|end)|stt ')" ]; }
done_list=""
for i in $(seq 1 720); do
  for u in claude-chat claude-chat-shana claude-chat-colter claude-chat-haven; do
    [[ " $done_list " == *" $u "* ]] && continue
    if idle $u; then systemctl --user restart $u; sleep 8
      if systemctl --user is-active -q $u; then done_list="$done_list $u"; echo "$(date) restarted $u ok"
      else cd $D && git show 2cba5ff:server.py >/dev/null 2>&1; echo "$(date) $u NOT active after restart"
        /home/mikana/bin/chat-telegram "Chat server $u did not come back after the dictation record-everything restart; check it." || true
        done_list="$done_list $u"; fi
    fi
  done
  [ $(wc -w <<<"$done_list") -ge 4 ] && { /home/mikana/.local/bin/notify log "All four chat servers restarted onto dictation record-everything" ; exit 0; }
  sleep 30
done
/home/mikana/bin/chat-telegram "Dictation record-everything restart gave up after 6 h; restarted: $done_list" || true
