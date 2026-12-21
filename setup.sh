#!/usr/bin/env bash
# omarchy-setup — set up a fresh Arch (or Omarchy) machine with my tools and configs.
#
#   ./setup.sh                     interactive menu: pick components, keyboard, hotkeys,
#                                  credentials; review; install; health check; undo
#   ./setup.sh --yes               install the recommended components without asking
#   ./setup.sh dotfiles plugins    run only these components
#   ./setup.sh --skip lmdeck       recommended components minus some (with --yes)
#   ./setup.sh --list              components, recommendation and availability here
#   ./setup.sh --dry-run           show the plan only
#   ./setup.sh --check             health check only
#   ./setup.sh --undo [RUN]        restore the files a previous run replaced (newest by default)
#   ./setup.sh update              pull this repo and the tool repos, then open the menu
#   (also on PATH as `omarchy-setup`, and: curl -fsSL <bootstrap gist> | bash)
#
# Recommendations come from the hardware: Apple Silicon vs x86_64, page size (muvm),
# ThinkPad (fan/throttling/battery), GPU + RAM (lmdeck). Every component is idempotent,
# backs up what it replaces (~/.local/state/omarchy-setup/backup-*) and can be re-run.
set -euo pipefail

SETUP_DIR="$(cd -- "$(dirname -- "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
export SETUP_DIR
if [[ -r /etc/os-release ]] && (source /etc/os-release; [[ $ID == fedora ]]); then
  exec bash "$SETUP_DIR/fedora/setup.sh" "$@"
fi
if [[ ${1:-} == windows-wpkg ]]; then
  shift
  exec bash "$SETUP_DIR/windows/wpkg.sh" "$@"
fi
if [[ -r /proc/version ]] && grep -qi microsoft /proc/version && [[ ${1:-} == "" || ${1:-} == guided || ${1:-} == windows ]]; then
  echo "Detected WSL. Run the Windows LTSC + GlazeWM setup from PowerShell:"
  echo "  .\\windows\\setup.ps1 guided"
  echo "Or use the unified winget -> WSL package manager here:"
  echo "  ./windows/wpkg.sh install <pkg...>"
  exit 0
fi
# shellcheck source=lib/common.sh
source "$SETUP_DIR/lib/common.sh"

# ---------------------------------------------------------------------------
# Component registry. Each modules/*.sh calls:
#   register ID GROUP "Title" RECOMMENDED-TEST AVAILABLE-TEST
# and defines run_ID. Both tests are shell conditions evaluated after detect().
# ---------------------------------------------------------------------------
declare -a MODULES=()
declare -A TITLE=() DEFAULT=() AVAILABLE=() FILE=() GROUP=()
register() {
  MODULES+=("$1")
  FILE[$1]=${BASH_SOURCE[1]}
  GROUP[$1]=$2
  TITLE[$1]=$3
  DEFAULT[$1]=${4:-true}
  AVAILABLE[$1]=${5:-true}
}
is_available() { eval "${AVAILABLE[$1]}"; }
is_default() { eval "${DEFAULT[$1]}"; }
load_modules() {
  local file
  for file in "$SETUP_DIR"/modules/*.sh; do
    # shellcheck source=/dev/null
    source "$file"
  done
}
GROUP_ORDER=(Base Desktop Tools Hardware "Asahi / ARM")

usage() { sed -n '2,19p' "$SETUP_DIR/setup.sh" | sed 's/^# \{0,1\}//'; }

list_modules() {
  local id
  printf '%-18s %-12s %-12s %-10s %s\n' COMPONENT GROUP RECOMMENDED AVAILABLE DESCRIPTION
  for id in "${MODULES[@]}"; do
    printf '%-18s %-12s %-12s %-10s %s\n' "$id" "${GROUP[$id]}" "$(is_default "$id" && echo yes || echo no)" \
      "$(is_available "$id" && echo yes || echo no)" "${TITLE[$id]}"
  done
}

recommended() {
  local id
  for id in "${MODULES[@]}"; do
    is_available "$id" && is_default "$id" && [[ " ${SKIP[*]} " != *" $id "* ]] && printf '%s\n' "$id"
  done
  return 0
}

# Current selection: saved in the choices file (SELECTED=a,b,c), else the recommendation.
declare -a SELECTED=()
load_selection() {
  local saved id
  local -a saved_ids=()
  saved=$(choice SELECTED)
  SELECTED=()
  if [[ -n $saved ]]; then
    IFS=, read -r -a saved_ids <<<"$saved"
    for id in "${saved_ids[@]}"; do
      [[ -n ${TITLE[$id]:-} ]] && is_available "$id" && SELECTED+=("$id")
    done
  else
    mapfile -t SELECTED < <(recommended)
  fi
}
save_selection() { set_choice SELECTED "$(IFS=,; printf '%s' "${SELECTED[*]}")"; }
is_selected() { [[ " ${SELECTED[*]} " == *" $1 "* ]]; }
unselect() {
  local -a keep=()
  local id
  for id in "${SELECTED[@]}"; do [[ $id == "$1" ]] || keep+=("$id"); done
  SELECTED=("${keep[@]}")
}

# ---------------------------------------------------------------------------
# Interactive menu (gum). Esc in any submenu keeps the previous choice.
# ---------------------------------------------------------------------------
KEYBOARD_LABELS=(
  "es|Spanish (standard) on every keyboard"
  "es_apple_builtin|Spanish Apple ISO on the built-in Apple keyboard; Spanish on others"
  "es_apple_all|Spanish Apple ISO on every keyboard (Apple keyboard on a PC)"
)
keyboard_mode() { local m; m=$(choice KEYBOARD); printf '%s' "${m:-$(keyboard_default)}"; }
keyboard_label() {
  local entry
  for entry in "${KEYBOARD_LABELS[@]}"; do [[ ${entry%%|*} == "$1" ]] && { printf '%s' "${entry#*|}"; return; }; done
  printf '%s' "$1"
}

# Colors: Omarchy-ish blue headers, green [x], dim [ ], yellow cursor.
export GUM_CHOOSE_HEADER_FOREGROUND=4 GUM_CHOOSE_CURSOR_FOREGROUND=3 GUM_CHOOSE_SELECTED_FOREGROUND=2 \
  GUM_CHOOSE_ITEM_FOREGROUND=7 GUM_CONFIRM_PROMPT_FOREGROUND=4 GUM_CONFIRM_SELECTED_BACKGROUND=4 \
  GUM_INPUT_PROMPT_FOREGROUND=4 GUM_INPUT_CURSOR_FOREGROUND=3
CHECKLIST_STYLE=(--cursor-prefix "[ ] " --selected-prefix "[x] " --unselected-prefix "[ ] " --cursor.foreground 3
  --selected.foreground 2 --selected.background "" --item.foreground 7 --header.foreground 4)

title_box() {
  clear
  gum style --border rounded --border-foreground 4 --padding "0 2" --margin "0 0 1 0" \
    "$(gum style --bold 'omarchy-setup')" "$(hardware_summary)" \
    "$(gum style --faint '↑↓ move · Enter choose · Esc back · in checklists: Space toggles, a all, n none')"
}

# Shorten text to fit the terminal (titles are long; wrapped rows are hard to scan).
fit() { # fit WIDTH TEXT
  local w=$1 s=$2
  ((w < 10)) && w=10
  ((${#s} > w)) && s="${s:0:w-1}…"
  printf '%s' "$s"
}
term_cols() { tput cols 2>/dev/null || echo 120; }

# "[Group]     id                 Title" (commas removed: gum splits --selected on them)
component_label() {
  local id=$1 star=""
  is_default "$id" && star=" ★"
  printf '%-14s %-18s %s%s' "[${GROUP[$id]}]" "$id" "$(fit $(($(term_cols) - 44)) "${TITLE[$id]//,/;}")" "$star"
}
label_id() { sed -E 's/^\[[^]]*\][[:space:]]+([^[:space:]]+).*/\1/'; }

# Multi-select screens use lib/checklist.py (Space toggles); everything else is gum.
checklist() { "$SETUP_DIR/lib/checklist.py" --header "$1"; }

menu_components() {
  local id group star picked
  picked=$(for group in "${GROUP_ORDER[@]}"; do
    for id in "${MODULES[@]}"; do
      [[ ${GROUP[$id]} == "$group" ]] && is_available "$id" || continue
      star=""; is_default "$id" && star=" ★"
      printf '%s\t%-18s %s%s\t%d\t%s\n' "$id" "$id" "$(fit $(($(term_cols) - 30)) "${TITLE[$id]}")" "$star" \
        "$(is_selected "$id" && echo 1 || echo 0)" "$group"
    done
  done | checklist "Components (★ recommended for this machine)") || return 0
  mapfile -t SELECTED < <(sed '/^$/d' <<<"$picked")
  save_selection
}

menu_keyboard() {
  title_box
  local current entry chosen
  local -a labels=()
  current=$(keyboard_mode)
  for entry in "${KEYBOARD_LABELS[@]}"; do labels+=("${entry#*|}"); done
  chosen=$(gum choose --header "Keyboard layout" --selected="$(keyboard_label "$current")" -- "${labels[@]}") || return 0
  for entry in "${KEYBOARD_LABELS[@]}"; do
    [[ ${entry#*|} == "$chosen" ]] && set_choice KEYBOARD "${entry%%|*}"
  done
  is_selected keyboard || { SELECTED+=(keyboard); save_selection; }
  if [[ $(keyboard_mode) != es ]] && gum confirm "Show the Apple ISO special-keys cheat sheet?"; then
    gum pager <"$SETUP_DIR/home/.local/share/keyboard/es-apple-specials.md"
  fi
}

menu_hotkeys() {
  local action file=$HOTKEYS_LIVE
  while true; do
    title_box
    [[ -e $file ]] || file=$SETUP_DIR/home/.config/hypr/bindings.lua
    gum style --bold "Hotkeys in ${file/#$HOME/\~}"
    { printf 'Status\tKeys\tAction\tNote\n'
      hotkeys_check "$file" | sed 's/^ok\t/✓\t/; s/^warn\t/!\t/; s/^error\t/✗\t/'; } |
      gum table --separator $'\t' --widths 6,32,42,40 --print
    local errors
    errors=$(hotkeys_reload)
    [[ -n $errors ]] && gum style --foreground 1 "Hyprland reports config errors:" "$errors"
    echo
    action=$(gum choose --header "Hotkeys ($(is_selected hotkeys && echo 'installed by setup' || echo 'left out of setup'))" \
      "Edit the current hotkeys" \
      "Install the repo's hotkeys over the current ones" \
      "Save the current hotkeys to the repo" \
      "Restore a backup" \
      "$(is_selected hotkeys && echo 'Leave them out of setup' || echo 'Include them in setup')" \
      "Back") || return 0
    case $action in
      "Edit"*)
        if gum confirm "Back up the current hotkeys first?"; then info "backup: $(hotkeys_backup)"; fi
        mkdir -p "$(dirname "$HOTKEYS_LIVE")"
        [[ -e $HOTKEYS_LIVE ]] || cp "$SETUP_DIR/home/.config/hypr/bindings.lua" "$HOTKEYS_LIVE"
        "${EDITOR:-nvim}" "$HOTKEYS_LIVE" ;;
      "Install"*)
        if gum confirm "Back up the current hotkeys first?"; then info "backup: $(hotkeys_backup)"; fi
        git -C "$SETUP_DIR" pull -q --ff-only 2>/dev/null || true
        install -Dm644 "$SETUP_DIR/home/.config/hypr/bindings.lua" "$HOTKEYS_LIVE" ;;
      "Save"*)
        cp "$HOTKEYS_LIVE" "$SETUP_DIR/home/.config/hypr/bindings.lua"
        if git -C "$SETUP_DIR" diff --quiet -- home/.config/hypr/bindings.lua; then
          gum style "The repo already has these hotkeys."
        elif gum confirm "Commit and push them?"; then
          git -C "$SETUP_DIR" commit -qm "hotkeys: from $(hostname)" -- home/.config/hypr/bindings.lua &&
            { git -C "$SETUP_DIR" push -q && gum style "Saved and pushed." || gum style "Committed; push failed (push later)."; }
        fi
        sleep 1 ;;
      "Restore"*)
        local pick
        pick=$(ls -t "$HOTKEYS_BACKUPS"/bindings-*.lua 2>/dev/null | xargs -r -n1 basename |
          gum choose --header "Restore which backup? (the current file is backed up first)") || continue
        hotkeys_backup >/dev/null
        cp "$HOTKEYS_BACKUPS/$pick" "$HOTKEYS_LIVE" ;;
      "Leave"*) unselect hotkeys; save_selection ;;
      "Include"*) SELECTED+=(hotkeys); save_selection ;;
      Back) return 0 ;;
    esac
  done
}

