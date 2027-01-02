#!/bin/bash
# asdf から mise への移行 (mac_setup.sh から呼ばれる。単体実行も可、asdf が無ければ no-op)
set -euo pipefail

asdf_dir="${ASDF_DATA_DIR:-${HOME}/.asdf}"
tool_versions="${HOME}/.tool-versions"

brew_asdf=0
if brew list --formula asdf &>/dev/null; then
  brew_asdf=1
fi
if [ ! -d "$asdf_dir" ] && [ "$brew_asdf" -eq 0 ]; then
  exit 0
fi
if ! command -v mise &>/dev/null; then
  echo "error: mise is not installed (run mac_setup.sh, or: brew install mise)" >&2
  exit 1
fi

echo "Migrating from asdf to mise..."
failed=()

# -C /: ~/.tool-versions を読ませない (未 trust の ref: / path: があると全コマンドが失敗するため)
run_mise() {
  mise -C / "$@" </dev/null
}

# グローバル指定を書き写す (mise は ~/.tool-versions を $HOME の外では読まない)
if [ -f "$tool_versions" ]; then
  while read -r tool versions || [ -n "$tool" ]; do
    specs=()
    for version in $versions; do
      # system (= 管理しない) は mise では非推奨。書かなければ同じ意味になる
      [ "$version" = "system" ] || specs+=("${tool}@${version}")
    done
    [ "${#specs[@]}" -gt 0 ] || continue
    run_mise use -g "${specs[@]}" || failed+=("${specs[*]} (global)")
  done < <(sed 's/#.*//' "$tool_versions")
fi

# インストール済みの全バージョンを入れ直す (mise は asdf の実体を再利用できない)
for dir in "$asdf_dir"/installs/*/*/; do
  [ -d "$dir" ] || continue
  dir="${dir%/}"
  version="${dir##*/}"
  tool="$(basename "$(dirname "$dir")")"
  if ! run_mise install "${tool}@${version}"; then
    failed+=("${tool}@${version}")
    continue
  fi

  # グローバル npm パッケージも同じ版で入れ直す (node 以外はここに一致しない)
  for manifest in "$dir"/lib/node_modules/{*,@*/*}/package.json; do
    [ -f "$manifest" ] || continue
    package="$(jq -r '"\(.name)@\(.version)"' "$manifest")"
    case "$package" in
      npm@*|corepack@*) continue ;; # node に同梱
    esac
    # npm link は手元のソースを指すので、同名の公開パッケージを誤って入れない
    if [ -L "${manifest%/package.json}" ]; then
      echo "warn: skipped npm-linked package ${package}; run \`npm link\` again" >&2
      continue
    fi
    run_mise exec "${tool}@${version}" -- npm install -g "$package" \
      || failed+=("${package} (npm, ${tool}@${version})")
  done
done

if [ "${#failed[@]}" -gt 0 ]; then
  {
    echo "warn: asdf was left in place because these could not be migrated:"
    printf '  %s\n' "${failed[@]}"
    echo "Fix them (or uninstall them from asdf), then re-run $0"
  } >&2
  exit 1
fi

if [ "$brew_asdf" -eq 1 ]; then
  brew uninstall --formula asdf
fi
# 削除はせず退避 (残すと $HOME 配下で ~/.tool-versions が mise のグローバル設定より優先される)
stamp="$(date "+%Y%m%d_%H%M%S")"
for path in "$tool_versions" "$asdf_dir"; do
  if [ -e "$path" ]; then
    mv "$path" "${path}_${stamp}"
    echo "Moved ${path} to ${path}_${stamp} (delete it once everything works)"
  fi
done
echo "Done. Open a new terminal to use mise."
