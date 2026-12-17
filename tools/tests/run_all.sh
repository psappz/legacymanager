#!/bin/sh
# Runs every test; exit code 1 if any fails.
cd "$(dirname "$0")" || exit 1
fails=0
for f in t_*.lua; do
  out=$(python3 run.py "$f" 2>&1)
  if [ $? -ne 0 ]; then fails=$((fails + 1)); echo "FAIL $f: $(echo "$out" | tail -3 | cut -c1-400)"; else echo "ok   $f  $(echo "$out" | tail -1 | cut -c1-120)"; fi
done
echo "$fails failed"
[ "$fails" -eq 0 ]
