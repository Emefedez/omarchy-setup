# shellcheck shell=bash
# My university folder (private repo Emefedez/universidad) in ~/Documents/Universidad, plus the
# separate repos inside it listed in its repos.txt (e.g. AEDII/aedii-activities).
register universidad Tools "Universidad: ~/Documents/Universidad from my private repo (+ the course repos inside it)" true true

run_universidad() {
  local dest=$HOME/Documents/Universidad path repo
  if [[ -d $dest/.git ]]; then
    git -C "$dest" pull -q --ff-only || info "Universidad has local changes; not pulled"
  else
    if [[ -d $dest && -n $(ls -A "$dest" 2>/dev/null) ]]; then
      warn "$dest exists and is not the repo; cloning next to it as Universidad.repo (merge by hand)"
      dest=$dest.repo
    fi
    mkdir -p "$(dirname "$dest")"
    if github_ready; then gh repo clone "$GITHUB_OWNER/universidad" "$dest" -- -q; else
      git clone -q "https://github.com/$GITHUB_OWNER/universidad.git" "$dest"; fi || return 1
  fi
  [[ -r $dest/repos.txt ]] || return 0
  while IFS='|' read -r path repo; do
    path=$(xargs <<<"$path"); repo=$(xargs <<<"$repo")
    [[ -z $path || $path == \#* ]] && continue
    [[ -d $dest/$path/.git ]] && { git -C "$dest/$path" pull -q --ff-only 2>/dev/null || true; continue; }
    mkdir -p "$(dirname "$dest/$path")"
    if github_ready; then gh repo clone "$GITHUB_OWNER/$repo" "$dest/$path" -- -q; else
      git clone -q "https://github.com/$GITHUB_OWNER/$repo.git" "$dest/$path"; fi || warn "$repo: clone failed"
  done <"$dest/repos.txt"
}
