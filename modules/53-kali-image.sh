# shellcheck shell=bash
register kali-image Tools "Build the disposable Kali Docker image used by the docker dropdown (large download)" false true

run_kali_image() {
  local share=$HOME/.local/share/kali-terminal arch
  [[ -d $share ]] || { warn "install the 'plugins' module first"; return 1; }
  [[ $ARCH == aarch64 ]] && arch=arm64 || arch=amd64
  sudo systemctl start docker.service
  sudo docker build --platform "linux/$arch" -t "kali-terminal:$arch" "$share"
  # Host-side lookup table for "command not found → run it in Kali".
  sudo docker run --rm --platform "linux/$arch" "kali-terminal:$arch" python3 /usr/local/lib/kali-terminal/export-commands.py \
    >"$share/commands.json"
}
