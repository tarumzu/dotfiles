#!/bin/bash
# asdf から mise への移行 (mac_setup.sh から呼ばれる。単体実行も可、asdf が無ければ no-op)
# 全部入れ終わるまで mise のグローバル設定にも asdf にも触らない (途中で失敗しても元のまま使える)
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

failed=()
not_carried=""

# -C /: ~/.tool-versions を読ませない (未 trust の ref: / path: があると全コマンドが失敗するため)
# LOG_LEVEL: グローバル設定を書く前に出る「mise use してください」という警告が紛らわしいので抑える
run_mise() {
  MISE_LOG_LEVEL=error mise -C / "$@" </dev/null
}

# グローバル npm パッケージを実体ごとコピーする (名前と版で入れ直すと、同名の別パッケージが入りうる)
# 同じ版の node 同士なのでネイティブ拡張もそのまま動く。コピー先に既にあるものは上書きしない
copy_npm_globals() {
  local from="$1" to="$2" path name
  [ -d "$to" ] || return 1
  for path in "$from"/lib/node_modules/{*,@*/*}; do
    name="${path#"$from/lib/node_modules/"}"
    case "$name" in
      npm|corepack) continue ;; # node に同梱
      @*/*) ;;
      @*) continue ;; # スコープのディレクトリ自体
    esac
    if [ ! -e "$path" ] || [ -e "$to/lib/node_modules/$name" ]; then
      continue
    fi
    mkdir -p "$(dirname "$to/lib/node_modules/$name")" || return 1
    if [ -L "$path" ]; then
      # npm link は相対リンクのことがあるので、実際の場所へ張り直す
      ln -s "$(cd "$path" && pwd -P)" "$to/lib/node_modules/$name" || return 1
    else
      cp -R "$path" "$to/lib/node_modules/$name" || return 1
    fi
  done
  # 実行ファイルは ../lib/node_modules への相対リンクなので、そのまま写せる (リンク切れは除く)
  for path in "$from"/bin/*; do
    if [ -L "$path" ] && [ -e "$path" ] && [ ! -e "$to/bin/${path##*/}" ]; then
      cp -R "$path" "$to/bin/" || return 1
    fi
  done
}

exit_if_failed() {
  [ "${#failed[@]}" -gt 0 ] || return 0
  {
    echo "warn: still using asdf, because these could not be migrated to mise:"
    printf '  %s\n' "${failed[@]}"
    echo "Fix them (or uninstall them from asdf), then re-run $0"
  } >&2
  exit 1
}

# インストール済みの全バージョンを入れ直す (mise は asdf の実体を再利用できない)
for dir in "$asdf_dir"/installs/*/*/; do
  [ -d "$dir" ] || continue
  dir="${dir%/}"
  version="${dir##*/}"
  tool="$(basename "$(dirname "$dir")")"
  echo "Installing ${tool}@${version} with mise..."
  if ! run_mise install "${tool}@${version}"; then
    failed+=("${tool}@${version}")
    continue
  fi
  if [ -d "$dir/lib/node_modules" ]; then
    copy_npm_globals "$dir" "$(run_mise where "${tool}@${version}")" \
      || failed+=("global npm packages of ${tool}@${version}")
  fi
  case "$tool" in
    ruby|python|golang|rust|perl|php)
      case " $not_carried " in
        *" $tool "*) ;;
        *) not_carried="${not_carried:+$not_carried }$tool" ;;
      esac ;;
  esac
done
exit_if_failed

# グローバル指定を書き写す (mise は ~/.tool-versions を $HOME の外では読まない)
if [ -f "$tool_versions" ]; then
  while read -r tool versions || [ -n "$tool" ]; do
    specs=()
    for version in $versions; do
      # system (= 管理しない) は mise では非推奨。書かなければ同じ意味になる
      [ "$version" = "system" ] || specs+=("${tool}@${version}")
    done
    [ "${#specs[@]}" -gt 0 ] || continue
    # mise 側で既に選んだ版があれば尊重する
    if [ -n "$(run_mise ls --current --no-header "$tool" 2>/dev/null || true)" ]; then
      echo "Keeping the global ${tool} version already set in mise"
      continue
    fi
    run_mise use -g "${specs[@]}" || failed+=("${specs[*]} (global)")
  done < <(sed 's/#.*//' "$tool_versions")
fi
exit_if_failed
run_mise reshim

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
if [ -n "$not_carried" ]; then
  echo "note: packages you installed into these languages (gems, pip packages, ...) were not carried over: $not_carried"
fi
echo "Migrated from asdf to mise. Open a new terminal to use it."
