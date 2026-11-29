# Issue Tracker Index

This index organizes active, completed, and closed tracking files under
`issues/` by release horizon without changing repository release gates in
[docs/release-gates.json](../docs/release-gates.json).

## Near-term Milestone (v0.11 — Interactive UI & Host Integration)

- [0026: macOS text composition host](open/0026-macos-text-composition-host.md) — bounded `NSTextInputClient` and live command-palette wiring shipped; real Kotoeri IME qualification open
- [0027: Windows IME composition transport and desktop integration](open/0027-windows-ime-composition-handoff.md) — host transport implemented; physical IME acceptance pending
- [0028: Wayland/Linux IME composition transport and desktop integration](open/0028-wayland-ime-composition-handoff.md) — synthetic acceptance passed; physical IME acceptance pending
- [0022: Apple Silicon macOS command-palette integration and Japanese IME qualification](open/0022-apple-silicon-macos-command-palette-parity.md) — live palette + `MacPaletteTextHost` synthetic E2E passing; real Kotoeri IME / AX pending
- [0023: Windows command-palette integration and Japanese IME qualification](open/0023-windows-command-palette-parity.md) — implementation present; physical input and Japanese IME pending
- [0024: Apple Silicon macOS reusable Button integration and qualification](open/0024-apple-silicon-macos-button-integration.md) — synthetic E2E passing; external AX client pending
- [0025: Windows reusable Button integration and qualification](open/0025-windows-button-integration.md) — fixture and frame smoke implemented; physical input pending
- [20261019-m3-textfield-dialog-coordination](open/20261019-m3-textfield-dialog-coordination.md) — TextField / Dialog cross-repo coordination and M3 boundaries
- [0029: Proposal: usable command-palette integration milestone](open/0029-usable-command-palette-integration-milestone.md) — reusable command-palette integration milestone (renumbered from `0020-*` to resolve duplicate prefix)

## Mid-term Milestone (v0.12 — Platform Parity, Browser, & Ecosystem)

- [0006: macOS native backend roadmap](open/0006-macos-native-backend.md)
- [0007: Ubuntu native backend roadmap](open/0007-ubuntu-native-backend.md)
- [0008: Windows native backend roadmap](open/0008-windows-native-backend.md)
- [0009: Browser backend roadmap](open/0009-browser-backend.md)
- [0011: Electron / Tauri migration path](open/0011-electron-tauri-migration.md)
- [0013: Generated API and MCP adapters](open/0013-generated-api-and-mcp-adapters.md)
- [0016: MCP endpoint topology and asynchronous lifecycle conformance](open/0016-mcp-endpoint-lifecycle-conformance.md)
- [20261015-ecosystem-charter-and-merge-gates](open/20261015-ecosystem-charter-and-merge-gates.md)

## Backlog & 1.0 Release Gates

- [0001: gpui.mbt product charter and compatibility goal](open/0001-product-charter-and-compatibility.md)
- [0003: Testing: property-based, mutation, and visual validation](open/0003-testing-pbt-mutation-and-visual-validation.md)
- [0004: Platform, rendering, and native-boundary roadmap](open/0004-platform-rendering-and-native-boundaries.md)
- [0005: Production readiness and release gates](open/0005-production-readiness-and-release-gates.md)
- [0017: Terminal UI backend and shared application semantics](open/0017-tui-backend.md)
- [0018: MZed native island migration roadmap](open/0018-mzed-native-island-roadmap.md)
- [0019: MZed native coexistence proof](open/0019-mzed-native-coexistence-proof.md)
- [0020: Collaborative interaction layer](open/0020-collaborative-interaction-layer.md)
- [0021: Mobile and foldable adaptive architecture proposal](open/0021-mobile-foldable-adaptive-architecture-proposal.md)

## Done & Closed

- [0002: Architecture and dependency policy](done/0002-architecture-and-dependency-policy.md) (`done`)
- [0006: Upstream provenance and porting policy](done/0006-upstream-provenance-and-porting-policy.md) (`done`)
- [0010: Browser development toolchain: Vite+ and MoonBit plugin](done/0010-browser-vite-plus-toolchain.md) (`done`)
- [20261019-gp-01b-text-host-contract](done/20261019-gp-01b-text-host-contract.md) (`done`)
- [0012: Semantic capability model for GUI / API / MCP parity](closed/0012-semantic-capability-model.md) (`closed`)
- [0014: GUI / API / MCP equivalence conformance suite](closed/0014-gui-api-mcp-equivalence-conformance.md) (`closed`)
- [0015: Capability registry owner lifecycle](closed/0015-capability-owner-lifecycle.md) (`closed`)
