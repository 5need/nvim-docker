SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

export MYUID="$(id -u)"
export MYGID="$(id -g)"
export MYPWD="$PWD"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$MYUID}"
export WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-wayland-1}"
export HOST_HOME="$HOME"

sudo chown -R "$(id -un):$(id -gn)" "$SCRIPT_DIR"

"$SCRIPT_DIR/clipboard-bridge.sh" &
CLIPBOARD_BRIDGE_PID=$!
trap 'kill "$CLIPBOARD_BRIDGE_PID" 2>/dev/null' EXIT

docker compose \
  -f "$SCRIPT_DIR/docker-compose.yaml" \
  run --rm -T nvim "$@"
