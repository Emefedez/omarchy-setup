# shellcheck shell=bash
# Credentials, never in the tool repos. After the GitHub login, the private omarchy-secrets
# repo (filled by `capture.sh secrets` on a machine that has them) is applied; anything still
# missing is asked for. Every prompt can be skipped (Enter); skipped ones are listed at the
# end and asked again by `setup.sh credentials`. Stored only on this machine, readable by you.
register credentials Base "Credentials: GitHub login, then my private secrets repo (git, SSH, API keys, VM logins); asks only for gaps" true true

skip_note() { printf '%s\n' "$1" >>"$STATE_DIR/skipped-credentials.new"; }

run_credentials() {
  mkdir -p "$STATE_DIR" "$SECRETS_DIR"
  chmod 700 "$SECRETS_DIR"
  : >"$STATE_DIR/skipped-credentials.new"

  # 1. GitHub: unlocks the private repos, including omarchy-secrets.
  if github_ready; then
    info "GitHub: logged in as $(gh api user -q .login 2>/dev/null)"
  elif [[ ${ASSUME_YES:-0} != 1 ]] && confirm "Log in to GitHub now? (the repos, and your secrets, are private)"; then
    gh auth login --git-protocol https --web || skip_note github
  else
    skip_note github
  fi
  github_ready && gh auth setup-git 2>/dev/null || true

  # 2. Secrets repo.
  declare -A S=()
  local repo key value
  if github_ready && repo=$(ensure_repo omarchy-secrets 2>/dev/null) && [[ -r $repo/secrets.env ]]; then
    while IFS= read -r line; do
      [[ $line =~ ^([A-Z0-9_]+)=(.*)$ ]] || continue
      key=${BASH_REMATCH[1]}
      value=$(eval "printf '%s' ${BASH_REMATCH[2]}")
      S[$key]=$value
    done <"$repo/secrets.env"
    chmod 600 "$repo/secrets.env"
    info "secrets repo: ${#S[@]} values"
    # Agent logins and known_hosts; an existing login on this machine is kept.
    if [[ -d $repo/files ]]; then
      local f rel
      while IFS= read -r -d '' f; do
        rel=${f#"$repo/files/"}
        [[ -e $HOME/$rel ]] && continue
        mkdir -p "$(dirname "$HOME/$rel")"
        backup "$HOME/$rel"
        install -m600 "$f" "$HOME/$rel" && info "restored ~/$rel"
      done < <(find "$repo/files" -type f -print0)
    fi
  else
    info "secrets repo not available; asking instead"
  fi

  # 3. git identity (+ the password field the old config carried) → ~/.config/git/local
  local local_git=$HOME/.config/git/local name email pass
  mkdir -p "$(dirname "$local_git")"
  name=$(git config --file "$local_git" user.name 2>/dev/null || true)
  email=$(git config --file "$local_git" user.email 2>/dev/null || true)
  name=${name:-${S[GIT_NAME]:-}}
  email=${email:-${S[GIT_EMAIL]:-}}
  if [[ -z $name || -z $email ]] && [[ ${ASSUME_YES:-0} != 1 ]]; then
    name=$(ask "git user.name" "${name:-Emefedez}")
    email=$(ask "git user.email" "$email")
  fi
  if [[ -n $name && -n $email ]]; then
    git config --file "$local_git" user.name "$name"
    git config --file "$local_git" user.email "$email"
  else
    skip_note git-identity
  fi
  pass=$(git config --file "$local_git" user.password 2>/dev/null || true)
  pass=${pass:-${S[GIT_PASSWORD]:-}}
  [[ -z $pass && ${ASSUME_YES:-0} != 1 ]] && pass=$(ask_secret "git user.password (as in your old config)")
  [[ -n $pass ]] && git config --file "$local_git" user.password "$pass"
  [[ -e $local_git ]] && chmod 600 "$local_git"

  # 4. University SSH: eixe() reads the password from a 0600 file (sshpass -f).
  local eixe_pass=$SECRETS_DIR/eixe.pass euser ehost epass
  euser=${S[EIXE_USER]:-}
  ehost=${S[EIXE_HOST]:-}
  epass=${S[EIXE_PASSWORD]:-}
  [[ -z $epass && -s $eixe_pass ]] && epass=$(<"$eixe_pass")
  if [[ -z $epass && ${ASSUME_YES:-0} != 1 ]]; then
    euser=$(ask "eixe SSH user" "$euser")
    ehost=$(ask "eixe SSH host" "$ehost")
    epass=$(ask_secret "eixe SSH password")
  fi
  if [[ -n $epass ]]; then
    write_secret "$eixe_pass" "$epass"
    write_bashrc_local_block eixe "$(cat <<EOF
eixe() {
    TERM=xterm-256color sshpass -f "$eixe_pass" ssh "$euser@$ehost" "\$@"
}
EOF
)"
  else
    skip_note eixe-ssh
  fi

  # 5. API keys (opencode reads them as {env:NAME}): exported for shells and the desktop session.
  local exports="" envd=$HOME/.config/environment.d/60-omarchy-secrets.conf
  for key in "${!S[@]}"; do
    [[ $key == OPENCODE_* ]] || continue
    exports+="export $key=$(printf '%q' "${S[$key]}")"$'\n'
  done
  if [[ -n $exports ]]; then
    write_bashrc_local_block api-keys "$exports"
    mkdir -p "$(dirname "$envd")"
    (umask 077 && sed 's/^export //' <<<"$exports" >"$envd")
  elif grep -q '{env:OPENCODE_' "$HOME/.config/opencode/opencode.json" 2>/dev/null; then
    skip_note opencode-api-keys
  fi

  # 6. Windows VM logins (unattended installs): VM_<DIR>_USER / VM_<DIR>_PASSWORD.
  local vm id wuser wpass
  for vm in "$HOME"/VMs/*/; do
    vm=${vm%/}
    [[ -e $vm/win-arm.sh || -e $vm/.vmm/guest-kit.json ]] || continue
    [[ -s $vm/credentials ]] && continue
    id=$(basename "$vm" | tr -c 'A-Za-z0-9\n' '_' | tr '[:lower:]' '[:upper:]')
    # A user with an empty password is valid (a passwordless local Windows account).
    wuser=${S[VM_${id}_USER]:-}
    wpass=${S[VM_${id}_PASSWORD]:-}
    if [[ -z $wuser && ${ASSUME_YES:-0} != 1 ]]; then
      wuser=$(ask "Windows user for $(basename "$vm")" "")
      [[ -n $wuser ]] && wpass=$(ask_secret "Windows password for $(basename "$vm") (Enter = no password)")
    fi
    if [[ -n $wuser ]]; then
      (umask 077 && printf 'user=%s\npassword=%s\n' "$wuser" "$wpass" >"$vm/credentials")
    else
      skip_note "vm-$(basename "$vm")"
    fi
  done

  if [[ -s $STATE_DIR/skipped-credentials.new ]]; then
    mv "$STATE_DIR/skipped-credentials.new" "$STATE_DIR/skipped-credentials"
    info "Skipped: $(tr '\n' ' ' <"$STATE_DIR/skipped-credentials")"
  else
    rm -f "$STATE_DIR/skipped-credentials.new" "$STATE_DIR/skipped-credentials"
    info "All credentials set"
  fi
}

# Keep generated snippets in ~/.bashrc.local between markers, replacing older versions.
write_bashrc_local_block() {
  local name=$1 body=$2 file=$HOME/.bashrc.local
  touch "$file"
  chmod 600 "$file"
  python3 - "$file" "$name" "$body" <<'PY'
import re, sys
path, name, body = sys.argv[1:4]
text = open(path).read()
start, end = f"# >>> omarchy-setup {name}", f"# <<< omarchy-setup {name}"
block = f"{start}\n{body.rstrip()}\n{end}\n"
pattern = re.compile(re.escape(start) + r".*?" + re.escape(end) + r"\n?", re.S)
text = pattern.sub(lambda m: block, text) if pattern.search(text) else text.rstrip("\n") + ("\n\n" if text.strip() else "") + block
open(path, "w").write(text)
PY
}
