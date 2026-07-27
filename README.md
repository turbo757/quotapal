# QuotaPal

English | [简体中文](./README.zh-CN.md)

**Local-first AI quota monitor for macOS.**

QuotaPal collects usage limits from AI tools already signed in on your Mac,
stores snapshots locally, and shows them in a native menu bar interface.
Provider credentials stay on the Mac.

<img src="./docs/images/menubar-panel.png" alt="QuotaPal menu bar panel" width="380">

> Current version: **1.0.0 macOS local release**. The 1.0 source tree does not
> contain an iOS target, LAN server, pairing, Bonjour, or cross-network runtime.

The interface is available in English, Simplified Chinese, and Traditional
Chinese. It follows your system language by default, and you can pick one on
first launch or later in Settings — no restart needed.

## What works

- Native macOS menu bar app with optional Dock presence.
- Background provider polling and per-provider failure isolation.
- SQLite/WAL snapshots, history, health, and notification ledger.
- Claude Code statusline bridge with API fallback.
- Codex local OAuth usage collection.
- Local quota threshold and reset notifications.
- English, Simplified Chinese, and Traditional Chinese interface.

### Provider status

| Provider | Status | Credential source |
|---|---|---|
| Claude Code | Stable | Claude Code Keychain / `~/.claude` |
| Codex | Stable | `CODEX_HOME/auth.json` or `~/.codex/auth.json` |
| Kimi Code | Preview | `~/.kimi-code` |
| Cursor | Preview | Cursor local state / Keychain |
| MiniMax Token Plan | Preview | `MINIMAX_API_KEY`, `~/.minimax`, or `~/.mavis` |
| Gemini CLI | Preview | `~/.gemini/oauth_creds.json` |

Preview means the collector and parser exist, but runtime behavior may depend
on the installed tool, plan type, region, and upstream response shape.

QuotaPal reads credentials that each tool already stored on this Mac after you
signed in yourself. It does not sign you in, proxy your traffic, or copy the
credentials anywhere. Where a token has to be renewed, QuotaPal calls the same
official endpoint the tool itself uses.

Gemini is the one exception: Google's token endpoint requires an OAuth client
secret that belongs to the Gemini CLI and is therefore not shipped here.
An unexpired Gemini token works as-is; renewing one requires supplying your own
`GEMINI_CLIENT_ID` and `GEMINI_CLIENT_SECRET`, or simply re-running
`gemini auth`.

## Release train

| Version | Scope |
|---|---|
| 1.0.0 | macOS local collection, SQLite, menu bar, local notifications |
| 2.0.0 | Planned iOS companion and LAN connection |
| 3.0.0 | Planned CloudKit snapshot fallback and APNs Relay fact events |

iOS/LAN development has been preserved separately on
`codex/v2-ios-lan-preview`; it is not part of the 1.0 source or build graph.
See the [release plan](./docs/product/open-source-release-plan.md) and
[ADR-0015](./docs/decisions/0015-macos-only-1-0-release-boundary.md).

## Privacy and security

- Provider OAuth tokens and API keys stay on the Mac.
- Provider credentials are not stored in QuotaPal’s SQLite database.
- QuotaPal 1.0 does not operate a cloud account or remote access service.
- Never include full credentials in logs, issues, fixtures, or screenshots.

Read [PRIVACY.md](./PRIVACY.md) and [SECURITY.md](./SECURITY.md) before enabling
or contributing a provider integration.

## Requirements

- macOS 14 or later
- Xcode 26.5 or later

QuotaPalMac is intentionally not sandboxed because local AI tool credentials
live in other applications’ Keychain entries and dotfiles. The intended
distribution path is Developer ID signing and notarization, not the Mac App
Store.

## Build from source

Clone the repository and open the root workspace:

```sh
open QuotaPal.xcworkspace
```

Use only `QuotaPal.xcworkspace`; opening the individual project can create a
separate DerivedData tree and leave stale app copies discoverable by Spotlight
or the Dock.

Run tests and an unsigned build:

```sh
swift test --package-path QuotaPalKit
swift test --package-path QuotaPalStore
xcodebuild -workspace QuotaPal.xcworkspace -scheme QuotaPalMac \
  -configuration Debug CODE_SIGNING_ALLOWED=NO build
```

The repository does not include a Development Team or provisioning profile.
Select your own team and bundle identifier only for a signed release. See
[`Config/Local.xcconfig.example`](./Config/Local.xcconfig.example).

## Repository layout

```text
QuotaPalKit/      Core models, mapping, collectors, rules, and UI
QuotaPalStore/    macOS-only GRDB/SQLite persistence
macos/            QuotaPalMac application
docs/             Product, architecture, operations, ADRs, and future designs
scripts/          Reproducible project utilities
```

## Contributing

Read [CONTRIBUTING.md](./CONTRIBUTING.md) and the
[code of conduct](./CODE_OF_CONDUCT.md). Architecture, platform, dependency,
and security-model changes require an ADR before implementation.

## License

QuotaPal source code is licensed under the
[Apache License 2.0](./LICENSE). Third-party attributions are listed in
[THIRD_PARTY_NOTICES.md](./THIRD_PARTY_NOTICES.md).

The QuotaPal name, logo, and application icons identify the upstream project;
the software license does not grant broader trademark rights.

Claude, OpenAI, ChatGPT, Codex, Cursor, Kimi, MiniMax, Gemini, and other
provider names belong to their respective owners. QuotaPal is not affiliated
with or endorsed by those providers.
