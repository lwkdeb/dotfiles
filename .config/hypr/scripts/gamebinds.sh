#!/usr/bin/env bash
set -u

APP_REGEX='^(godot|godot_engine|minecraft.*|org\.prismlauncher.*|com-atlauncher.*)$'

BINDS=(
  'mouse:275|hl.dsp.focus({ workspace = "e-1" })'
  'mouse:276|hl.dsp.focus({ workspace = "e+1" })'
)

SOCK="${XDG_RUNTIME_DIR:-/run/user/$UID}/hypr/${HYPRLAND_INSTANCE_SIGNATURE:-}/.socket2.sock"
[ -S "$SOCK" ] || { echo "Hyprland event socket not found: $SOCK" >&2; exit 1; }
command -v socat >/dev/null || { echo "socat is required (pacman -S socat)" >&2; exit 1; }

disabled=0

lua() {
  local out
  out=$(hyprctl eval "$1" 2>&1)
  [ "$out" = "ok" ] || echo "eval failed: $1 -> $out" >&2
}

disable_binds() {
  local b
  for b in "${BINDS[@]}"; do lua "hl.unbind('${b%%|*}')"; done
  disabled=1
}

enable_binds() {
  local b
  for b in "${BINDS[@]}"; do
    lua "hl.unbind('${b%%|*}')"
    lua "hl.bind('${b%%|*}', ${b#*|})"
  done
  disabled=0
}

cls=$(hyprctl activewindow -j 2>/dev/null | sed -n 's/.*"class": *"\([^"]*\)".*/\1/p' | head -n1)
if [[ -n "$cls" && "${cls,,}" =~ $APP_REGEX ]]; then disable_binds; fi

# restore bind when script is stopped
trap '[ "$disabled" -eq 1 ] && enable_binds' EXIT INT TERM

socat -u "UNIX-CONNECT:$SOCK" - | while IFS= read -r line; do
  case "$line" in
    activewindow\>\>*)
      payload=${line#activewindow>>}
      class=${payload%%,*}
      if [[ "${class,,}" =~ $APP_REGEX ]]; then
        [ "$disabled" -eq 0 ] && disable_binds
      else
        [ "$disabled" -eq 1 ] && enable_binds
      fi
      ;;
  esac
done
