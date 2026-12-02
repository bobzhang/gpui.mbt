# Portable bounds replay

This directory mirrors the input arrays and raw Rust observations from `gpui-conformance`. The family manifests bind those bytes to the Zed revision that produced them. `bounds-intersects` and `bounds-join` exercise assertions from two upstream tests plus additional probes; `bounds-contains` probes an upstream method, not a third upstream test. A passing replay is not a live Rust run or a native UI test.

Run one comparison from the module root, without Zed, Cargo, or a display:

```sh
python3 scripts/replay_bounds_intersects.py --target wasm-gc --family bounds-join \
  --baseline-ref origin/main --report _build/reference/wasm-gc-join.json
```

On pull requests CI checks all three families on JS, native, Wasm, and Wasm GC. It rejects changed or removed cases from the base commit, even if both current hashes have been refreshed. Each target uploads its three reports, including mismatches. Runs on `main` and `v*` tags also produce these artifacts. `candidate_revision` names the tested checkout; if `candidate_dirty` is true the revision alone cannot reproduce it.

To add cases, first extend the corresponding array in `gpui-conformance` and rerun its `adapters/bounds_intersects_rust.py` at the pinned upstream source. Copy the input and raw `results/bounds-*-reference.ndjson` here byte-for-byte, then update both hashes in the family manifest. Never record candidate output as reference output. Preserve existing inputs and observations when extending a family.
