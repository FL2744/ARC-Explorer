<img src="Resources/ARCExplorer.png" alt="ARC Explorer app icon" width="180" />

# ARC Explorer v0.3

**One workspace for ARC.** A native macOS front end for Virginia Tech Advanced Research Computing.

**Important**: this is not an official project of Virginia Tech or VT ARC. Do not contact them for support.

## Download the full app

**[Download ARC Explorer v0.3 for macOS — signed and notarized](https://github.com/FL2744/ARC-Explorer/releases/download/v0.3/ARC-Explorer-v0.3-macOS-arm64.zip)**

[Hugging Face mirror](https://huggingface.co/will-taggart/ARC-Explorer/resolve/main/downloads/ARC-Explorer-v0.3-macOS-arm64.zip?download=true) · [All release files](https://github.com/FL2744/ARC-Explorer/releases/tag/v0.3) · [Checksums](https://github.com/FL2744/ARC-Explorer/releases/download/v0.3/SHA256SUMS.txt)

Apple Silicon · macOS 15+ · approximately 109 MiB compressed, including Monaco, Pyright, Node.js, and OpenCode. Unzip the download, drag **ARC-Explorer.app** into Applications, and open it. The archive includes the complete native app and terminal library; no separate local Python installation or model weights are needed.

Developer ID signed, accepted by Apple's notarization service, and stapled. [Release verification](RELEASE_STATUS.md).

<div align="left">

**Technical paper:** [PDF](paper/ARC-Explorer.pdf) · [LaTeX](paper/ARC-Explorer.tex) · [Markdown](paper/TECHNICAL_PAPER.md) · [references](paper/references.bib)

</div>

## Six sections

| Section | Features |
| --- | --- |
| **01 Connection** | Saved TinkerCliffs, Falcon, Owl, and custom SSH profiles; key/agent or password + Duo authentication; native prompts; light and dark modes. |
| **02 Resources** | Live availability, allocation and quota reports, date-filtered job accounting, ARC dashboards, remote file browser, upload/download, and a lightweight UTF-8 editor. |
| **03 Jobs + software** | Explicit GPU/CPU/memory/time/account requests, editable scripts, save on Mac or ARC, Slurm submission and monitoring, logs and cancellation, GitHub/Hugging Face retrieval scripts, module discovery. |
| **04 Code & agents** | Bundled Monaco editor with Python syntax, Pyright completion, hover and diagnostics; embedded OpenCode using ARC/DeepSeek-V4.1-Flash, saved SSH connections, and reviewable Slurm tools. |
| **05 Sessions** | Full-width interactive login-node terminal and a separate local Mac terminal, embedded Web/Jupyter views, bookmarks, system-browser option, and loopback SSH tunnels to existing compute-node services. |
| **06 Help** | Expanded Slurm command reference, ARC usage notes in Help tools, and ARC-hosted LLM assistance with private `.env` API-key storage. |

## New in 0.3

Home directories and the shared Monaco/OpenCode project default to `~/`, with remembered user choices. Monaco adds **Save As…** and a remembered open/save folder. SSH password prompts are simpler, and the login terminal adds **Force quit terminal…** with reliable restart after shutdown. API keys still save only when you click **Save .env**.

## Screenshots

![Monaco with built-in Python support](Resources/screenshots/monaco.png)

**Figure 1.** Code & agents with bundled Python editing support. The code is an unsaved local example.

![OpenCode connected to the ARC provider](Resources/screenshots/opencode.png)

**Figure 2.** OpenCode with DeepSeek-V4.1-Flash selected. The screenshot shows an empty draft; no request was sent for this capture.

![ARC usage notes in Help tools](Resources/screenshots/usage.png)

**Figure 3.** ARC usage documentation embedded in the Help tools tab.

![Login terminal recovery controls](Resources/screenshots/terminal.png)

**Figure 4.** Login-node terminal controls, including Force quit terminal, shown offline.

## Requirements

- Apple Silicon Mac with **macOS 15 or later**. Intel binaries are not included.
- An ARC account and network access; use the VT VPN when required.
- Appropriate Slurm allocation and partition access for jobs.
- Remote Python 3 for the bounded management helper; remote Git and Git LFS for relevant repository operations.
- Optional ARC API key for LLM help.

The downloadable app uses native Apple frameworks and the system SSH client. **No separate local Python installation or external browser is required for the native workspace.** An external browser is available as a fallback for web services. No LLM weights are bundled; this Hugging Face repository distributes desktop software, not a model.

## Workflow

1. Connect with your cluster profile and complete SSH/Duo prompts.
2. Check live resources and allocation usage.
3. Set an allowed account, GPU partition, wall time, GPUs, CPUs, and memory. Review the script and submit it.
4. Inspect jobs and logs, edit small remote files, or open Sessions.
5. Use Help to inspect commands or ask an ARC-hosted model for advice.

**Login node is not for compute intensive jobs.** The built-in terminal is a real login-node shell and does not request a GPU. Use allocated compute resources for intensive work. The remote management helper runs briefly on the login host; site policy remains authoritative. See [ARC guidance](https://www.docs.arc.vt.edu/usage/abuse.html).

Saving a script never submits it. Resource settings are configured separately from saved script text. Closing the app does not cancel Slurm jobs. **Force quit terminal…** ends only the terminal’s local SSH process; commands attached to that shell may stop, but submitted batch jobs and the main ARC connection are not cancelled. Closing an SSH tunnel does not stop the underlying service or allocation.

## Files, software, and data boundaries

The file editor supports ordinary owned UTF-8 files up to 1 MiB and checks for remote changes before saving. Upload/download is limited to 8 MiB per file. This is not a bulk transfer client. The editor rejects links and unsupported metadata rather than silently discarding them.

GitHub/Hugging Face controls generate reviewable retrieval scripts. They check checkout origin and local modifications and do not automatically execute a repository's setup code. Private repositories require credentials on ARC; local tokens are not copied there.

The LLM assistant sends only the typed question and a general help instruction to the selected HTTPS endpoint. Files, logs, and SSH credentials are not automatically attached. Responses never execute commands. Model availability and account permissions are determined by ARC.

## Code & agents

The shared **local project folder** for Monaco and OpenCode defaults to `~/`. Use **Project folder…** in **04 Code & agents** to change it; your selection is remembered. Monaco includes Python highlighting, indentation, completion, hover information and Pyright diagnostics. No Python extension installation is required. Static analysis uses bundled standard-library stubs; project-specific package symbols depend on the environments available on your Mac. Running Python code requires your own Python interpreter locally or a configured environment in an ARC job. The editor does not execute code automatically.

In **Workspace tools**, enter the ARC API key or load the app's existing `.env`, then start **OpenCode**. The default is **ARC/DeepSeek-V4.1-Flash**, using `https://llm-api.arc.vt.edu/api/v1`. The key is stored only when you choose **Save .env**, in `~/Library/Application Support/ARC-Explorer/.env`, with mode `0600`. No macOS Keychain API is used for app credentials. This is a plaintext private file: protect your account and backups. Keys are excluded from this repository and never passed to remote SSH commands.

OpenCode runs on the Mac in the selected project. It uses the saved **Connections** host, PID, port, private-key path and active SSH control connection. Connect first for Duo or password authentication. Restart OpenCode after changing the connection or credentials. Its dedicated configuration does not overwrite your global OpenCode configuration. The local UI is loopback-only and password protected. Agent file edits and shell/remote actions require approval; review them before allowing them.

The included ARC tools query queues, history, partitions and job details; submit scripts through `sbatch`; and cancel an explicitly selected job. Submission requires an existing `/scratch` working directory. The agent defaults say to use `module reset`, stage/run in `/scratch` or `$TMPDIR`, and preserve results in `/projects`. The submission tool rejects common `module purge`, `/projects` working-directory and misaligned `normal_q` memory requests. These checks are safeguards for common mistakes, not a shell sandbox. General shell commands remain subject to user review.

The **Local terminal** in Sessions defaults to `~/` and remembers a configurable starting directory. The ARC home directory and **Destination on ARC** also default to `~/`; repository downloads into home use a repository-named subfolder. Monaco opens and saves in `~/` initially, remembers the chosen folder, and provides **Save As…**. It is independent of the ARC login terminal and makes no Slurm allocation.

See [ARC usage notes](https://www.docs.arc.vt.edu/usage.html), [ARC mistakes to avoid](https://www.docs.arc.vt.edu/usage/avoid.html), and [ARC coding-agent setup](https://www.docs.arc.vt.edu/ai/040_coding_agents.html).

## Build and test

Install Xcode command-line/build tools and Node.js/npm on an Apple Silicon Mac. The first build downloads pinned runtime packages and verifies the official Node archive checksum. End users need no separate editor, Python extension, Node.js, or OpenCode installation. The complete SwiftTerm source and its license are vendored.

```sh
bash build.sh dist/ARC-Explorer.app
python3 -m unittest discover -s Tests -p 'test_*.py' -v
swift test --build-system native -c release
Resources/CodeRuntime/node Tests/test_code_runtime.cjs
Resources/CodeRuntime/node Tests/test_mcp_protocol.cjs
```

The ordinary build is ad hoc signed for development. For a distributable build, use your own Developer ID Application certificate and an existing notarytool Keychain profile:

```sh
SIGNING_IDENTITY='Developer ID Application: Your Name (TEAMID)' \
NOTARY_PROFILE='your-profile-name' bash scripts/release.sh
```

The script signs with hardened runtime, waits for Apple acceptance, staples the ticket, checks Gatekeeper assessment, and packages the ZIP. Credentials are never included in the source repository.

## Documentation and scope

- [Technical report and screenshots](paper/README.md)
- [Validation and known limits](VALIDATION.md)
- [Third-party notices](THIRD_PARTY.md)
- [MIT license](LICENSE)
- [ARC documentation](https://www.docs.arc.vt.edu/)
- [ARC dashboards](https://dashboard.arc.vt.edu/dashboards?kiosk)

Experimental independent research software; not an official ARC product. The form currently supports single-node GPU jobs. Availability, policies, service compatibility, and model offerings can change. The macOS 15 deployment target has not been separately runtime-tested on every supported release.

Alejandro Grenier was involved in early discussions about how to build a common resource for accessing ARC resources.

**Technical paper authors:** William Taggart and Alejandro Grenier (Virginia Tech; alejandrog@vt.edu).

**Project author:** William Taggart · Modern and Classical Languages and Literatures · Virginia Tech · wtaggart@vt.edu.

Development and documentation were assisted by GPT-6 Astra and Codex. The full disclosure appears immediately before the technical report's references.
