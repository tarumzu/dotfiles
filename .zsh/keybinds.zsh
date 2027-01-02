bindkey -e

# ^K: 親ディレクトリへ移動 (cd だと enhancd の選択画面が開くため builtin)
function cdup() {
   echo
   builtin cd ..
   zle reset-prompt
}
zle -N cdup
bindkey '^K' cdup

# ↑ / ↓: 入力中の文字を含む履歴を検索 (端末のモードで届くコードが変わるため両方に割り当てる)
if (( $+widgets[history-substring-search-up] )); then
  bindkey '^[[A' history-substring-search-up
  bindkey '^[OA' history-substring-search-up
  bindkey '^[[B' history-substring-search-down
  bindkey '^[OB' history-substring-search-down
fi

# ^R (履歴) / ^T (ファイル) / Alt-C (cd) は fzf シェル統合 (tools.zsh) が提供
