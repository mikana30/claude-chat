#!/bin/bash
# One-off 2026-12-04 (job dict-tail-20261204): restart Mike's chat server (claude-chat) onto the dictation-ending fix
# when no chat turn or dictation is running, then replay the 4.44 s clip whose ending Whisper invented through the live
# /transcribe. Pass = the invented "All right, thank you all. All right." is gone and his words are all there.
# Fail (not active, or wrong words) = git revert the fix commit, restart, report FAIL. Gives up after 6 h.
# Usage: restart-when-idle-dicttail-20261204.sh <fix-commit>
set -u
D=/home/mikana/projects/claude-chat
FIX=$1
U=claude-chat
CLIP=/home/mikana/chat-dict-clips/mike/20261204-092030-106.wav
WANT="Sorry, let's try again. I had it on bedtime mode which blocks the calls"
idle(){ local last; last=$(journalctl --user -u $U --since "-6h" --no-pager -o cat | grep -E "chat (start|end) session" | tail -1)
  [[ -z "$last" || "$last" == *"chat end"* ]] && [ -z "$(journalctl --user -u $U --since "-90s" --no-pager -o cat | grep -E 'chat (start|end)|stt ')" ]; }
rollback(){ echo "$(date) FAIL: $1 -> rolling back"; cd $D && git revert --no-edit "$FIX" && systemctl --user restart $U; sleep 8
  systemctl --user is-active -q $U && echo "$(date) ROLLED BACK, $U active" || echo "$(date) ROLLED BACK, $U NOT active"; exit 1; }
for i in $(seq 1 720); do
  if idle; then
    echo "$(date) idle; restarting $U"; systemctl --user restart $U; sleep 8
    systemctl --user is-active -q $U || rollback "$U not active after restart"
    t0=$(date +%s)
    got=$(python3 - "$CLIP" <<'EOF'
import json, sys, urllib.request, wave
w = wave.open(sys.argv[1]); pcm = w.readframes(w.getnframes())
r = urllib.request.Request("http://100.116.82.95:8090/transcribe", data=pcm, method="POST",
                           headers={"Content-Type": "application/octet-stream", "X-Mode": "dict", "X-Seg": "verify dict-tail job"})
print(json.loads(urllib.request.urlopen(r, timeout=120).read())["text"])
EOF
)
    echo "$(date) live /transcribe -> $got"
    # the replay is saved as a new dictation clip; remove that copy so the library holds only Mike's own clips
    for j in $(grep -l '"seg": "verify dict-tail job"' /home/mikana/chat-dict-clips/mike/*.json 2>/dev/null); do
      rm -f "$j" "${j%.json}.wav"; echo "$(date) removed replay copy $(basename "${j%.json}")"; done
    journalctl --user -u $U --since "@$t0" --no-pager -o cat | grep -E "stt dict" | tail -3
    [ "$got" == "$WANT" ] || rollback "live text was '$got'"
    echo "$(date) PASS"; exit 0
  fi
  sleep 30
done
echo "$(date) GAVE UP: $U never idle in 6 h; fix committed but not live"; exit 2
