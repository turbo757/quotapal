# Contributing to QuotaPal

Thanks for helping improve QuotaPal.

## Before opening a change

1. Read [AGENTS.md](./AGENTS.md), [task-state.md](./task-state.md), and the relevant ADRs.
2. Search existing issues and pull requests.
3. For a new feature, update the capability list before implementation.
4. For an architecture, platform, dependency, or security-model change, add an ADR first.

## Local setup

Requirements:

- macOS 14 or later
- Xcode 26.5 or later
- Swift 5.9 package manifest support

Open and build only the root `QuotaPal.xcworkspace`.

```sh
swift test --package-path QuotaPalKit
swift test --package-path QuotaPalStore
xcodebuild -workspace QuotaPal.xcworkspace -scheme QuotaPalMac \
  -configuration Debug CODE_SIGNING_ALLOWED=NO build
xcodebuild -workspace QuotaPal.xcworkspace -scheme QuotaPal \
  -configuration Debug -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build
```

The projects intentionally do not contain a Development Team. For signed
device builds, select your own team and use bundle identifiers registered to
that team. Do not commit local signing, CloudKit, provisioning, or secret
configuration.

## Change boundaries

- Shared models, mapping, rules, and reusable UI belong in `QuotaPalKit`.
- macOS-only persistence belongs in `QuotaPalStore`.
- iOS-only code belongs in `ios/QuotaPal`.
- macOS-only application code belongs in `macos/QuotaPalMac`.
- Provider failures must degrade independently; one failed provider must not
  blank the whole dashboard.
- Provider credentials must never be logged, stored in fixtures, or included
  in issues and screenshots.

## Pull requests

A pull request should include:

- the problem and intended behavior;
- the affected release scope: 1.0 local, 2.0 LAN, or 3.0 anywhere;
- tests or an explanation of why tests are not applicable;
- build/runtime evidence proportionate to the risk;
- documentation and changelog updates for user-visible behavior.

Keep unrelated changes out of the same pull request.

## Provider integrations

QuotaPal integrates with provider usage endpoints that may be undocumented or
change without notice. New integrations must:

- isolate request and response mapping behind a collector;
- redact tokens, cookies, account identifiers, and raw credential payloads;
- retain the last valid snapshot on transient failures;
- include parser tests with synthetic, non-secret fixtures;
- be labelled Preview until validated with a real redacted response.

## License

By submitting a contribution, you agree that it is licensed under the
[Apache License 2.0](./LICENSE).
