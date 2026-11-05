# `maxRecDepth` is exceeded by array/list literals of ~2000 elements; `maxRecDepth 0` is not "unlimited"

Draft issue text is in [ISSUE.md](ISSUE.md); not yet filed.

## Summary

A flat `#[...]` (or `[...]`) literal fails with `maximum recursion depth has been
reached` once it has more than 1944 elements (`Array Nat`, default options).
`set_option maxRecDepth 0` does not help: the threshold is identical to the
default. `maxRecDepth 100000` works.

[ArrayNat.lean](ArrayNat.lean) is the smallest failing case: an `Array Nat`
literal with 1945 elements.

[NodeMatrix.lean](NodeMatrix.lean) is the original report, reduced to the
smallest failing case: an `Array (Array Node)` with one row of 1322 elements
(1321 pass). The `Node` type is not needed; plain `Array Nat` fails too.

## Reproduce

```
./repro.sh [TOOLCHAIN]
```

Results are the same on v4.34.1, v4.35.0 and nightly-2026-10-30:

| Case | Result |
|--|--|
| `Array Nat`, N=1944 | ok |
| `Array Nat`, N=1945 | max recursion depth |
| N=3000, `maxRecDepth 0` | max recursion depth (same threshold as default) |
| N=3000, `maxRecDepth 8195` | max recursion depth |
| N=3000, `maxRecDepth 100000` | ok |
| `NodeMatrix.lean`, 1322 elements | max recursion depth (1321 ok; needs `maxRecDepth` >= 8195) |
