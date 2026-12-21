"""Interactive UEFI maintenance for an installed Fedora system."""
import json
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

ESP = "c12a7328-f81f-11d2-ba4b-00a0c93ec93b"
WINDOWS = "/EFI/Microsoft/Boot/bootmgfw.efi"
GUID = r"[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}"


def run(*args, data=None):
    return subprocess.run(["sudo", *args], input=data, text=True, check=True,
                          stdout=subprocess.PIPE).stdout


def inventory():
    return run("efibootmgr", "-v")


def candidates(report):
    reserved = set(re.findall(r"^Boot(?:Current|Next):\s*([0-9A-F]{4})\s*$", report, re.M | re.I))
    if not re.search(r"^BootCurrent:\s*[0-9a-f]{4}\s*$", report, re.M | re.I):
        return {}
    protected = {key.upper() for key in reserved}
    entries = {}
    for line in report.splitlines():
        match = re.match(r"Boot([0-9a-f]{4})[ *]\s*(.*)", line, re.I)
        if not match:
            continue
        key, description = match.groups()
        loader = re.search(r"HD\(\d+,GPT,(" + GUID + r"),[^)]*\)/File\(([^)]+\.efi)\)", description, re.I)
        if loader:
            entries[key.upper()] = (description, tuple(s.lower() for s in loader.groups()))
    keep = {target for key, (_, target) in entries.items() if key in protected}
    return {key: desc for key, (desc, target) in entries.items()
            if key not in protected and target not in keep
            and not re.search(r"windows|microsoft|bootmgfw|recovery|fallback|bootx64", desc, re.I)}


def cleanup(report):
    options = candidates(report)
    if not options:
        print("No eligible GPT file entries with a known current boot.")
        return
    print("Review manually. These may still work. Check partition GUIDs against lsblk.")
    subprocess.run(["lsblk", "-o", "PATH,SIZE,PARTUUID,MOUNTPOINTS"], check=True)
    attached = set(subprocess.check_output(
        ["lsblk", "-rn", "-o", "PARTUUID"], text=True).lower().split())
    for key, desc in options.items():
        guid = re.search(r"HD\(\d+,GPT,(" + GUID + r"),", desc, re.I).group(1)
        status = "partition present" if guid.lower() in attached else "partition absent or disconnected"
        print(key, f"[{status}]", desc)
    keys = input("Old boot IDs separated by spaces (Enter cancels): ").upper().split()
    if not keys:
        return
    if len(set(keys)) != len(keys) or not set(keys) <= options.keys():
        raise SystemExit("Invalid, repeated or protected ID.")
    for key in keys:
        print("Remove firmware registration only:", key, options[key])
    if input("Type DELETE followed by those IDs to confirm: ") != "DELETE " + " ".join(keys):
        return
    backup = Path.home() / f"efi-before-{time.time_ns()}.txt"
    with backup.open("x") as stream:
        stream.write(report)
    print("Saved firmware listing (manual recovery reference):", backup)
    for key in keys:
        if candidates(inventory()).get(key) != options[key]:
            raise SystemExit("Firmware entries changed. Review again.")
        run("efibootmgr", "-b", key, "-B")
        print("Removed", key)
    print(inventory())


