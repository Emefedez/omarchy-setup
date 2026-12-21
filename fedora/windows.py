"""Mount one existing NTFS partition for this Fedora session."""
import json
import os
import subprocess
from pathlib import Path

TARGET = Path("/mnt/windows")


def output(*args):
    return subprocess.check_output(args, text=True).strip()


def scan():
    data = output("lsblk", "--json", "--list", "--output",
                  "PATH,PKNAME,SIZE,MODEL,TYPE,FSTYPE,LABEL,UUID,RO,MOUNTPOINTS")
    return json.loads(data)["blockdevices"]


def available(device):
    return (device["type"] == "part" and device["fstype"] == "ntfs"
            and device["uuid"] and not any(device["mountpoints"] or []))


def main():
    choices = []
    for dev in scan():
        if dev["type"] not in ("disk", "part"):
            continue
        marker = " - "
        if available(dev):
            choices.append(dev)
            marker = f"{len(choices):2})"
        details = dev["model"] or dev["label"] or ""
        print(marker, dev["path"], dev["size"], dev["fstype"] or "",
              ascii(details), dev["uuid"] or "", ascii(dev["mountpoints"]))
    print("Only unmounted NTFS partitions are selectable. Skip recovery partitions.")
    print("BitLocker volumes must be unlocked separately. Linux cannot infer C: from size.")
    if not choices:
        return
    choice = input("Partition number (Enter cancels): ").strip()
    if not choice:
        return
    if choice not in map(str, range(1, len(choices) + 1)):
        raise SystemExit("Invalid selection.")
    dev = choices[int(choice) - 1]
    path = dev["path"]
    print(f"Mount {path} at {TARGET} until unmounted or rebooted.")
    print("For writes, first disable Windows Fast Startup and hibernation and fully shut down.")
    print("Writes affect the entire volume, including Windows system files.")
    mode = input("Enter for read-only, type WRITE for read/write, anything else cancels: ")
    if mode not in ("", "WRITE"):
        return
    if mode and dev["ro"]:
        raise SystemExit("Device is read-only.")
    if input(f"Type yes to mount {path} ({'rw' if mode else 'ro'}): ") != "yes":
        return
    if not Path("/usr/bin/ntfs-3g").exists() and not Path("/usr/sbin/ntfs-3g").exists():
        subprocess.run(["sudo", "dnf", "install", "ntfs-3g"], check=True)
    subprocess.run(["sudo", "mkdir", "-p", str(TARGET)], check=True)
    if TARGET.is_symlink() or TARGET.stat().st_uid or TARGET.stat().st_mode & 0o022 or (
            TARGET.is_mount() or any(TARGET.iterdir())):
        raise SystemExit("Mount directory must be empty, unmounted and protected by root.")
    if dev not in scan() or output("sudo", "blkid", "-p", "-s", "UUID", "-o", "value", path) != dev["uuid"]:
        raise SystemExit("Device changed. Scan again.")
    options = ("rw" if mode else "ro") + (
        f",norecover,windows_names,uid={os.getuid()},gid={os.getgid()},"
        "fmask=0177,dmask=0077,nodev,nosuid,noexec")
    if subprocess.run(["sudo", "mount", "-t", "ntfs-3g", "-o", options, path, str(TARGET)]).returncode:
        raise SystemExit("Mount failed. Check the volume in Windows and fully shut down before retrying.")
    print(f"Unmount with sudo umount {TARGET}")
    flags = output("findmnt", "-M", str(TARGET), "-no", "OPTIONS").split(",")
    print("Mounted read-only." if "ro" in flags else "Mounted read/write.")
    print(f"Browse {TARGET}/Users for Windows profiles.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, subprocess.CalledProcessError, EOFError, KeyboardInterrupt) as error:
        raise SystemExit(f"Stopped. {error}") from None
