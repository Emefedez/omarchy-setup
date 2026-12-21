"""Compare shortcut positions with the source session. Run inside Hyprland."""
import collections
import json
import pathlib
import subprocess

source = collections.Counter()
for row in pathlib.Path(__file__).with_name("bindings.tsv").read_text().splitlines():
    mode, mask, key, code, label, action, flags = row.split("\t")
    source[mode, int(mask), key.lower(), int(code), "release" in flags.split(",")] += 1
current = collections.Counter(
    (b["submap"], b["modmask"], b["key"].lower(), b["keycode"], b["release"])
    for b in json.loads(subprocess.check_output(["hyprctl", "-j", "binds"]))
)
for key, count in (source - current).items():
    print("Review", key, count)
print("Matching positions (actions still need testing):", (source & current).total(), "/", source.total())
