# Portable bounds replay

This directory mirrors the input arrays and raw reference observations from `gpui-conformance`. The family manifests bind those bytes to the Zed revision and the Rust toolchain that produced them. `bounds-intersects`, `bounds-join`, and `pixels-to-i32` exercise three upstream test declarations plus additional probes; `bounds-contains` probes an upstream method, not a fourth upstream test. A passing replay is a recorded comparison, not a live Rust run or a native UI test.

Run one comparison from the module root, without Zed, Cargo, or a display:

```sh
python3 scripts/replay_bounds_intersects.py --target wasm-gc --family bounds-join \
  --baseline-ref origin/main --report _build/reference/wasm-gc-join.json
```

On pull requests, pushes, and manual runs CI checks all thirteen families on JS, native, Wasm, and Wasm GC. It rejects changed or removed cases from the base commit, even if both current hashes have been refreshed. When no base SHA is supplied it compares with `origin/main`. A family's first introduction has no prior bytes and is exempt from that comparison. Each target uploads its reports, including mismatches. Runs on `main` and `v*` tags also produce these artifacts. `candidate_revision` names the tested checkout; if `candidate_dirty` is true the revision alone cannot reproduce it.

Reference recordings come from the real `gpui` crate in a full Zed checkout at `990565e563c9973425dac6dd72606b0d2dd9e21f`, built with `test-support` on Rust 1.100.1. `gpui-conformance/scripts/record_gpui_oracle.py` builds the crate, runs the original upstream tests, and retains `results/provenance/<family>.json`. Every manifest must carry that oracle record; a manifest without it is rejected.

To add cases, extend the array in `gpui-conformance`, rerun the recorder against the pinned full checkout, and copy the input and raw `results/bounds-*-reference.ndjson` here byte-for-byte. Update the manifest's two hashes and its `oracle` block. Never record candidate output as reference output. Preserve existing inputs and observations when extending a family.
