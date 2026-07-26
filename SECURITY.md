# Security policy

## Supported versions

QuotaPal is currently in the 0.x preparation stage. Security fixes are applied
to the latest development branch. Formal support begins with 1.0.0.

## Reporting a vulnerability

Use GitHub Private Vulnerability Reporting when the public repository enables
it. Do not open a public issue for:

- credential or token exposure;
- authentication bypass;
- unsafe local-network access;
- arbitrary file read/write;
- insecure update or distribution behavior;
- a vulnerability that includes private user data.

If private reporting is temporarily unavailable, open a public issue containing
only the text “Security contact requested” and no exploit details or secrets.

Please include:

- affected version or commit;
- affected platform;
- reproducible steps using synthetic credentials where possible;
- impact and expected security boundary;
- whether the report concerns local, LAN, CloudKit, or Relay scope.

## Security boundaries

- Provider OAuth tokens and API keys remain on the Mac.
- The iOS pairing bearer token is stored in Keychain and is not synchronized
  through iCloud.
- LocalServer is a LAN interface and must require bearer authentication in the
  stable 2.0 release.
- CloudKit stores only display snapshots in the planned 3.0 release.
- APNs `.p8` keys must exist only in the Relay secret store.
- Logs, fixtures, issues, crash reports, and screenshots must not contain full
  credentials, cookies, device tokens, or pairing tokens.

See [docs/architecture/security.md](./docs/architecture/security.md) for the
current implementation model.
