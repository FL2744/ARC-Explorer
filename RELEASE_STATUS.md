# ARC Explorer 0.2 release verification

Version 0.2.0, build 5 · Apple Silicon · macOS 15+.

- Developer ID: William Taggart (HQSX3AJ8U7).
- Apple notarization: **Accepted**; submission `6d948718-fe1b-4924-a38c-5e3e9789b7f5`.
- Ticket stapled and validated. Strict signature verification passed.
- Gatekeeper assessment: **accepted**, Notarized Developer ID.
- App archive: 113,785,758 bytes; SHA-256 `6d63f71314797ead3a2a3e71abeaec75c90f8a572d88dbdfabf745e3e5e9f21d`.

The main app, askpass helper and bundled Node/OpenCode executables are signed. The JavaScript engines have separate JIT runtime entitlements. See [validation](VALIDATION.md) for functional checks and the limits of live ARC verification.
