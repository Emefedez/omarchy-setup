# shellcheck shell=bash
# Google Drive folders through rclone: ~/gdrive/<name> for every remote called drive_<name> in
# ~/.config/rclone/rclone.conf. The remote tokens are credentials: they come
# from the private omarchy-secrets repo (files/.config/rclone/rclone.conf, restored by `credentials`;
# save them there with capture.sh secrets) and, after a reset, from ~/pre-reset-*/ if they are still there.
register gdrive Desktop "Google Drive folders (rclone mounts in ~/gdrive)" true true

run_gdrive() {
  local conf=$HOME/.config/rclone/rclone.conf old remote name
  install_packages rclone fuse3
  if [[ ! -r $conf ]]; then
    old=$(ls -d "$HOME"/pre-reset-*/.config/rclone/rclone.conf 2>/dev/null | sort | tail -1 || true)
    if [[ -n $old ]]; then
      mkdir -p "$(dirname "$conf")"
      install -m600 "$old" "$conf" && info "rclone config restored from ${old/#$HOME/\~}"
    fi
  fi
  [[ -r $conf ]] || { warn "no rclone config: run 'setup.sh credentials' (secrets repo) or 'rclone config' (remotes drive_<name>)"; return 0; }
  mkdir -p "$HOME/.config/systemd/user"
  install -Dm644 "$SETUP_DIR/home/.config/systemd/user/gdrive@.service" "$HOME/.config/systemd/user/gdrive@.service"
  systemctl --user daemon-reload
  while read -r remote; do
    name=${remote#drive_}; name=${name%:}
    [[ $remote == drive_* ]] || continue
    systemctl --user enable --now "gdrive@$name.service" || warn "gdrive@$name did not start"
    info "~/gdrive/$name"
  done < <(rclone listremotes)
}
