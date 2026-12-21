# shellcheck shell=bash
# Apps I installed myself (apps.txt). Pick them in the menu (Apps); the choice is stored as
# APPS=id,id in the choices file. Without a choice, the entries marked "on" for this
# architecture are installed.
register apps Tools "My apps: R Commander, NoteComplete, AI CLIs, T3/T1 Code, Claude Desktop, Flatpaks, STM32, ... (pick in Apps)" true true

# Prints "id|name|arch|method|spec|default" for apps that exist on this architecture.
apps_catalog() {
  grep -vE '^\s*(#|$)' "$SETUP_DIR/manifests/apps.txt" | sed -E 's/[[:space:]]*\|[[:space:]]*/|/g; s/[[:space:]]+$//' |
    awk -F'|' -v arch="$ARCH" '$3 == "any" || $3 == arch'
}

apps_selected() {
  local chosen
  chosen=$(choice APPS)
  if [[ -n $chosen ]]; then tr ',' '\n' <<<"$chosen"; else apps_catalog | awk -F'|' '$6 == "on" { print $1 }'; fi
}

run_apps() {
  local id name arch method spec def failed=()
  local selected
  selected=$(apps_selected)
  while IFS='|' read -r id name arch method spec def; do
    grep -qxF "$id" <<<"$selected" || continue
    info "app: $name"
    case $method in
      pkg) install_packages $spec ;;
      flatpak)
        have flatpak || install_packages flatpak
        flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
        flatpak install --user -y --noninteractive flathub "$spec" >/dev/null || failed+=("$id") ;;
      omarchy)
        if have "$spec"; then yes | "$spec" >/dev/null 2>&1 || failed+=("$id"); else warn "$spec not available"; failed+=("$id"); fi ;;
      fn) "$spec" || failed+=("$id") ;;
    esac
  done < <(apps_catalog)
  ((${#failed[@]} == 0)) || warn "apps that did not install: ${failed[*]}"
  update-desktop-database "$HOME/.local/share/applications" >/dev/null 2>&1 || true
  return 0
}

install_desktop_entry() { # install_desktop_entry FILE-IN-apps/desktop
  local src=$SETUP_DIR/apps/desktop/$1 dest=$HOME/.local/share/applications/$1
  [[ -e $src ]] || return 0
  mkdir -p "$(dirname "$dest")"
  backup "$dest"
  sed "s#\\\$HOME#$HOME#g" "$src" >"$dest"
}

app_r_commander() {
  install_packages r tk tktable gcc-fortran
  local lib
  lib=$(Rscript -e 'cat(Sys.getenv("R_LIBS_USER"))')
  mkdir -p "$lib"
  # The packages from my Mac's library (r-packages.txt) so every R Commander menu works the same.
  local list=$SETUP_DIR/manifests/r-packages.txt
  Rscript - "$lib" "$list" <<'RS'
args <- commandArgs(trailingOnly = TRUE)
lib <- args[1]; list <- args[2]
want <- c("Rcmdr", "RcmdrMisc", "RcmdrPlugin.TeachStat", "languageserver")
if (file.exists(list)) want <- union(want, readLines(list))
miss <- setdiff(want, rownames(installed.packages()))
avail <- rownames(available.packages(repos = "https://cloud.r-project.org"))
skip <- setdiff(miss, avail)
if (length(skip)) message("not on CRAN (skipped): ", paste(skip, collapse = ", "))
miss <- intersect(miss, avail)
if (length(miss)) install.packages(miss, lib = lib, repos = "https://cloud.r-project.org", Ncpus = parallel::detectCores())
still <- setdiff(c("Rcmdr", "RcmdrPlugin.TeachStat"), rownames(installed.packages()))
if (length(still)) stop("R Commander packages missing: ", paste(still, collapse = ", "))
RS
  install_desktop_entry rcommander.desktop
}

app_notecomplete() {
  local dest=$HOME/.local/share/notecomplete/NoteComplete.AppImage
  [[ -x $dest ]] && { info "NoteComplete already installed"; return 0; }
  if [[ $ARCH != x86_64 ]]; then
    warn "NoteComplete's CI only builds an x86_64 AppImage; build it from noteful-re on this machine (npm run dist --prefix apps/desktop)"
    return 1
  fi
  install_packages fuse2
  github_ready || { warn "NoteComplete needs the GitHub login (private CI artifacts)"; return 1; }
  local run tmp
  run=$(gh run list -R "$GITHUB_OWNER/noteful-re" --workflow desktop.yml --status success --limit 1 --json databaseId -q '.[0].databaseId')
  [[ -n $run ]] || { warn "no successful desktop build of noteful-re yet (run the desktop workflow on GitHub)"; return 1; }
  tmp=$(mktemp -d)
  gh run download "$run" -R "$GITHUB_OWNER/noteful-re" -D "$tmp" >/dev/null
  local image
  image=$(find "$tmp" -name '*.AppImage' | head -1)
  [[ -n $image ]] || { rm -rf "$tmp"; warn "the desktop build has no AppImage artifact"; return 1; }
  mkdir -p "$(dirname "$dest")"
  install -m755 "$image" "$dest"
  rm -rf "$tmp"
  install_desktop_entry notecomplete.desktop
}

app_ai_clis() {
  have mise || install_packages mise
  mkdir -p "$HOME/.config/mise"
  [[ -e $HOME/.config/mise/config.toml ]] || cp "$SETUP_DIR/home/.config/mise/config.toml" "$HOME/.config/mise/config.toml"
  MISE_MINIMUM_RELEASE_AGE=0 mise install -y || warn "some mise tools did not install"
  # Same stubs Omarchy creates: `claude` etc. resolve through mise without `mise activate`.
  local tool cmd
  for tool in claude codex copilot crush gh opencode antigravity-cli; do
    cmd=$tool
    [[ $tool == antigravity-cli ]] && cmd=agy
    [[ -e $HOME/.local/bin/$cmd ]] && continue
    backup "$HOME/.local/bin/$cmd"
    printf '#!/bin/bash\nexport MISE_MINIMUM_RELEASE_AGE=0\nmise use -g --quiet "%s" || exit 1\nexec mise x "%s" -- "%s" "$@"\n' \
      "$tool" "$tool" "$cmd" >"$HOME/.local/bin/$cmd"
    chmod +x "$HOME/.local/bin/$cmd"
  done
}

app_t1code() {
  local repo
  repo=$(ensure_repo t1code) || return 1
  have bun || install_packages bun-bin
  (cd "$repo" && bun install >/dev/null && cd apps/tui && bun run build >/dev/null) || { warn "t1code build failed"; return 1; }
  local bin
  for bin in t1 t1code; do
    backup "$HOME/.local/bin/$bin"
    printf '#!/bin/sh\nexec /usr/bin/python3 %s/scripts/t1-t3.py "$@"\n' "$repo" >"$HOME/.local/bin/$bin"
    chmod +x "$HOME/.local/bin/$bin"
  done
  install_desktop_entry "T1 Code.desktop"
  mkdir -p "$HOME/.local/share/icons/hicolor/256x256/apps"
  cp -n "$SETUP_DIR/apps/icons/t1-code.png" "$HOME/.local/share/icons/hicolor/256x256/apps/" 2>/dev/null || true
  # T3 backend used by T1 Code (and lmdeck launch t3).
  if [[ -e $repo/scripts/t3-backend.py ]]; then
    local unit=$HOME/.config/systemd/user/t3code-backend.service
    mkdir -p "$(dirname "$unit")"
    backup "$unit"
    cat >"$unit" <<EOF
[Unit]
Description=T3 Code backend for T1 Code

[Service]
ExecStart=/usr/bin/python3 $repo/scripts/t3-backend.py
Environment=PATH=$HOME/.local/share/mise/installs/node/latest/bin:$HOME/.local/share/mise/shims:$HOME/.local/bin:$HOME/.cache/.bun/bin:/usr/local/bin:/usr/bin:/bin
Restart=on-failure

[Install]
WantedBy=default.target
EOF
    systemctl --user daemon-reload
    systemctl --user enable t3code-backend.service >/dev/null 2>&1 || true
  fi
}

app_acii_simulador() {
  install_packages renode-bin
  local dest=$HOME/Downloads/ACII_Simulador
  if [[ ! -d $dest/.git ]]; then
    [[ -e $dest ]] && { backup "$dest"; rm -rf "$dest"; }
    mkdir -p "$HOME/Downloads"
    if github_ready; then gh repo clone "$GITHUB_OWNER/acii-simulador" "$dest" -- -q; else
      git clone -q "https://github.com/$GITHUB_OWNER/acii-simulador.git" "$dest"; fi || return 1
  fi
  chmod +x "$dest"/Panel_py/*.sh 2>/dev/null || true
  mkdir -p "$HOME/.local/share/applications"
  backup "$HOME/.local/share/applications/acii-simulador.desktop"
  sed "s#\\\$HOME#$HOME#g" "$dest/acii-simulador.desktop" >"$HOME/.local/share/applications/acii-simulador.desktop"
}

app_struction() {
  local repo
  repo=$(ensure_repo Struction) || return 1
  have cargo || { install_packages rustup && rustup default stable; }
  cargo install --path "$repo/crates/$(ls "$repo/crates" | grep -m1 -i lang || echo struction-language)" --locked ||
    cargo install --path "$repo" --locked
}