menu_apps() {
  local id name arch method spec def selected picked
  selected=$(apps_selected)
  picked=$(while IFS='|' read -r id name arch method spec def; do
    printf '%s\t%-16s %s\t%d\t%s\n' "$id" "$id" "$(fit $(($(term_cols) - 26)) "$name")" \
      "$(grep -qxF "$id" <<<"$selected" && echo 1 || echo 0)" \
      "$(case $method in fn) echo "From my repos / custom" ;; pkg) echo "Packages (repos + AUR)" ;;
          flatpak) echo "Flatpak" ;; omarchy) echo "Omarchy installers" ;; *) echo "$method" ;; esac)"
  done < <(apps_catalog | sort -t'|' -k4,4 -s) | checklist "Apps to install") || return 0
  set_choice APPS "$(sed '/^$/d' <<<"$picked" | paste -sd,)"
  is_selected apps || { SELECTED+=(apps); save_selection; }
}

menu_webapps() {
  local name keep picked
  local -a names=()
  keep=$(webapps_keep)
  mapfile -t names < <(omarchy_webapps)
  ((${#names[@]})) || { title_box; gum style "Omarchy is not installed yet; its web apps can be picked afterwards."; sleep 2; return 0; }
  picked=$(for name in "${names[@]}"; do
    printf '%s\t%s\t%d\tOmarchy web apps (mine: CyberChef, EasyEDA, Instagram, Keychron are always restored)\n' \
      "$name" "$name" "$(grep -qxF "$name" <<<"$keep" && echo 1 || echo 0)"
  done | checklist "Omarchy web apps to keep — the rest are removed") || return 0
  set_choice WEBAPPS_KEEP "$(sed '/^$/d' <<<"$picked" | paste -sd,)"
  is_selected webapps || { SELECTED+=(webapps); save_selection; }
}

menu_omarchy_mode() {
  title_box
  local current chosen
  current=$(choice OMARCHY_MODE)
  current=${current:-minimal}
  chosen=$(gum choose --header "How to install Omarchy (current: $current)" \
    "minimal — Omarchy's desktop and tools without its bundled apps (LibreOffice, Obsidian, Kdenlive, OBS, ...)" \
    "full — everything the Omarchy ISO installs") || return 0
  set_choice OMARCHY_MODE "${chosen%% —*}"
}

menu_credentials() {
  title_box
  gum style "Credentials never go into git. Every prompt can be skipped with Enter;" \
    "skipped ones are listed at the end of an install and here."
  [[ -s $STATE_DIR/skipped-credentials ]] && gum style --foreground 3 "Skipped: $(tr '\n' ' ' <"$STATE_DIR/skipped-credentials")"
  echo
  gum confirm "Enter credentials now?" && { run_component credentials || true; gum input --placeholder "Enter to go back" >/dev/null || true; }
  return 0
}

build_plan() {
  PLAN=()
  local id
  for id in "${MODULES[@]}"; do
    is_selected "$id" && [[ " ${SKIP[*]} " != *" $id "* ]] && PLAN+=("$id")
  done
  # The health check always closes an install.
  [[ " ${PLAN[*]} " == *" check "* ]] || PLAN+=(check)
}

menu_review() {
  build_plan
  title_box
  local id
  gum style --bold "This will run, in order:"
  for id in "${PLAN[@]}"; do printf '  %-18s %s\n' "$id" "$(fit $(($(term_cols) - 23)) "${TITLE[$id]}")"; done
  echo
  is_selected keyboard && echo "  Keyboard: $(keyboard_label "$(keyboard_mode)")"
  gum style --faint "  Replaced files are backed up; 'Undo a previous run' puts them back." ""
  local action
  action=$(gum choose --header "Ready?" "Install now" "Back to the menu") || return 0
  [[ $action == "Install now" ]] || return 0
  run_plan || true
  gum input --placeholder "Enter to return to the menu" >/dev/null || true
}

menu_undo() {
  title_box
  local -a runs=()
  local d
  while IFS= read -r d; do
    runs+=("$(basename "$d")  ($(find "$d" -type f ! -name '*.list' | wc -l) replaced; $(cat "$d"/created*.list 2>/dev/null | sort -u | wc -l) created)")
  done < <(find "$STATE_DIR" -maxdepth 1 -type d -name 'backup-*' ! -name '*.undone' | sort -r)
  ((${#runs[@]})) || { gum style "No previous runs to undo."; sleep 2; return 0; }
  local picked
  picked=$(gum choose --header "Undo which run? Replaced files come back; files it created are removed." -- "${runs[@]}") || return 0
  gum confirm "Undo ${picked%% *}?" || return 0
  undo_run "$STATE_DIR/${picked%% *}"
  gum input --placeholder "Enter to return to the menu" >/dev/null || true
}

main_menu() {
  load_selection
  local pick creds
  while true; do
    title_box
    creds="nothing skipped"
    [[ -s $STATE_DIR/skipped-credentials ]] && creds="skipped: $(tr '\n' ' ' <"$STATE_DIR/skipped-credentials")"
    local -a extra=()
    is_available omarchy && extra+=("Omarchy install   $(m=$(choice OMARCHY_MODE); printf '%s' "${m:-minimal}")")
    pick=$(gum choose --height 16 --header "What next?" -- \
      "Components        ${#SELECTED[@]} selected" \
      "${extra[@]}" \
      "Apps              $(apps_selected | sed '/^$/d' | wc -l) of $(apps_catalog | wc -l)$(is_selected apps || echo ' (left out)')" \
      "Web apps          keep $(webapps_keep | sed '/^$/d' | paste -sd' ')" \
      "Keyboard layout   $(keyboard_label "$(keyboard_mode)")" \
      "Hotkeys           $(list_hotkeys | wc -l) custom$(is_selected hotkeys || echo ' (left out)')" \
      "Credentials       $creds" \
      "Review & install" \
      "Health check" \
      "Undo a previous run" \
      "Reset to recommended" \
      "Quit") || break
    case $pick in
      Components*) menu_components ;;
      "Omarchy install"*) menu_omarchy_mode ;;
      Apps*) menu_apps ;;
      "Web apps"*) menu_webapps ;;
      Keyboard*) menu_keyboard ;;
      Hotkeys*) menu_hotkeys ;;
      Credentials*) menu_credentials ;;
      Review*) menu_review ;;
      Health*) title_box; run_component check || true; gum input --placeholder "Enter to return" >/dev/null || true ;;
      Undo*) menu_undo ;;
      Reset*) if gum confirm "Forget your choices and use the recommendation for this machine?"; then
          [[ -f $CHOICES ]] && sed -i '/^SELECTED=/d;/^KEYBOARD=/d' "$CHOICES"
          load_selection
        fi ;;
      Quit) break ;;
    esac
  done
}

