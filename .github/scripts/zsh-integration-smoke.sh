#!/bin/sh
# Starts zsh the way Termi does (ZDOTDIR pointing at the bundled integration)
# and checks the autosuggestions and fzf features: on, off, and stepping aside
# when the user's own .zshrc already loads them.
#
# Usage: zsh-integration-smoke.sh <path to Termi.app>
set -eu

app=$(cd "$1" && pwd)
res="$app/Contents/Resources/termi"
fzf="$app/Contents/Helpers/fzf"
work=$(mktemp -d)
trap 'rm -r "$work"' EXIT
failed=0

# probe <home> <features>: prints one line of facts from inside the shell,
# after the first prompt (Termi's integration loads in the first precmd).
probe() {
  printf '%s\n' \
    'print -r -- "@@ AS=$+functions[_zsh_autosuggest_start] PRE=${(j:+:)precmd_functions} TFZF=$+_termi_fzf_bin R=${${(z)$(bindkey "^R")}[2]} T=${${(z)$(bindkey "^T")}[2]} C=${${(z)$(bindkey "\ec")}[2]} @@"' \
    'exit' |
    env -i HOME="$1" PATH=/usr/bin:/bin TERM=xterm-256color \
      ZDOTDIR="$res/shell-integration/zsh" TERMI_ZSH_ZDOTDIR="$1" \
      TERMI_RESOURCES_DIR="$res" TERMI_SHELL_FEATURES="$2" \
      zsh -i 2>/dev/null | tr -d '\033\007' | sed -n 's/.*@@ \(.*\) @@.*/\1/p'
}

# expect <name> <facts> <pattern>...: every pattern must appear in facts.
expect() {
  name=$1 facts=$2
  shift 2
  for want in "$@"; do
    case " $facts " in
      *" $want "*) ;;
      *) echo "FAIL $name: want $want, got: $facts"; failed=1; return ;;
    esac
  done
  echo "ok   $name: $facts"
}

on="autosuggestions,cursor:blink,fzf,path,title"
off="cursor:blink,path,title"

mkdir -p "$work/empty"
expect "features on" "$(probe "$work/empty" "$on")" \
  AS=1 TFZF=1 R=fzf-history-widget T=fzf-file-widget C=fzf-cd-widget
expect "features off" "$(probe "$work/empty" "$off")" \
  AS=0 TFZF=0 R=history-incremental-search-backward
expect "only fzf off" "$(probe "$work/empty" "autosuggestions,path")" \
  AS=1 TFZF=0 R=history-incremental-search-backward
expect "only autosuggestions off" "$(probe "$work/empty" "fzf,path")" \
  AS=0 TFZF=1 R=fzf-history-widget

# The user's .zshrc loads both itself: Termi's copies stay out.
mkdir -p "$work/own"
cat > "$work/own/.zshrc" <<RC
source "$res/shell-integration/zsh/zsh-autosuggestions/zsh-autosuggestions.zsh"
source <("$fzf" --zsh)
RC
expect "own setup" "$(probe "$work/own" "$on")" \
  AS=1 TFZF=0 R=fzf-history-widget PRE=_zsh_autosuggest_start+_termi_precmd

# Ctrl+R bound to another history tool: fzf steps aside.
mkdir -p "$work/other"
echo 'my-history() { :; }; zle -N my-history; bindkey "^R" my-history' > "$work/other/.zshrc"
expect "other Ctrl+R" "$(probe "$work/other" "$on")" AS=1 TFZF=0 R=my-history

exit $failed
