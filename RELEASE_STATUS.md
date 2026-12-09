# ARC Explorer 0.3 release verification

Version 0.3.0, build 6 · Apple Silicon · macOS 15+.

- Developer ID: William Taggart (HQSX3AJ8U7).
- Apple notarization: **Accepted**; submission `2eef0112-2755-43bf-ae8e-9d7403d5a739`.
- Ticket stapled and validated. Strict signature verification passed.
- Gatekeeper assessment: **accepted**, Notarized Developer ID.
- App archive: 114,087,427 bytes; SHA-256 `3a587c38b6d90de6313b52d3d7551e0394580680de3ad6e4f96361bd03004031`.

The main app, askpass helper and bundled Node/OpenCode executables are signed. The JavaScript engines have separate JIT runtime entitlements. See [validation](VALIDATION.md) for functional checks and the limits of live ARC verification.
