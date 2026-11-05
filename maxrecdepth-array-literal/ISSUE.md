# `maxRecDepth` exceeded on array/list literals with ~2000 elements, and `set_option maxRecDepth 0` does not lift the limit

### Prerequisites

- [x] Put an X between the brackets on this line if you have done all of the following:
  - Checked that your issue isn't already filed.
  - Reduced the issue to a minimal, self-contained, reproducible test case.

### Description

A flat array literal of a couple of thousand elements fails to elaborate with the default `maxRecDepth`:

```lean
def m : Array Nat := #[0, 1, 2, /- ... -/ 1944]  -- 1945 elements
```

```
error: maximum recursion depth has been reached
use `set_option maxRecDepth <num>` to increase limit
use `set_option diagnostics true` to get diagnostic information
```

1944 elements elaborate fine, 1945 fail. `List Nat` literals behave the same. The limit is on the *length* of a flat literal, not on any nesting in the source, so it is easy to hit with generated code. For `Array (Array Node)` with `inductive Node | a (value : Nat) | b (value : Node)` and entries `.b (.a n)`, 1322 elements are enough.

Two things look wrong:

1. Elaborating a flat literal of n elements needs recursion depth growing with n. `maxRecDepth 8195` is the minimum for the `Node` example at 1322 elements, and 3000 `Nat`s still fail at 8195.
2. `set_option maxRecDepth 0` does not remove the limit. It behaves exactly like the default (the failure threshold is the same, 1945 elements), so it is neither "unlimited" nor a limit of 0.

Setting a large value such as `100000` works.

### Context

We generate large literals (tens of thousands of elements) programmatically.

### Steps to Reproduce

Files and scripts: https://github.com/dranov/lean-bugs/tree/main/maxrecdepth-array-literal

```bash
lean ArrayNat.lean                                              # error: maximum recursion depth has been reached
lean <(echo 'set_option maxRecDepth 0'; cat ArrayNat.lean)      # same error
lean <(echo 'set_option maxRecDepth 100000'; cat ArrayNat.lean) # ok
```

`ArrayNat.lean` is a single line, `def m : Array Nat := #[0, 1, 2, ..., 1944]`.

### Expected behavior

Elaborating a flat literal should not hit the recursion limit at this size. Failing that, `maxRecDepth 0` should mean what a user would expect (no limit), or be documented as not doing so.

### Actual behavior

`maximum recursion depth has been reached` as above, and `maxRecDepth 0` is silently equivalent to the default.

### Versions

Reproduced on Lean 4.34.1, 4.35.0 and nightly-2026-10-30 (macOS arm64).

### Impact

Add :+1: to [issues you consider important](https://github.com/leanprover/lean4/issues?q=is%3Aissue+is%3Aopen+sort%3Areactions-%2B1-desc).
