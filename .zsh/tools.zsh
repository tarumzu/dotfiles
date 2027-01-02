# enhancd
export ENHANCD_FILTER=fzf

# Android SDK (Android Studio のデフォルト配置: ~/Library/Android/sdk)
# 未インストール時は静かにスキップ
if [ -d "$HOME/Library/Android/sdk" ]; then
  export ANDROID_HOME="$HOME/Library/Android/sdk"
  export ANDROID_SDK_ROOT="$ANDROID_HOME"
  for _p in platform-tools cmdline-tools/latest/bin emulator; do
    [ -d "$ANDROID_HOME/$_p" ] && export PATH="$PATH:$ANDROID_HOME/$_p"
  done
  unset _p
fi

# mise への移行 (mac_setup.sh) が済むまでは asdf も使えるようにする (済めば ~/.asdf ごと無くなる)
if [ -d "${ASDF_DATA_DIR:-$HOME/.asdf}/shims" ]; then
  path=("${ASDF_DATA_DIR:-$HOME/.asdf}/shims" $path)
fi

# mise: 言語バージョンとディレクトリ単位の環境変数 (java を入れていれば JAVA_HOME も追従する)
if command -v mise > /dev/null; then
  eval "$(mise activate zsh)"
fi

# エディタ
export EDITOR=nvim
# man を nvim の :Man! で開く (syntax highlight / 折返し / `/` 検索が効く)
export MANPAGER='nvim +Man!'

# bat のテーマ (端末の背景色に応じて自動選択。BAT_THEME を固定すると delta の自動判定も効かない)
if command -v bat > /dev/null; then
  export BAT_THEME_LIGHT=OneHalfLight
  export BAT_THEME_DARK=OneHalfDark
fi

# fzf
export FZF_COMPLETION_TRIGGER='~~'   # 既定の ** ではなく ~~ を使う
export FZF_COMPLETION_OPTS='+c -x'
# 候補列挙に find ではなく fd を使う
if command -v fd > /dev/null; then
  _fzf_compgen_path() {
    fd --hidden --follow --exclude .git . "$1"
  }
  _fzf_compgen_dir() {
    fd --type d --hidden --follow --exclude .git . "$1"
  }
fi
# fzf シェル統合 (fzf >= 0.48)
if command -v fzf > /dev/null; then
  eval "$(fzf --zsh)"
fi

# atuin: 暗号化シェル履歴で Ctrl-R を置換 (↑ は substring-search に残すため
# --disable-up-arrow、Ctrl-R 上書きのため fzf より後に init)
if command -v atuin > /dev/null; then
  eval "$(atuin init zsh --disable-up-arrow)"
fi
