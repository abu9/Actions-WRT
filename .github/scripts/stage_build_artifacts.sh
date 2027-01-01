#!/usr/bin/env bash
set -euo pipefail

: "${TARGET:?TARGET is required}"
: "${SUBTARGET:?SUBTARGET is required}"
[[ "$TARGET" =~ ^[[:alnum:]][[:alnum:]_-]*$ && "$SUBTARGET" =~ ^[[:alnum:]][[:alnum:]_-]*$ ]] || { echo "Invalid target/subtarget." >&2; exit 1; }

BIN_DIR="${BIN_DIR:-openwrt/bin}"
OUTPUT_DIR="${OUTPUT_DIR:-${RUNNER_TEMP:-${TMPDIR:-/tmp}}/actions-wrt-artifacts}"
[[ -d "$BIN_DIR" ]] && BIN_DIR="$(cd "$BIN_DIR" && pwd -P)" || BIN_DIR=""
case "$OUTPUT_DIR" in ""|/) echo "Unsafe OUTPUT_DIR." >&2; exit 1 ;; esac
mkdir -p -- "$OUTPUT_DIR"
OUTPUT_DIR="$(cd "$OUTPUT_DIR" && pwd -P)"
[[ "$OUTPUT_DIR" != / ]] || { echo "Unsafe root OUTPUT_DIR." >&2; exit 1; }
if [[ -n "$BIN_DIR" ]]; then
  case "$OUTPUT_DIR/" in "$BIN_DIR/"*) echo "OUTPUT_DIR is inside BIN_DIR." >&2; exit 1 ;; esac
  case "$BIN_DIR/" in "$OUTPUT_DIR/"*) echo "BIN_DIR is inside OUTPUT_DIR." >&2; exit 1 ;; esac
fi

for name in firmware packages-kmods build-extras sha256sums sha256sums-sig; do
  rm -rf -- "${OUTPUT_DIR:?}/$name"
  mkdir -p -- "$OUTPUT_DIR/$name"
done

is_firmware_image() {
  case "$1" in
    *.bin|*.itb|*.ubi|*.trx|*.fip|*.img|*.fit|*.dtb|*.hex|*.rom|*.mtd|*.iso|*.vdi|*.vmdk|*.vhdx|*.squashfs|*.ext4|*.vfat|*.jffs2|*.chk|*.bin.gz|*.itb.gz|*.ubi.gz|*.trx.gz|*.fit.gz|*.img.gz|*.dtb.gz|*.squashfs.gz|*.ext4.gz|*.chk.gz|*-factory.tar|*-factory.tar.gz|*-sysupgrade.tar|*-sysupgrade.tar.gz|*-initramfs.tar|*-initramfs.tar.gz) return 0 ;;
    *) return 1 ;;
  esac
}

stage_entry() {
  local source="$1" relative="$2" category="$3"
  local destination="$OUTPUT_DIR/$category/$relative"
  if [[ -d "$source" && ! -L "$source" ]]; then
    mkdir -p -- "$destination"
  else
    mkdir -p -- "$(dirname -- "$destination")"
    cp -a -- "$source" "$destination"
  fi
}

target_root="targets/$TARGET/$SUBTARGET"
if [[ -n "$BIN_DIR" ]]; then
  while IFS= read -r -d '' source; do
    relative="${source#"$BIN_DIR"/}"
    name="${relative##*/}"
    category=""

    case "$relative" in
      targets|targets/"$TARGET"|"$target_root") continue ;;
      packages|packages/*|kmods|kmods/*|"$target_root"/packages|"$target_root"/packages/*|"$target_root"/kmods|"$target_root"/kmods/*)
        category=packages-kmods ;;
      "$target_root"/*)
        tail="${relative#"$target_root"/}"
        if [[ "$tail" == */* ]]; then
          category=build-extras
        else
          case "$name" in
            sha256sums) category=sha256sums ;;
            sha256sums.sig) category=sha256sums-sig ;;
            *-sdk-*.tar.zst) continue ;;
            config.buildinfo|feeds.buildinfo|version.buildinfo|profiles.json|*.manifest)
              [[ "$name" == Packages.manifest ]] && category=build-extras || category=firmware ;;
            *) is_firmware_image "$name" && category=firmware || category=build-extras ;;
          esac
        fi ;;
      targets/"$TARGET"/*|targets/*) category=build-extras ;;
      *)
        if [[ "$relative" == */* ]]; then
          category=build-extras
        else
          is_firmware_image "$name" && category=firmware || category=build-extras
        fi ;;
    esac
    [[ -n "$category" ]] && stage_entry "$source" "$relative" "$category"
  done < <(find "$BIN_DIR" -mindepth 1 -print0)
fi

for name in packages-kmods build-extras; do
  if [[ -z "$(find "$OUTPUT_DIR/$name" \( -type f -o -type l \) -print -quit)" ]]; then
    printf 'No %s files were produced for this build.\n' "$name" > "$OUTPUT_DIR/$name/ARTIFACT-EMPTY.txt"
  fi
done

has_files() { [[ -n "$(find "$1" \( -type f -o -type l \) -print -quit)" ]]; }
has_firmware=false has_sha256sums=false has_sha256sums_sig=false
has_files "$OUTPUT_DIR/firmware" && has_firmware=true
has_files "$OUTPUT_DIR/sha256sums" && has_sha256sums=true
has_files "$OUTPUT_DIR/sha256sums-sig" && has_sha256sums_sig=true
if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
  printf 'has_firmware=%s\nhas_sha256sums=%s\nhas_sha256sums_sig=%s\n' \
    "$has_firmware" "$has_sha256sums" "$has_sha256sums_sig" >> "$GITHUB_OUTPUT"
fi
