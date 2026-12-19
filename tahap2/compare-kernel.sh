#!/bin/sh
set -eu

BR_DIR="${1:-$HOME/buildroot}"
OUT_DIR="${2:-$HOME/arkanode-out}"
EXT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPORT="$EXT_DIR/docs/kernel-size-report.md"
CFG_BAK="/tmp/arkanode-config.bak.$$"
RESTORE_NEEDED=0

cleanup() {
    if [ "$RESTORE_NEEDED" -eq 1 ] && [ -f "$CFG_BAK" ]; then
        cp "$CFG_BAK" "$OUT_DIR/.config"
        echo "[WARN] Konfigurasi minimal dipulihkan karena skrip berhenti sebelum selesai."
    fi
    rm -f "$CFG_BAK"
}
trap cleanup EXIT

if [ "$(id -u)" -eq 0 ]; then
    echo "[ERROR] Dilarang menjalankan Buildroot sebagai root!"
    exit 1
fi

if [ ! -f "$OUT_DIR/images/Image" ] || [ ! -f "$OUT_DIR/.config" ]; then
    echo "[ERROR] Jalankan build penuh dulu sebelum compare-kernel.sh."
    exit 1
fi

mkdir -p "$EXT_DIR/docs"
MIN_BYTES="$(stat -c%s "$OUT_DIR/images/Image")"
MIN_HUMAN="$(ls -lhL "$OUT_DIR/images/Image" | awk '{print $5}')"
cp "$OUT_DIR/.config" "$CFG_BAK"

echo "[1/3] Ukuran kernel minimal saat ini: $MIN_BYTES byte ($MIN_HUMAN)"
echo "[2/3] Membangun kernel baseline (tanpa linux-arkanode.fragment)..."
RESTORE_NEEDED=1
sed -i 's|^BR2_LINUX_KERNEL_CONFIG_FRAGMENT_FILES=.*|BR2_LINUX_KERNEL_CONFIG_FRAGMENT_FILES=""|' "$OUT_DIR/.config"
make -C "$BR_DIR" O="$OUT_DIR" BR2_EXTERNAL="$EXT_DIR" olddefconfig
make -C "$BR_DIR" O="$OUT_DIR" BR2_EXTERNAL="$EXT_DIR" linux-dirclean linux

BASE_BYTES="$(stat -c%s "$OUT_DIR/images/Image")"
BASE_HUMAN="$(ls -lhL "$OUT_DIR/images/Image" | awk '{print $5}')"
echo "[INFO] Ukuran kernel baseline: $BASE_BYTES byte ($BASE_HUMAN)"

echo "[3/3] Memulihkan konfigurasi minimal + rebuild linux & arkanode-ringlog..."
cp "$CFG_BAK" "$OUT_DIR/.config"
RESTORE_NEEDED=0
make -C "$BR_DIR" O="$OUT_DIR" BR2_EXTERNAL="$EXT_DIR" olddefconfig
make -C "$BR_DIR" O="$OUT_DIR" BR2_EXTERNAL="$EXT_DIR" linux-dirclean arkanode-ringlog-dirclean all

MIN_CHECK_BYTES="$(stat -c%s "$OUT_DIR/images/Image")"
MIN_CHECK_HUMAN="$(ls -lhL "$OUT_DIR/images/Image" | awk '{print $5}')"

DIFF_BYTES=$((BASE_BYTES - MIN_CHECK_BYTES))
PCT="$(awk -v b="$BASE_BYTES" -v m="$MIN_CHECK_BYTES" 'BEGIN { if (b>0) printf "%.2f", ((b-m)/b)*100; else print "0.00" }')"
BR_VER="$(make -s -C "$BR_DIR" print-version 2>/dev/null || echo "tidak terdeteksi")"

cat << RPT > "$REPORT"
# Laporan Perbandingan Ukuran Kernel — Arkanode

* **Versi Buildroot:** ${BR_VER}
* **Tanggal Pengukuran:** $(date -Iseconds)
* **Arsitektur / Kernel Base:** ARM64 (\`qemu_aarch64_virt_defconfig\`)

| Konfigurasi Kernel | Ukuran (\`byte\`) | Ukuran (\`human\`) |
| :--- | ---: | ---: |
| Bawaan (\`qemu_aarch64_virt_defconfig\`) | ${BASE_BYTES} | ${BASE_HUMAN} |
| Minimal (\`+ linux-arkanode.fragment\`) | ${MIN_CHECK_BYTES} | ${MIN_CHECK_HUMAN} |
| **Selisih (Penghematan)** | **${DIFF_BYTES}** | **${PCT}%** |

> Modul B3 (\`arkanode_ringlog.ko\`) telah di-build ulang agar cocok dengan kernel minimal final.
RPT

echo "[OK] Laporan tersimpan di: $REPORT"
cat "$REPORT"
