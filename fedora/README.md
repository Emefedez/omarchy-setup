# T480s migration

## Manual install

1. Back up both SSDs externally, save Windows recovery media and BitLocker keys offline. Check the actual CPU against Windows 11 eligibility. Use UEFI only, GPT, TPM 2 and Secure Boot. Check both drives by model, serial and size in a Fedora live session with `lsblk -o NAME,MODEL,SERIAL,SIZE,FSTYPE,UUID,MOUNTPOINTS`. [Lenovo](https://psref.lenovo.com/syspool/Sys/PDF/ThinkPad/ThinkPad_T480s/ThinkPad_T480s_Spec.PDF) specifies one storage slot. A WWAN SSD needs separate detection and cold-boot tests. If only one boots, put both OS installations on the primary drive with a shared ESP (never format an existing ESP), using the other for data only if reliable.
2. With two bootable SSDs, isolate the Fedora disk during Windows installation. Keep an existing working UEFI Windows installation. On the Windows disk leave Windows Boot Manager, MSR and recovery intact. For occasional Windows use, keep C: intact. A separate NTFS data partition is optional. Before allowing Linux writes, back up your files. Disable hibernation and Fast Startup with elevated `powercfg /h off`. Fully shut down.
3. Isolate Windows during Fedora installation if practical. Otherwise select only the Linux drive and explicitly verify the boot target and pending changes. Boot a mutable Fedora Workstation installer in UEFI mode. Keep GNOME as a fallback until Hyprland works. Use a dedicated 1 GiB FAT32 ESP at /boot/efi, 2 GiB ext4 /boot and remaining space as LUKS2 with Btrfs root and home subvolumes. Keep a working passphrase independent of TPM. Use Fedora shim and GRUB. Skip Limine and the Arch pacman boot hook.
4. Reconnect and verify each OS via F12. Check `sudo efibootmgr -v` and `findmnt /boot/efi`. Keep Windows independently bootable. Use the optional boot tools below after testing both systems.

5. Run `./setup.sh windows` on Fedora. Match the disk model, partition path, size, label and UUID. Select an existing NTFS partition and confirm a read-only mount first. Check for `/mnt/windows/Windows` and `/mnt/windows/Users` to identify C:. If BitLocker protects C:, the helper skips it. Use a separate accessible data volume if needed.

Close files and run `sudo umount /mnt/windows` before switching modes. After the Windows shutdown steps above, rerun the helper and type `WRITE` to move files. Check the reported mount mode. Start with a disposable file under `/mnt/windows/Users/<name>/Documents`. For important files copy first, verify the Linux copy, then delete the original. Leave system files alone. Keep Linux home, Git trees and containers on Linux.

The helper installs ntfs-3g through DNF if needed. It leaves partitions and fstab untouched. Rerun after reboot. If mounting fails or falls back to read-only, check the volume in Windows and shut down fully. Never force a dirty volume.

## Boot menus and old installations

Keep recovery media and your BitLocker key handy. Run these separately from initial setup on the installed UEFI system.

- `./setup.sh boot` scans GPT EFI system partitions for Windows Boot Manager, mounting unmounted ESPs temporarily read-only. Choose the Windows ESP and the active menu. On Fedora choose 0 for GRUB. It appends a UUID-based entry to /boot/grub2/custom.cfg when the generated configuration sources it and unsets menu_auto_hide. Existing modern Limine configurations in common /boot and /boot/efi locations can instead receive a GUID-based EFI entry. Only select a Limine config you know is active and editable. Avoid signed or automatically regenerated configs. This installs neither bootloader and leaves BootOrder and Fedora's ESP stub alone.
- Review the preview and type APPLY. Existing menu files get adjacent timestamped backups. To undo, restore the backup or remove the added block. If GRUB previously auto-hid, restore that with `sudo grub2-editenv - set menu_auto_hide=1`. Test both systems before cleanup.
- `./setup.sh boot-clean` lists firmware registrations alongside disk partition GUIDs. Match old installs by GUID and EFI path. A disconnected disk can still have a valid entry. Only select IDs you know are obsolete. Current and next entries, matching loader targets, recognizable Windows, recovery and fallback entries are excluded. Remaining choices can include working systems. Press Enter to cancel or confirm with e.g. `DELETE 0007 000A`.
- Deletion affects UEFI registrations and their positions in BootOrder. EFI files, partitions, kernels and custom menu entries stay intact. The saved ~/efi-before-*.txt listing is a reference for manual recreation via efibootmgr, not an automatic restore. Check F12 again after reboot.

## Libreboot and Thunderbolt

Reviewed 19 December 2026 for the **T480s**, Windows 11 and Fedora. Keep Lenovo UEFI through installation and baseline testing. If a Thunderbolt SSD, eGPU or PCIe dock must work reliably alongside suspend, stay on updated Lenovo firmware for now.

| Choice | Thunderbolt PCIe | When to use |
|---|---|---|
| Updated Lenovo UEFI | Establish the baseline with your devices | Daily use with essential Thunderbolt hardware |
| Libreboot 26.11rev4 · `daily` | Disabled on these Kaby Lake ThinkPads | Preferred Libreboot build for a laptop that sleeps regularly |
| Libreboot 26.11rev3 · `tb-test` | Enabled, with reported S3 resume failures | Controlled experiments with a proven recovery path |

The [release notes](https://libreboot.org/news/libreboot2611.html) describe mixed results, including a successful T480 test. That does not establish T480s reliability. Switching these profiles requires a firmware change. Updating the Thunderbolt controller alone cannot enable the missing host support. USB-C charging, USB peripherals and DisplayPort Alt Mode are separate tests. A monitor lighting up does not demonstrate PCIe tunnelling. Revisit this choice when a newer release explicitly addresses Kaby Lake suspend and Thunderbolt.

### Before replacing Lenovo firmware

1. Read the [T480s installation procedure](https://libreboot.org/docs/install/t480.html) and [controller advisory](https://libreboot.org/docs/install/t480_thunderbolt_fix.html). Check the board and flash markings. The system NOR is 16 MiB. The smaller Thunderbolt chip is separate. Never write a system image to it. Verify the chip voltage and programmer settings against the part datasheet. Disconnect AC, dock and all other power and remove the internal T480s battery before attaching a programmer. Use the board guide for orientation and isolation.
2. Before updating stock firmware, make at least two independent reads of the system chip. Require identical reads with `cmp`, check the size with `stat -c %s` (16777216), inspect the contents for a plausible image and save hashes and copies offline. A pair of blank reads can match. Keep any controller dumps separately labelled. Prove you can reconnect and read the chip reliably.
3. Save BitLocker recovery keys offline, confirm the LUKS passphrase, back up both ESPs, and [suspend BitLocker](https://learn.microsoft.com/en-us/troubleshoot/windows-client/windows-security/bitlocker-recovery-known-issues) before firmware changes. Verify protection status between reboots. Keep the machine physically secure and resume protection between separate maintenance sessions.
4. With stock firmware still installed, follow Lenovo's applicable update order for the Thunderbolt software/controller firmware and latest T480s UEFI/EC. Check controller visibility and NVM version afterward. Resolve a missing controller before testing Libreboot. The T480 UART downgrade exception does not apply. Temporary legacy settings in the board updater guide are for that updater only. Restore UEFI boot and verify both systems. Repeat the system NOR backup after updates, immediately before installing Libreboot. Keep this matching post-update image for rollback.
5. Record the permanent **onboard wired** MAC with `ethtool -P INTERFACE`, both drive models, partitions and `sudo efibootmgr -v`. The board guide reports B+M NVMe support in the WWAN slot. Test your actual second SSD independently. It also lists MX150 as unsupported and flags possible thinkpad_acpi issues. Check fan behavior, battery reporting and charge controls before depending on them.

### Build a candidate

Use a clean x86-64 Linux build environment with Git and a configured Git identity. A dedicated VM keeps build dependencies separate from the desktop. Run from the setup repository root. The [helper](libreboot.sh) clones [upstream lbmk](https://codeberg.org/libreboot/lbmk) into ~/Work/libreboot-t480s by revision. It checks commit identity, board selection and Thunderbolt patches. The pins are a reproducibility check, not a publisher signature. Review upstream sources before executing them.

```bash
./fedora/libreboot.sh plan
./fedora/libreboot.sh prepare daily
./fedora/libreboot.sh check daily
```

Install [lbmk dependencies](https://libreboot.org/docs/build/) in the build environment. For example, on Debian run the following in a subshell. For Fedora use a matching profile printed by prepare. These revisions list Fedora profiles only through fedora43. On a newer host use a supported build environment instead of guessing the profile.

```bash
(cd ~/Work/libreboot-t480s/26.11rev4 && sudo ./mk dependencies debian)
read -rp 'Original onboard Ethernet MAC: ' XBMK_MAC
export XBMK_MAC
./fedora/libreboot.sh build daily
```

For the experimental build, use `prepare tb-test` and `build tb-test` with that revision's own dependencies. Use a fresh absolute LIBREBOOT_WORK directory for retries. The helper requires pristine sources before building. It runs the normal user command `./mk -b coreboot lenovo_thinkpad_t480s_16mb`, then looks for one 16 MiB EDK2 candidate inside the board archive and writes its archive checksum in bin/T480s.sha256. Keep outputs private. Never flash the compressed archive. Verify the extracted image, vendor components and Ethernet identity against the board documentation. If inspecting the descriptor, use ifdtool's sklkbl platform. A downloaded release archive has its own vendor injection procedure.

### Cutover and rollback

Use the upstream external programming procedure for the first install. Verify readback against the exact personalized image before reconnecting power. No script here writes firmware. Keep the programmer and verified post-update Lenovo dump available. If the machine fails POST, stop and restore that board's matching system backup using the documented isolation procedure.

Keep GPT, Fedora shim and GRUB plus Windows Boot Manager on disk. [EDK2](https://libreboot.org/docs/install/edk2.html) ships with Secure Boot off. Press Esc and open System Configuration → Secure Boot Configuration. Use Standard Mode for the Microsoft trust chain and verify both loaders. Check TPM 2.0 separately. Never clear it as a routine migration step. If boot entries disappear, boot by file or recreate entries from a UEFI rescue USB using the actual ESPs and paths EFI/fedora/shimx64.efi and EFI/Microsoft/Boot/bootmgfw.efi. No OS reinstall or repartitioning is planned.

### Acceptance tests on stock and each candidate

- Cold boot both systems with and without the dock. Verify both SSDs, wired MAC, Windows Device Manager, TPM, Secure Boot and BitLocker status. Check `mokutil --sb-state` on Fedora. Resume BitLocker once boot configuration is stable and confirm another cold boot.
- On Fedora use `sudo dnf install bolt pciutils ethtool mokutil`, then `boltctl domains`, `boltctl list`, `lspci -nn` and `cat /sys/power/mem_sleep`. Check a known Thunderbolt PCIe endpoint before and after hotplug. Authorize only trusted devices. Do not disable DMA protection to force a result.
- With work saved and external storage unmounted, test repeated sleep and wake on AC and battery, docked and undocked, including unplugging while asleep. Check whether deep (S3) is actually selected. A successful s2idle test leaves S3 untested. Check displays, USB, charging, network, audio and storage after resume. Review `journalctl -k -b -1` after a forced restart.
- Reject a candidate on resume hangs, missing storage, unreliable charging or lost essential peripherals. Return to the verified stock image if Thunderbolt is required. Otherwise consider rev4 after testing. Do not trade away suspend silently.

## Run from the repository root

Use the repository checkout. The separately hosted gist may still be Arch-only. Install git and gh with DNF, run gh auth login and gh auth setup-git, then gh repo clone Emefedez/omarchy-setup. Run `./setup.sh guided` as your normal user from GNOME for the full walkthrough. It shows hardware, installs base tools, prompts for GitHub login if needed, then installs NoteComplete and the desktop. Review DNF transactions as they appear. Press Enter to skip any optional step. Existing dev containers are preserved. Windows mounts and boot changes still require their own confirmations. Core failures stop the run. Optional failures are summarized after checking the selected tools. Rerun a failed component by name. All Fedora-specific code lives here and reuses the repository's existing ThinkPad preset and orbit-queue.

```bash
./setup.sh guided       # complete walkthrough, or choose individual commands below
./setup.sh initial      # base, notecomplete and desktop in order, stops on failure
./setup.sh windows      # optional interactive NTFS mount, excluded from initial
./setup.sh base         # Vim, Neovim, GitHub CLI, tmux, Podman, Distrobox
./setup.sh notecomplete # verified x86_64 AppImage, normal and Euro Office launchers
./setup.sh desktop      # standalone Lua Hyprland, Waybar, Mako, Hypridle
./setup.sh agents       # Codex, Claude Code, OpenCode
./setup.sh personal     # QEMU manager, NoteComplete skills, EasyEffects preset, orbit-queue
./setup.sh box          # create Fedora dev container once
./setup.sh capture      # optional recording, OCR, picker and clipboard history tools
./setup.sh opendisplay  # build patched v1.33.0 sender, install GUI launcher, run doctor
./setup.sh --check      # includes optional programs
```

Check Lua-capable Hyprland and companion RPM availability before desktop installation. Review [Hyprland's Fedora COPR guidance](https://wiki.hypr.land/getting-started/installation/) if necessary. No third-party repositories are enabled automatically. Run desktop from GNOME and select Hyprland on next login. Inspect conflicting hyprland.conf or Waybar config files. Replaced configs get adjacent timestamped backups. Use the backup to restore a file manually. Keep ~/.local/bin in PATH. Reauthenticate agents locally. This setup skips API keys, chat history, browser profiles, note libraries and MCP permissions. Transfer your data separately. Distrobox enter dev uses a separate home but shares host access.

Super Shift W opens NoteComplete. Super Shift N opens Vim. Super Ctrl Shift A opens Codex. The Agents count shows matching processes, not token quotas. Click Focus to choose a window for 25 minutes. Super Ctrl Escape ends Focus early. Unrelated windows can be moved to a temporary workspace. Test with disposable windows first. Clipboard history collection requires explicit opt-in. The capture installer prints the command. Use Super Ctrl L to verify locking, then test automatic lock after five minutes and before suspend.

## Validation and limits

Run fedora/test.sh with Bash, Lua, jq and Python 3. It tests a simulated compositor and checksum failure using temporary files. Run python3 fedora/audit.py inside Hyprland and inspect hyprctl configerrors. bindings.tsv records mode, modifier mask, key, keycode, description, dispatcher and flags. The mock matches 257 of 285 shortcut positions. It does not verify actions. Apple top-row events are intentionally omitted and logind handles lid switches. Remaining gaps include touchpad hardware toggles, layout and aspect switches, theme controls, emoji selection, webcam controls, sharing, transcoding and weather. Some keys now open equivalent control panels. Install optional target apps such as VoxType, T3Code, Herdr and cliamp separately if needed.

Use wev to check standard Spanish PC input, AltGr, less-than, greater-than, backslash and the º key at code 49. No Apple XKB overrides are installed. Check both DDC buses with ddcutil detect, keyboard backlight, suspend, docking, tray and the thinkpad-unsuck preset. Confirm OpenDisplay USB pairing, Wi-Fi discovery, mirror, extend, Pencil and disconnect cleanup. The sender needs a working encoder. The upstream Fedora instructions use ffmpeg-free-devel. The privileged USB controller helper is excluded. No disk, firmware or bootloader changes run automatically.