def windows_esps():
    devices = json.loads(subprocess.check_output(
        ["lsblk", "-Jl", "-o", "PATH,PARTTYPE,PARTUUID,FSTYPE,UUID,MOUNTPOINTS"]))["blockdevices"]
    for dev in devices:
        if (dev["parttype"] or "").lower() != ESP or dev["fstype"] != "vfat":
            continue
        guid, uuid = dev["partuuid"], dev["uuid"]
        if not re.fullmatch(GUID, guid or "", re.I) or not re.fullmatch(r"[\da-f]{4}-[\da-f]{4}", uuid or "", re.I):
            continue
        if any(other is not dev and (other["uuid"] == uuid or other["partuuid"] == guid)
               for other in devices):
            print("Skipping ambiguous identifiers:", dev["path"])
            continue
        root = next((p for p in dev["mountpoints"] or [] if p), None)
        temporary = not root
        if temporary:
            root = run("mktemp", "-d", "/run/esp.XXXXXXXX").strip()
            try:
                run("mount", "-t", "vfat", "-o", "ro,nosuid,nodev,noexec", dev["path"], root)
            except subprocess.CalledProcessError:
                run("rmdir", root)
                continue
        try:
            found = subprocess.run(["sudo", "test", "-f", root + WINDOWS]).returncode == 0
        finally:
            if temporary:
                run("umount", root)
                run("rmdir", root)
        if found:
            yield dev["path"], uuid, guid


def configure():
    volumes = list(windows_esps())
    for path, uuid, guid in volumes:
        print("Windows loader found:", path, uuid, guid)
    if not volumes:
        raise SystemExit("No unique Windows ESP found.")
    path = input("Enter Windows ESP device path (Enter cancels): ")
    if not path:
        return
    _, uuid, guid = next((v for v in volumes if v[0] == path), (None, None, None))
    if not guid:
        raise SystemExit("Unknown ESP.")
    configs = ["/boot/grub2/custom.cfg"]
    for name in ("/boot/limine.conf", "/boot/limine/limine.conf",
                 "/boot/efi/limine.conf", "/boot/efi/EFI/limine/limine.conf",
                 "/boot/efi/EFI/BOOT/limine.conf"):
        if subprocess.run(["sudo", "test", "-f", name]).returncode == 0:
            configs.append(name)
    for i, name in enumerate(configs):
        print(i, name)
    index = input("Select installed menu number (Enter cancels): ")
    if index not in map(str, range(len(configs))):
        return
    target = configs[int(index)]
    grub = index == "0"
    if grub:
        cfg = run("cat", "/boot/grub2/grub.cfg")
        if not re.search(r"^\s*source\s+.*custom\.cfg", cfg, re.M):
            raise SystemExit("GRUB does not source custom.cfg. Check Fedora GRUB configuration.")
        if WINDOWS.lower() in cfg.lower():
            print("Windows already present in generated GRUB menu.")
            return
        entry = f"""menuentry 'Windows Boot Manager' {{
    search --no-floppy --fs-uuid --set=root {uuid}
    chainloader {WINDOWS}
}}"""
    else:
        entry = f"/Windows Boot Manager\n    protocol: efi\n    path: guid({guid}):{WINDOWS}"
    exists = subprocess.run(["sudo", "test", "-e", target]).returncode == 0
    original = run("cat", target) if exists else ""
    if WINDOWS.lower() in original.lower():
        print("Windows entry already present. Review", target)
        return
    print("Append to", target, entry, sep="\n")
    if grub:
        print("Also disable GRUB menu_auto_hide.")
    if input("Type APPLY to continue: ") != "APPLY":
        return
    if exists:
        backup = f"{target}.bak.{time.time_ns()}"
        run("cp", "--", target, backup)
        print("Backup:", backup)
    run("tee", "-a", target, data="\n" + entry + "\n")
    if grub:
        run("grub2-editenv", "-", "unset", "menu_auto_hide")
    print("Updated", target)


if __name__ == "__main__":
    try:
        if not Path("/sys/firmware/efi/efivars").is_dir():
            raise SystemExit("Boot Fedora in UEFI mode first.")
        if not shutil.which("efibootmgr"):
            subprocess.run(["sudo", "dnf", "install", "efibootmgr"], check=True)
        report = inventory()
        print(report)
        if sys.argv[1] == "boot-clean":
            cleanup(report)
        else:
            configure()
    except (OSError, subprocess.CalledProcessError, EOFError, KeyboardInterrupt) as error:
        raise SystemExit(f"Stopped. {error}") from None
