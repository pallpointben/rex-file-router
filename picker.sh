#!/bin/zsh
setopt extendedglob
# Usage: picker.sh FILE [LINE]
f="$1"; line="$2"
bat=${commands[bat]:-/opt/homebrew/bin/bat}
[[ -x $bat ]] || bat=/usr/local/bin/bat
target="$f${line:+:$line}"
tilde="~"

# Each editor is a key, a label, and a command evaluated with $f, $line, and
# $target (file:line) set. A config file replaces the detected defaults.
typeset -a editors
config=${XDG_CONFIG_HOME:-$HOME/.config}/rex-file-router/editors.zsh
if [[ -r $config ]]; then
  source "$config"
else
  add_app() { [[ -x $3 ]] && editors+=($1 $2 "${(q)3} ${4}") }
  add_app s "Sublime Text" "/Applications/Sublime Text.app/Contents/SharedSupport/bin/subl" '"$target"'
  add_app v "VS Code" "/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" '-g "$target"'
  add_app c "Cursor" "/Applications/Cursor.app/Contents/Resources/app/bin/cursor" '-g "$target"'
  add_app z "Zed" "/Applications/Zed.app/Contents/MacOS/cli" '"$target"'
  [[ -n $EDITOR ]] && editors+=(e "${${(z)EDITOR}[1]:t}" 'cleanup; exec ${=EDITOR} ${line:+"+$line"} "$f"')
fi

keys=""
for k label cmd in $editors; do keys+=$'\e[1m['"$k"$']\e[0m '"$label  "; done
keys+=$'\e[1m[o]\e[0m Default app  \e[1m[f]\e[0m Finder  \e[1m[esc]\e[0m Close'

is_text=false
[[ -f $f ]] && file --mime-encoding -b "$f" | grep -qv binary && is_text=true

typeset -a body hl
[[ -n $line ]] && hl=(--highlight-line $line)
top=1

load() {
  cols=$(tput cols); rows=$(tput lines)
  height=$((rows - 4))
  if [[ ! -e $f ]]; then
    body=($'\e[31mFile not found\e[0m')
  elif [[ -d $f ]]; then
    body=("${(@f)$(ls -la "$f")}")
  elif $is_text; then
    if [[ -x $bat ]]; then
      body=("${(@f)$("$bat" --color=always --paging=never --decorations=always --wrap=character --style=numbers,changes \
        --terminal-width $(( cols - 1 )) $hl "$f")}")
    else
      body=("${(@f)$(awk '{ printf "%5d %s\n", NR, $0 }' "$f")}")
    fi
  else
    body=("$(file -b "$f")" "$(ls -lh "$f" | awk '{print $5}')")
  fi
}

clamp() {
  local max=$(( ${#body} - height + 1 ))
  (( max < 1 )) && max=1
  (( top > max )) && top=$max
  (( top < 1 )) && top=1
}

draw() {
  clamp
  local shown=${f/#$HOME/$tilde}
  (( ${#shown} > cols )) && shown="…${shown: -$(( cols - 1 ))}"
  local out=$'\e[H\e[1m'"${f:t}"$'\e[0m'"${line:+:$line}"$'\e[K\n\e[2m'"$shown"$'\e[0m\e[K\n'
  local i
  for (( i = top; i < top + height; i++ )); do
    out+="${body[i]}"$'\e[0m\e[K\n'
  done
  local pos=""
  (( ${#body} > height )) && pos="  "$'\e[2m'"$(( (top + height - 1) * 100 / ${#body} > 100 ? 100 : (top + height - 1) * 100 / ${#body} ))%"$'\e[0m'
  out+=$'\e[K\n'"$keys$pos"$'\e[K'
  print -rn -- "$out"
}

# Runs the editor bound to a key and exits; returns 1 if no editor has the key.
act() {
  local k label cmd
  for k label cmd in $editors; do
    [[ $k == $1 ]] && { eval "$cmd"; exit 0 }
  done
  [[ $1 == o ]] && { open "$f"; exit 0 }
  [[ $1 == f ]] && { open -R "$f"; exit 0 }
  return 1
}

TRAPWINCH() { load; draw }
cleanup() { print -n $'\e[?1006l\e[?1000l\e[?25h\e[?1049l' }
trap cleanup EXIT
print -n $'\e[?1049h\e[?25l\e[?1000h\e[?1006h\e[2J'

load
# Wrapped lines shift indexes, so locate the linked line by its number.
if [[ -n $line ]]; then
  local_idx=$line
  for (( i = 1; i <= ${#body}; i++ )); do
    if [[ ${body[i]//$'\e'\[[0-9;]#m/} == [^0-9]#${line}[[:space:]]* ]]; then local_idx=$i; break; fi
  done
  top=$(( local_idx - height / 3 ))
fi
draw

while true; do
  # Poll for resizes too: a pane created in a hidden tab starts small, and
  # SIGWINCH doesn't always arrive while read is waiting.
  if ! read -rsk1 -t 0.3 key; then
    [[ -t 0 ]] || exit 0
    if [[ $(tput cols)x$(tput lines) != ${cols}x${rows} ]]; then load; draw; fi
    continue
  fi
  [[ $key != $'\e' ]] && act "$key"
  case $key in
    q) exit 0 ;;
    j) (( top++ )) ;;
    k) (( top-- )) ;;
    ' ') (( top += height - 2 )) ;;
    b) (( top -= height - 2 )) ;;
    g) top=1 ;;
    G) top=${#body} ;;
    $'\e')
      if ! read -rsk1 -t 0.05 k2; then exit 0; fi
      [[ $k2 == '[' ]] || continue
      seq=""
      while read -rsk1 -t 0.05 c; do
        seq+=$c
        [[ $c == [A-Za-z~] ]] && break
      done
      case $seq in
        '<64;'*M) (( top -= 3 )) ;;
        '<65;'*M) (( top += 3 )) ;;
        A) (( top-- )) ;;
        B) (( top++ )) ;;
        5~) (( top -= height - 2 )) ;;
        6~) (( top += height - 2 )) ;;
        H) top=1 ;;
        F) top=${#body} ;;
      esac ;;
  esac
  draw
done
