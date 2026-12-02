export MYUID="$(id -u)"
export MYGID="$(id -g)"
export MYPWD="$PWD"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$MYUID}"
export WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-wayland-1}"

sudo chown -R "$(id -un):$(id -gn)" /home/mccullen/p/nvim-docker

/home/mccullen/p/nvim-docker/clipboard-bridge.sh &
CLIPBOARD_BRIDGE_PID=$!
trap 'kill "$CLIPBOARD_BRIDGE_PID" 2>/dev/null' EXIT

docker compose \
  -f /home/mccullen/p/nvim-docker/docker-compose.yaml \
  run --rm -T nvim "$@"
