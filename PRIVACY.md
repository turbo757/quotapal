# Privacy and local data

QuotaPal is local-first. The current 0.10.0 preparation build and planned 1.0
Mac release do not operate a QuotaPal cloud account service.

## Data stored locally

QuotaPalMac stores:

- latest provider quota snapshots;
- quota history used for staleness and future trend calculations;
- provider polling health;
- paired-device records and bearer-token hashes;
- local notification deduplication records;
- application settings.

The SQLite database is stored under the current user’s Application Support
directory. Provider credentials are not copied into this database.

## Credentials read on macOS

Depending on enabled providers, QuotaPal may read credentials already created
by the corresponding local tools:

- Claude Code Keychain entry and `~/.claude` configuration;
- Codex `auth.json` under `CODEX_HOME` or `~/.codex`;
- Kimi Code credentials under `~/.kimi-code`;
- Cursor local state database and Cursor Keychain entries;
- MiniMax configuration under `~/.minimax` or `~/.mavis`;
- Gemini OAuth credentials under `~/.gemini`.

QuotaPal may install and maintain its own small Claude Code statusline snippet
in `~/.claude/settings.json`; the bridge creates a backup before changing the
file. Cursor and Kimi refresh flows may update credentials issued by those
tools when an upstream refresh succeeds.

## Network destinations

QuotaPal contacts provider-owned usage or token endpoints required by enabled
collectors. Current destinations include Anthropic, ChatGPT, Kimi, Cursor,
MiniMax, and Google APIs. A user-configured Claude base URL may replace the
default Anthropic host.

The macOS LAN server exposes quota snapshots to paired clients. It does not
send provider credentials to iOS.

## Data not collected by the project

The project does not intentionally collect:

- source code or prompt contents;
- complete provider credentials;
- advertising identifiers;
- analytics or cross-app tracking data;
- contact, location, or payment data.

## Future cross-network version

The planned 3.0 version may copy the latest display snapshot to the user’s
CloudKit private database and use a minimal APNs Relay event. It will not upload
provider credentials, LAN bearer tokens, or APNs signing keys. That feature is
not part of the 0.10.0 or 1.0 stable scope.

## Independent project

QuotaPal is not affiliated with or endorsed by the providers it can monitor.
Provider services and privacy policies remain under their respective owners.