# ---------------------------------------------------------------------------
# Running components and undo
# ---------------------------------------------------------------------------
# Each component runs in its own bash with errexit, so a failing command fails it
# (errexit would be ignored inside an `if` here).
run_component() {
  bash -euo pipefail -c 'register() { :; }; source "$SETUP_DIR/lib/common.sh"; detect; source "$1"; "run_${2//-/_}"' \
    _ "${FILE[$1]}" "$1"
}

run_plan() {
  local -a ok=() failed=()
  local id
  log "Plan: ${PLAN[*]}"
  if ((DRY_RUN)); then
    for id in "${PLAN[@]}"; do info "$id — ${TITLE[$id]}"; done
    return 0
  fi
  for id in "${PLAN[@]}"; do
    log "${TITLE[$id]}"
    if run_component "$id"; then
      ok+=("$id")
      mark_done "$id"
    else
      failed+=("$id")
      warn "$id failed (see $LOG_FILE); continuing"
    fi
  done
  echo
  log "Done: ${ok[*]:-none}"
  ((${#failed[@]})) && warn "Failed: ${failed[*]} — re-run with: $0 ${failed[*]}"
  [[ -d $BACKUP_DIR ]] && info "Replaced files are in $BACKUP_DIR (undo: $0 --undo)"
  [[ -s $STATE_DIR/skipped-credentials ]] &&
    info "Skipped credentials: $(tr '\n' ' ' <"$STATE_DIR/skipped-credentials")— enter them with: $0 credentials"
  ((${#failed[@]} == 0))
}

undo_run() {
  local dir=$1 f rel
  [[ -d $dir ]] || die "no such run: $dir"
  log "Undoing $(basename "$dir")"
  # Files the run created: remove them (links, files, cloned plugin directories).
  if [[ -s $dir/created.list ]]; then
    while IFS= read -r f; do
      [[ -n $f && $f == "$HOME"/* && ( -e $f || -L $f ) ]] || continue
      rm -rf -- "$f" && info "removed ${f/#$HOME/\~}"
    done < <(sort -u "$dir/created.list")
  fi
  # Files it replaced: put the saved copies back.
  while IFS= read -r -d '' f; do
    rel=${f#"$dir"/}
    [[ $rel == system/* || $rel == *.list ]] && continue
    rm -rf -- "${HOME:?}/$rel"
    mkdir -p "$(dirname "$HOME/$rel")"
    cp -a "$f" "$HOME/$rel" && info "restored ~/$rel"
  done < <(find "$dir" -mindepth 1 \( -type f -o -type l \) -print0)
  # Root-owned files.
  if [[ -d $dir/system ]]; then
    while IFS= read -r -d '' f; do
      rel=/${f#"$dir"/system/}
      sudo install -Dm644 "$f" "$rel" && info "restored $rel"
    done < <(find "$dir/system" -type f -print0)
  fi
  if [[ -s $dir/created-system.list ]]; then
    while IFS= read -r f; do
      [[ -n $f ]] && sudo rm -f -- "$f" && info "removed $f"
    done <"$dir/created-system.list"
    sudo systemctl daemon-reload || true
  fi
  mv "$dir" "$dir.undone"
  hyprctl reload >/dev/null 2>&1 || true
  log "Undone. Installed packages stay installed."
}

# ---------------------------------------------------------------------------
# Command line
# ---------------------------------------------------------------------------
# `setup.sh update`: pull this repo and every tool repo it manages, then carry on (menu by default).
update_repos() {
  local d updated=()
  for d in "$SETUP_DIR" "$WORK"/omarchy-plugins "$WORK"/omarchy-aur-resolver "$WORK"/qemu-vm-manager "$WORK"/omarchy-arm64 \
    "$WORK"/lmdeck "$WORK"/omarchy-secrets "$WORK"/stlink-autodebug "$WORK"/t1code "$HOME"/Documents/Universidad \
    "$HOME"/.config/omarchy/plugins/io.github.lukasmoriarty.applesiliconthermals; do
    [[ -d $d/.git ]] || continue
    if [[ -n $(git -C "$d" status --porcelain --untracked-files=no) ]]; then
      warn "$(basename "$d"): local changes, not updated"
    elif git -C "$d" pull -q --ff-only 2>/dev/null; then
      updated+=("$(basename "$d")")
    else
      warn "$(basename "$d"): could not fast-forward"
    fi
  done
  info "up to date: ${updated[*]:-none}"
}

ASSUME_YES=0
DRY_RUN=0
LIST=0
CHECK_ONLY=0
UNDO=""
declare -a ONLY=() SKIP=() PLAN=() more=() ORIG_ARGS=()
for arg in "$@"; do [[ $arg == update ]] || ORIG_ARGS+=("$arg"); done
while (($#)); do
  case $1 in
    -y | --yes) ASSUME_YES=1 ;;
    -n | --dry-run) DRY_RUN=1 ;;
    --skip) IFS=, read -r -a more <<<"${2:-}"; SKIP+=("${more[@]}"); shift ;;
    --skip=*) IFS=, read -r -a more <<<"${1#*=}"; SKIP+=("${more[@]}") ;;
    --work) WORK=$2; shift ;;
    --list) LIST=1 ;;
    --check) CHECK_ONLY=1 ;;
    --undo) UNDO=latest; [[ ${2:-} == backup-* ]] && { UNDO=$2; shift; } ;;
    -h | --help) usage; exit 0 ;;
    update) UPDATE=1 ;;
    -*) die "unknown option $1 (see --help)" ;;
    *) ONLY+=("$1") ;;
  esac
  shift
done
export WORK DRY_RUN BACKUP_DIR ASSUME_YES

((EUID != 0)) || die "Run as your normal user; it uses sudo where needed."
if [[ ${UPDATE:-0} == 1 ]]; then
  update_repos
  # Re-run the (possibly updated) script without "update".
  exec "$SETUP_DIR/setup.sh" "${ORIG_ARGS[@]}"
fi
# `omarchy-setup` on PATH: the menu, `omarchy-setup update`, `omarchy-setup --check`, ...
if [[ ! -e $HOME/.local/bin/omarchy-setup ]]; then
  mkdir -p "$HOME/.local/bin" && ln -s "$SETUP_DIR/setup.sh" "$HOME/.local/bin/omarchy-setup"
fi
have pacman || die "This is for Arch Linux (pacman not found)."
mkdir -p "$STATE_DIR"

detect
load_modules
for id in "${ONLY[@]}"; do [[ -n ${TITLE[$id]:-} ]] || die "unknown component '$id' (see --list)"; done

if ((LIST)); then
  hardware_summary
  list_modules
  exit 0
fi

if [[ -n $UNDO ]]; then
  [[ $UNDO == latest ]] && UNDO=$(find "$STATE_DIR" -maxdepth 1 -type d -name 'backup-*' ! -name '*.undone' | sort | tail -1)
  [[ -n $UNDO ]] || die "nothing to undo"
  [[ $UNDO == /* ]] || UNDO=$STATE_DIR/$UNDO
  confirm "Undo $(basename "$UNDO")?" || exit 0
  undo_run "$UNDO"
  exit 0
fi

# Base tools the menu and components rely on (command:package; a command anywhere on PATH is enough).
base=(git:git gum:gum jq:jq rsync:rsync gh:github-cli makepkg:base-devel lspci:pciutils python3:python)
missing_base=()
for pair in "${base[@]}"; do have "${pair%%:*}" || missing_base+=("${pair#*:}"); done
if ((${#missing_base[@]})) && ((!DRY_RUN)); then
  log "Installing base tools: ${missing_base[*]}"
  sudo pacman -S --needed --noconfirm "${missing_base[@]}"
  detect
fi

if ((CHECK_ONLY)); then
  run_component check
  exit
fi

if ((${#ONLY[@]})); then
  for id in "${MODULES[@]}"; do [[ " ${ONLY[*]} " == *" $id "* ]] && PLAN+=("$id"); done
  run_plan
elif ((ASSUME_YES)); then
  load_selection
  build_plan
  run_plan
elif ! [[ -t 0 && -t 1 ]]; then
  # No terminal (a pipe, a script, an agent): never install without an explicit --yes.
  load_selection
  build_plan
  echo "No terminal: nothing installed. Would run: ${PLAN[*]}"
  echo "Run it in a terminal for the menu, or add --yes to install these."
else
  main_menu
fi
