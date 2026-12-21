# Sourced by setup.sh
checkout() {
  local dir=$HOME/Work/$1
  mkdir -p "$HOME/Work"
  [[ -d $dir/.git ]] || gh repo clone "Emefedez/$1" "$dir"
  [[ $(git -C "$dir" remote get-url origin) =~ ^(https://|git@)github\.com[:/]Emefedez/$1(\.git)?$ ]] || return 1
}
notecomplete() (
  set -e
  sudo dnf install fuse-libs
  tmp=$(mktemp -d)
  trap 'rm -rf -- "$tmp"' EXIT
  cd "$tmp"
  gh release download -R Emefedez/NoteComplete -p '*-linux-x86_64.AppImage' -p SHA256SUMS.txt
  files=(*-linux-x86_64.AppImage)
  [[ ${#files[@]} == 1 && -f ${files[0]} ]]
  awk -v file="${files[0]}" '$2==file || $2=="./"file' SHA256SUMS.txt | sha256sum --check --strict -
  app=$HOME/.local/share/notecomplete/NoteComplete.AppImage
  install -Dm755 "${files[0]}" "$app.new"
  [[ ! -f $app ]] || cp -p "$app" "$app.previous"
  mv -f "$app.new" "$app"
  mkdir -p "$HOME/.local/share/applications"
  for mode in notecomplete notecomplete-euro-office; do
    title=NoteComplete
    flag=
    if [[ $mode == *office ]]; then title='NoteComplete Euro Office'; flag=--euro-office; fi
    printf '[Desktop Entry]\nType=Application\nName=%s\nExec=env ELECTRON_OZONE_PLATFORM_HINT=auto "%s" %s %%U\nCategories=Office;\n' "$title" "$app" "$flag" >"$mode.desktop"
    deploy "$mode.desktop" "../.local/share/applications/$mode.desktop"
  done
)
sender() (
  set -e
  sudo dnf install rust cargo clang pkgconf-pkg-config nasm ffmpeg-free-devel pipewire-devel
  tmp=$(mktemp -d)
  trap 'rm -rf -- "$tmp"' EXIT
  git clone --depth 1 --branch v1.33.0 https://github.com/peetzweg/opendisplay.git "$tmp"
  cd "$tmp"
  [[ $(git rev-parse HEAD) == 93463c2b3c469841d0d279e94269e009f3d60617 ]]
  git apply "$HOME/Work/opendisplay-gui/patches/od-sender-v1.33.0-pencil-hover-and-drift.patch"
  cd linux
  CARGO_TARGET_DIR="$tmp/target" cargo build --locked --release -p od-sender
  install -Dm755 "$tmp/target/release/od-sender" "$HOME/.local/bin/od-sender"
)
