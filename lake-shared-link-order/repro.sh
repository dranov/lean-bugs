#!/usr/bin/env bash
# Usage: ./repro.sh [TOOLCHAIN]
set -euo pipefail
cd "$(dirname "$0")"
toolchain=${1:-$(cat lean-toolchain)}
work=$(mktemp -d)
work=$(cd "$work" && pwd -P)
trap 'rm -rf "$work"' EXIT

lean "+$toolchain" --version
prefix=$(lean "+$toolchain" --print-prefix)
cc -O2 -Wall -Wextra -Werror -shared -fPIC -I"$prefix/include" \
  readdir-order.c -o "$work/readdir-order.so" -ldl

export LAKE_CACHE_DIR="$work/cache" LAKE_ARTIFACT_CACHE=1 LAKE_RESTORE_ARTIFACTS=1
export LEAN_NUM_THREADS=${LEAN_NUM_THREADS:-2}

build() {
  local copy=$1 first=$2
  mkdir "$work/$copy"
  cp -R lakefile.toml lake-manifest.json lean-toolchain Downstream.lean Upstream "$work/$copy/"
  if ! (cd "$work/$copy" &&
    LD_PRELOAD="$work/readdir-order.so" REPRO_MODULE_DIR="$PWD/Upstream" \
      REPRO_FIRST_ENTRY="$first" lake "+$toolchain" -v build Downstream) >"$work/$copy.log" 2>&1; then
    cat "$work/$copy.log" >&2
    exit 1
  fi
  printf '\n%s\n' "$copy"
  grep -E ' (Built|Reused) (Upstream:shared|Downstream)( |$)' "$work/$copy.log"
}

build seed A.lean
build same-order A.lean
build reversed B.lean

check_log() {
  if ! grep -Eq "$2" "$work/$1.log"; then
    cat "$work/$1.log" >&2
    printf '%s did not report %s\n' "$1" "$2" >&2
    exit 1
  fi
}

check_log seed ' Built Downstream( |$)'
check_log same-order ' Reused Upstream:shared( |$)'
check_log same-order ' Reused Downstream( |$)'
check_log reversed ' Built Upstream:shared( |$)'
check_log reversed ' Built Downstream( |$)'
for module in A B; do
  check_log reversed " Reused Upstream\.$module:c\.o \(with exports\)"
  object=.lake/build/ir/Upstream/$module.c.o.export
  cmp "$work/seed/$object" "$work/reversed/$object"
done
printf '\nBoth upstream object files were reused and are byte-identical.\n'

shared=.lake/build/lib/liblinkOrder_Upstream.so
object_order() {
  sed -n 's|.*/Upstream/\([AB]\)\.c\.o\.export"$|\1|p' "$work/$1/$shared.rsp" | paste -sd ' ' -
}
seed_order=$(object_order seed)
reversed_order=$(object_order reversed)
printf 'Linker object order: seed = %s, reversed = %s\n' "$seed_order" "$reversed_order"
if [[ $seed_order != 'A B' || $reversed_order != 'B A' ]]; then
  printf 'Expected opposite object orders in the linker response files.\n' >&2
  exit 1
fi

cmp "$work/seed/$shared" "$work/same-order/$shared"
if cmp -s "$work/seed/$shared" "$work/reversed/$shared"; then
  printf 'Expected the reversed build to produce different shared library bytes.\n' >&2
  exit 1
fi
printf '\nSHA-256 of liblinkOrder_Upstream.so\n'
(cd "$work" && sha256sum {seed,same-order,reversed}/"$shared")

cache_key() {
  sed -n 's/.*"depHash": "\([0-9a-f]*\)".*/\1/p' "$work/$1/.lake/build/lib/lean/Downstream.trace"
}
seed_key=$(cache_key seed)
same_key=$(cache_key same-order)
reversed_key=$(cache_key reversed)
if [[ -z $seed_key || -z $reversed_key || $seed_key != "$same_key" || $seed_key == "$reversed_key" ]]; then
  printf 'Unexpected Downstream cache keys: %s / %s / %s\n' "$seed_key" "$same_key" "$reversed_key" >&2
  exit 1
fi
printf '\nDownstream cache key: seed = %s, same-order = %s, reversed = %s\n' \
  "$seed_key" "$same_key" "$reversed_key"
printf '\nReproduced the downstream compilation cache miss.\n'
