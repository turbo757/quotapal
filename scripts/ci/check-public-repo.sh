#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$repo_root"

required_files=(
  LICENSE
  NOTICE
  README.md
  CONTRIBUTING.md
  SECURITY.md
  PRIVACY.md
  THIRD_PARTY_NOTICES.md
)

for file in "${required_files[@]}"; do
  if [[ ! -s "$file" ]]; then
    echo "Missing required public repository file: $file" >&2
    exit 1
  fi
done

tracked_local_pattern='(^|/)(\.DS_Store|\.env|.*\.p8|.*\.mobileprovision|.*\.xcuserstate)$|(^|/)xcuserdata/'
if git ls-files | grep -E "$tracked_local_pattern" >/dev/null; then
  echo "Tracked local or sensitive files:" >&2
  git ls-files | grep -E "$tracked_local_pattern" >&2
  exit 1
fi

# Google 相关模式（GOCSPX- OAuth client secret、AIza API key、服务账号 JSON）
# 是补加的：此前规则不覆盖，导致一个真实的 Gemini OAuth secret 在源码里
# 存续一个多月而扫描始终为绿。
secret_pattern='BEGIN ([A-Z]+ )?PRIVATE KEY|AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9_]{20,}|xox[baprs]-[A-Za-z0-9-]{20,}|sk-[A-Za-z0-9_-]{20,}|GOCSPX-[A-Za-z0-9_-]{10,}|AIza[0-9A-Za-z_-]{35}|"type": "service_account"'
secret_files="$(
  git grep -l -E "$secret_pattern" -- . \
    ':(exclude)scripts/ci/check-public-repo.sh' \
    ':(exclude)scripts/ci/check-git-history-secrets.sh' || true
)"
if [[ -n "$secret_files" ]]; then
  echo "Possible credentials found in tracked files:" >&2
  printf '%s\n' "$secret_files" >&2
  exit 1
fi

personal_signing_pattern='DEVELOPMENT_TEAM = [A-Z0-9]{10};|PRODUCT_BUNDLE_IDENTIFIER = turbo\.'
signing_files="$(git grep -l -E "$personal_signing_pattern" -- '*.pbxproj' || true)"
if [[ -n "$signing_files" ]]; then
  echo "Personal signing configuration found:" >&2
  printf '%s\n' "$signing_files" >&2
  exit 1
fi

echo "Public repository hygiene checks passed."
