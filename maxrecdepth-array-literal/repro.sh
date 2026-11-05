#!/usr/bin/env bash
# Large array literals hit "maximum recursion depth", and maxRecDepth 0 does not lift it.
# See README.md.
#
# Usage: ./repro.sh [TOOLCHAIN]   (default: the one in lean-toolchain)
set -euo pipefail
cd "$(dirname "$0")"
TC=${1:-}
LEAN=(lean)
[ -n "$TC" ] && LEAN=(lean "+$TC")
mkdir -p out

gen() { # N PREAMBLE
  python3 -c "
import sys
n = int(sys.argv[1])
print(sys.argv[2])
print('def m : Array Nat := #[' + ', '.join(map(str, range(n))) + ']')" "$1" "$2"
}
run() { # label N PREAMBLE
  gen "$2" "$3" > out/t.lean
  local r; r=$("${LEAN[@]}" out/t.lean 2>&1 || true)
  r=$(printf '%s\n' "$r" | head -1 | sed 's/^[^ ]* //')
  printf '%-28s N=%-6s %s\n' "$1" "$2" "${r:-ok}"
}

run "default"                 1000 ""
run "default"                 1944 ""
run "default"                 1945 ""
run "default"                 3000 ""
run "maxRecDepth 0"           3000 "set_option maxRecDepth 0"
run "maxRecDepth 8195"        3000 "set_option maxRecDepth 8195"
run "maxRecDepth 100000"      3000 "set_option maxRecDepth 100000"

echo "--- NodeMatrix.lean (Array (Array Node), 1322 elements)"
r=$("${LEAN[@]}" NodeMatrix.lean 2>&1 || true)
printf '%s\n' "$r" | head -1 | sed 's/^[^ ]* //'
