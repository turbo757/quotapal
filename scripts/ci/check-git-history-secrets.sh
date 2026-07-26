#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$repo_root"

# Google 相关模式（GOCSPX- OAuth client secret、AIza API key、服务账号 JSON）
# 是补加的：此前规则不覆盖，导致一个真实的 Gemini OAuth secret 在源码里
# 存续一个多月而扫描始终为绿。
secret_pattern='BEGIN ([A-Z]+ )?PRIVATE KEY|AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9_]{20,}|xox[baprs]-[A-Za-z0-9-]{20,}|sk-[A-Za-z0-9_-]{20,}|GOCSPX-[A-Za-z0-9_-]{10,}|AIza[0-9A-Za-z_-]{35}|"type": "service_account"'
found=0

while IFS= read -r commit; do
  files="$(
    git grep -l -E "$secret_pattern" "$commit" -- . \
      ':(exclude)scripts/ci/check-public-repo.sh' \
      ':(exclude)scripts/ci/check-git-history-secrets.sh' 2>/dev/null || true
  )"
  if [[ -n "$files" ]]; then
    found=1
    echo "Possible credential pattern in commit $commit:" >&2
    printf '%s\n' "$files" | sed "s/^${commit}://" >&2
  fi
done < <(git rev-list --all)

if [[ "$found" -ne 0 ]]; then
  echo "Git history secret scan failed. Review findings without printing secret contents." >&2
  exit 1
fi

echo "Git history secret scan passed."
