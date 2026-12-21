#!/usr/bin/env bash
# Build only. No programmer access, automatic package installation or boot changes.
set -euo pipefail
umask 077
die() { echo "$*" >&2; exit 1; }
usage='libreboot.sh [plan|prepare|check|build] [daily|tb-test]'
action=${1:-plan}
profile=${2:-daily}
(( $# <= 2 )) || die "$usage"
case "$profile" in
  daily) tag=26.11rev4; commit=cc6fae0a3ab1c985fff3c2412ec28ef5ad5758b5 ;;
  tb-test)
    tag=26.11rev3; commit=e88c56a8a59d0962d2ae4729ae0e0db7b5f57e05
    echo 'Experimental Thunderbolt PCIe. S3 resume may fail.' >&2 ;;
  *) die "$usage" ;;
esac
board=lenovo_thinkpad_t480s_16mb
root=${LIBREBOOT_WORK:-$HOME/Work/libreboot-t480s}
[[ $root == /* && $root != *[[:space:]]* ]] || die 'Use an absolute build path without spaces.'
dir=$root/$tag
printf '%s %s\n%s\n%s\n' "$tag" "$commit" "$board" "$dir"
case "$action" in
  plan) exit 0 ;;
  prepare)
    mkdir -p "$root"
    [[ ! -e $dir ]] || die 'Directory exists. Use check or choose another LIBREBOOT_WORK.'
    git clone --depth 1 --branch "$tag" https://codeberg.org/libreboot/lbmk.git "$dir" ;;
  check|build) ;;
  *) die "$usage" ;;
esac
cd "$dir"
[[ $(git rev-parse --show-toplevel) == "$(pwd -P)" && $(git rev-parse HEAD) == "$commit" ]] || die 'Unexpected checkout.'
changes=$(git status --porcelain --untracked-files=all --ignored)
[[ -z $changes ]] || die 'Use a pristine source tree and keep outputs separate.'
cfg=config/module/coreboot
grep -qx CONFIG_BOARD_LENOVO_T480S=y "$cfg/$board/config/libgfxinit_corebootfb" || die 'Wrong model.'
patches=$cfg/default/patches
revert=$patches/0084-Revert-mb-lenovo-sklkbl_thinkpad-Enable-TBT-support-.patch
if [[ $profile == daily ]]; then
  [[ -f $revert ]] || die 'Missing Thunderbolt revert.'
else
  [[ ! -e $revert && -f $patches/0086-drivers-intel-dtbt-Wake-Thunderbolt-bridges-from-D3h.patch &&
    -f $patches/0086-drivers-intel-dtbt-Wait-for-the-topology-before-enum.patch ]] || die 'Unexpected Thunderbolt patches.'
fi
if [[ $action != build ]]; then
  echo 'Source checks passed. Available dependency profiles:'
  ls config/dependencies
  exit 0
fi
(( EUID != 0 )) || die 'Build as a normal user.'
[[ ${XBMK_MAC:-} =~ ^[[:xdigit:]][02468aAcCeE](:[[:xdigit:]]{2}){5}$ && $XBMK_MAC != 00:00:00:00:00:00 ]] ||
  die 'Set XBMK_MAC to the original wired Ethernet MAC.'
unset XBMK_RELEASE
./mk -b coreboot "$board"
shopt -s nullglob
archives=(bin/*_"$board".tar.xz)
(( ${#archives[@]} == 1 )) || die 'Expected a single board archive.'
listing=$(tar -tJf "${archives[0]}")
rom=$(grep -E "(^|/)uefi_edk2_${board}_[^/]+[.]rom$" <<<"$listing") || die 'Missing EDK2 image.'
[[ $rom != *$'\n'* ]] || die 'Ambiguous image.'
size=$(tar -xOJf "${archives[0]}" -- "$rom" | wc -c)
(( size == 16777216 )) || die 'Unexpected system ROM size.'
sha256sum "${archives[0]}" | tee bin/T480s.sha256
printf 'Candidate only: %s\nVerify firmware contents, MAC and recovery plan before use.\n' "$rom"
