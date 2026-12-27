#!/bin/bash
# Run the actual packaged executable against two temporary log roots.
set -euo pipefail
cd "$(dirname "$0")/.."
sandbox=$(mktemp -d)
export CODEX_HOME="$sandbox/codex"
export CLAUDE_CONFIG_DIR="$sandbox/claude"
mkdir -p "$CODEX_HOME/sessions" "$CLAUDE_CONFIG_DIR/projects/demo"
c="$CODEX_HOME/sessions/alpha.jsonl"
a="$CLAUDE_CONFIG_DIR/projects/demo/beta.jsonl"
printf '%s\n' '{"type":"event_msg","payload":{"type":"task_started"}}' > "$c"
printf '%s\n' '{"type":"user","message":{"content":"Sample prompt"}}' > "$a"
dist/GlintIsland.app/Contents/MacOS/GlintIsland --diagnostics >"$sandbox/log" 2>&1 &
pid=$!
cleanup() {
  kill "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
  rm -rf "$sandbox"
}
trap cleanup EXIT
observe() {
  for _ in {1..80}; do
    if grep -E "$1" "$sandbox/log"; then return 0; fi
    kill -0 "$pid" || break
    sleep 0.125
  done
  cat "$sandbox/log"
  exit 1
}
observe '进行中=2 等你回答=0 已完成=0 .*codex=1 claude=1'
# Codex can keep the rollout open across turns. Check before closing the writer.
exec 3>>"$c"
printf '%s\n' '{"type":"event_msg","payload":{"type":"task_complete","turn_id":"one","last_agent_message":"Done"}}' >&3
observe 'alert Codex 已完成'
printf '%s\n' '{"type":"event_msg","payload":{"type":"task_started"}}' '{"type":"event_msg","payload":{"type":"task_complete","turn_id":"two"}}' >&3
for _ in {1..80}; do
  if [ "$(grep -c 'alert Codex 已完成' "$sandbox/log")" -ge 2 ]; then break; fi
  sleep 0.125
done
test "$(grep -c 'alert Codex 已完成' "$sandbox/log")" = 2
exec 3>&-
echo 'PASS two Codex alerts while writer stays open, including rapid turn'
printf '%s\n' '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"AskUserQuestion"}]}}' >> "$a"
observe '进行中=0 等你回答=1 已完成=1 .*codex=1 claude=1'
printf '%s\n' '{"type":"assistant","message":{"stop_reason":"end_turn","content":[{"type":"text","text":"Done"}]}}' >> "$a"
observe '进行中=0 等你回答=0 已完成=2 .*codex=1 claude=1'
test "$(grep -c 'alert Codex 已完成' "$sandbox/log")" = 2
if grep -q 'Sample prompt' "$sandbox/log"; then exit 1; fi
cleanup
trap - EXIT
if kill -0 "$pid" 2>/dev/null; then exit 1; fi
echo "PASS live updates, no prompt in diagnostics, process stopped and temporary logs removed"
