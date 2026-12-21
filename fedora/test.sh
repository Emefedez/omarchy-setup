#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
bash test_guided.sh
python3 -B test_boot.py
python3 -B test_windows.py
for f in *.sh actions focus-lock ../setup.sh ../bootstrap.sh; do bash -n "$f"; done
for f in *.lua; do luac -p "$f"; done
jq empty waybar.json
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp
mkdir -p "$HOME/.config/hypr"
cp focus-lock.lua "$HOME/.config/hypr/"
lua - <<'LUA'
local dummy = {}
setmetatable(dummy,{__index=function() return dummy end,__call=function() return dummy end})
local mode, count, seen = "",0,{}
hl=setmetatable({
  define_submap=function(name,fn) mode=name; fn(); mode="" end,
  bind=function(key)
    local mask, code, name = 0,0,""
    local bits={SUPER=64,CTRL=4,SHIFT=1,ALT=8}
    for part in key:gmatch("[^ +]+") do
      if bits[part] then mask=mask+bits[part]
      elseif part:match("^code:") then code=tonumber(part:sub(6))
      else name=part:lower() end
    end
    local f=assert(io.open(os.getenv("HOME").."/keys","a"))
    f:write(mode,"\t",mask,"\t",name,"\t",code,"\n")
    f:close()
    count=count+1
    seen[mode..key]=true
  end
},{__index=function() return dummy end})
dofile("hyprland.lua")
assert(seen["SUPER + Q"] and seen["SUPER + C"] and seen["focus-lockSUPER + CTRL + ESCAPE"])
print("Mock registrations", count)
LUA
python3 - "$tmp/keys" <<'PYTHON'
import collections,sys
keys=collections.Counter(open(sys.argv[1]).read().splitlines())
missing=[]
for line in open("bindings.tsv"):
    fields=line.rstrip("\n").split("\t")
    key="\t".join(fields[:4]).lower()
    if keys[key]: keys[key]-=1
    else: missing.append(fields[4] or fields[2])
print("Unmatched source records:",len(missing),", ".join(missing))
assert len(missing)<=30
PYTHON
source personal.sh
sudo() { return 0; }
deploy() { test -s "$1"; }
gh() {
  [[ $* == *linux-x86_64.AppImage* ]]
  echo test >NoteComplete-test-linux-x86_64.AppImage
  sha256sum ./*.AppImage >SHA256SUMS.txt
  if [[ ${bad:-0} == 1 ]]; then echo corrupt >>NoteComplete-test-linux-x86_64.AppImage; fi
}
notecomplete
app=$HOME/.local/share/notecomplete/NoteComplete.AppImage
[[ -x $app ]]
set +e
bad=1
notecomplete
result=$?
set -e
[[ $result != 0 && $(cat "$app") == test ]]
echo 'Checksum rejection OK'

# Exercise the updater without contacting GitHub or touching the real checkout.
git init -q -b main "$tmp/upstream"
mkdir "$tmp/upstream/fedora"
cp setup.sh "$tmp/upstream/fedora/"
git -C "$tmp/upstream" add .
git -C "$tmp/upstream" -c user.email=test@example.invalid -c user.name=Test commit -qm initial
git clone -q "$tmp/upstream" "$tmp/client"
echo new >"$tmp/upstream/version"
git -C "$tmp/upstream" add version
git -C "$tmp/upstream" -c user.email=test@example.invalid -c user.name=Test commit -qm second
"$tmp/client/fedora/setup.sh" update
[[ $(cat "$tmp/client/version") == new ]]
echo local >"$tmp/client/version"
if "$tmp/client/fedora/setup.sh" update; then exit 1; fi
[[ $(cat "$tmp/client/version") == local ]]
echo 'Fast-forward and local edit protection OK'
