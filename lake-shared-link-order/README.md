# Lake: directory enumeration order changes shared library bytes and downstream cache keys

## Summary

On Lean `nightly-2026-11-29`, Lake links the objects of a globbed Lean library
in module discovery order. Two copies of a package can use the same object
files and produce different shared library bytes. A downstream module that
loads the library during elaboration then misses the artifact cache.

## Expected vs actual

Expected behavior is identical shared library bytes and downstream cache reuse
across equivalent checkouts when only directory enumeration order changes.

Lake links the same two object files in opposite orders, produces different
shared library bytes, and recompiles `Downstream` under a different cache key.

## Reproduction

Run `./repro.sh` with elan, Bash, and a C compiler on Linux. The toolchain is
pinned in `lean-toolchain`. The package has no dependencies.

`Upstream` contains two independent modules selected by the glob `Upstream.+`.
`Downstream` uses `meta import Upstream.A`, which makes Lake load the precompiled
`Upstream` shared library during elaboration.

The script builds three clean copies using one temporary local Lake artifact
cache. An `LD_PRELOAD` shim controls the order of the real entries returned by
Lean's `IO.FS.readDir` for the `Upstream` source directory. This makes the test
independent of the host filesystem's enumeration order.

| Copy | Directory order | `Upstream:shared` | `Downstream` |
| --- | --- | --- | --- |
| `seed` | `A.lean`, `B.lean` | Built | Built |
| `same-order` | `A.lean`, `B.lean` | Reused | Reused |
| `reversed` | `B.lean`, `A.lean` | Built | Built |

The script checks that Lake reused both object files in `reversed` and compares
them byte for byte with the seed. It reads the actual linker response files to
check the two link orders, compares the shared libraries, and checks the
`depHash` in each `Downstream.trace`. It exits zero when it reproduces the bug.

## Root cause

Glob expansion visits `IO.FS.readDir` entries in returned order.
`LeanLib.recCollectLocalModules` preserves discovery order for independent
modules, and `LeanLib.recBuildShared` passes their object files to the linker
in that order. [Directory traversal](https://github.com/leanprover/lean4/blob/80362eeeada90bd5e5b0aae9d1d15dd95978a6d4/src/Lean/Util/Path.lean#L34-L41), [library build](https://github.com/leanprover/lean4/blob/80362eeeada90bd5e5b0aae9d1d15dd95978a6d4/src/lake/Lake/Build/Library.lean#L139-L164)

The downstream module's setup includes the imported dynamic library's content
hash in its input trace. Linking a different binary therefore changes the
downstream compilation cache key even when its source and Lean imports are
identical. [Shared library trace](https://github.com/leanprover/lean4/blob/80362eeeada90bd5e5b0aae9d1d15dd95978a6d4/src/lake/Lake/Build/Common.lean#L1044-L1061), [module setup trace](https://github.com/leanprover/lean4/blob/80362eeeada90bd5e5b0aae9d1d15dd95978a6d4/src/lake/Lake/Build/Module.lean#L700-L738)

## Environment

Verified on x86-64 Linux with Lean `4.38.0-nightly-2026-11-29`
(`80362eeeada90bd5e5b0aae9d1d15dd95978a6d4`).
