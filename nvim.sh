SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

win_name_before=$(tmux display-message -p '#W')

tmux rename-window "nvim"
tmux setw automatic-rename off

export MYUID="$(id -u)"
export MYGID="$(id -g)"
export MYPWD="$PWD"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$MYUID}"
export WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-wayland-1}"
export HOST_HOME="$HOME"

# Only hand the tmux socket to the container when we're inside tmux ($TMUX is
# "socket,pid,index"). Otherwise docker would create /tmp/tmux-1000/default as a
# root-owned directory and tmux could never start again.
TMUX_SOCK=""
if [ -n "$TMUX" ] && [ -S "${TMUX%%,*}" ]; then
  TMUX_SOCK="${TMUX%%,*}"
fi
export TMUX_SOCK

sudo chown -R "$(id -un):$(id -gn)" "$SCRIPT_DIR"

"$SCRIPT_DIR/clipboard-bridge.sh" &
CLIPBOARD_BRIDGE_PID=$!
trap 'kill "$CLIPBOARD_BRIDGE_PID" 2>/dev/null' EXIT

args=()
for a in "$@"; do
  if [ "$a" = "--lg" ]; then
    args+=(-c LazyGit)
  else
    args+=("$a")
  fi
done

docker compose \
  -f "$SCRIPT_DIR/docker-compose.yaml" \
  run --rm nvim "${args[@]}"

tmux setw automatic-rename on
tmux rename-window "$win_name_before"
