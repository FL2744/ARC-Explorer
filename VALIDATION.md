# ARC Explorer 0.3 validation

Validated on the development Mac; macOS 15 remains the minimum deployment target, not a claim of testing every macOS release.

- 28 Python remote-helper regression tests passed.
- Seven native tests passed: home-directory defaults and validation, force-quit/restart, SSH login request construction, real PTY input/resizing, dotenv round-trip and `0600` permissions, and a real local Mac shell.
- Fifteen runtime checks passed against the bundled Node and Pyright: ARC script safeguards, editor authentication, cross-origin rejection, bundled Monaco, Python completion, hover, and error diagnostics.
- Four stdio MCP protocol checks passed, including malformed job-ID and invalid-script rejection before SSH execution.
- Native UI checks confirmed the 04 Code & agents section, Python editing, embedded OpenCode, ARC usage notes in Help tools, and Local terminal after Web / Jupyter and Terminal. A local terminal command returned `Darwin`.
- Prior live integration checks verified ARC API authentication and DeepSeek-V4.1-Flash discovery. Bundled OpenCode answered a basic prompt with “Austin; 4.”
- Read-only MCP checks retrieved queue, partitions, job details and accounting history through an authenticated ARC Explorer SSH connection. OpenCode independently completed queue and job-detail tool calls. No jobs were submitted, cancelled or changed, and no remote files were modified.
- Version 0.3 screenshots were captured from the release build. They show interface states, not new inference or scheduler results.

## Dependency and runtime boundaries

Monaco 0.58.0 ships an older embedded DOMPurify. The reproducible editor build replaces it with DOMPurify 3.5.1; a runtime check verifies the patched version in the produced editor bundle. The unused upstream minified assets are not shipped. JavaScript engines are separately signed with runtime entitlements needed for JIT execution. The main app does not receive those entitlements.

OpenCode is a general coding agent, not a security sandbox. Its default approval rules and ARC instructions reduce accidental actions; users must review proposed edits, shell commands, submissions, and cancellations. The MCP submission checker catches common mistakes, not every possible shell construction. The app's separate configuration disables project-level OpenCode configuration, but users should still open only projects they intend to share with the agent. API credentials use a private plaintext `.env` file, not macOS Keychain.

The editor's Python language support does not install project dependencies or a Python execution environment. Remote authentication, API access, GPU availability and Slurm policy are controlled by ARC. The embedded OpenCode interface may require network access for web assets in addition to its ARC inference connection.
