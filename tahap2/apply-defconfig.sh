#!/bin/sh
set -eu

BR_DIR="${1:-$HOME/buildroot}"
OUT_DIR="${2:-$HOME/arkanode-out}"
EXT_DIR="$(cd "$(dirname "$0")" && pwd)"

if [ "$(id -u)" -eq 0 ]; then
    echo "[ERROR] Dilarang menjalankan Buildroot sebagai root!"
    exit 1
fi

if [ ! -d "$BR_DIR" ]; then
    echo "[ERROR] Direktori Buildroot tidak ditemukan: $BR_DIR"
    exit 1
fi

mkdir -p "$OUT_DIR"

echo "[1/4] Memuat qemu_aarch64_virt_defconfig..."
make -C "$BR_DIR" O="$OUT_DIR" BR2_EXTERNAL="$EXT_DIR" qemu_aarch64_virt_defconfig

echo "[2/4] Menggabungkan arkanode_features.fragment..."
"$BR_DIR/support/kconfig/merge_config.sh" -m -O "$OUT_DIR" \
    "$OUT_DIR/.config" \
    "$EXT_DIR/configs/arkanode_features.fragment"

echo "[3/4] Menjalankan olddefconfig..."
make -C "$BR_DIR" O="$OUT_DIR" BR2_EXTERNAL="$EXT_DIR" olddefconfig

echo "[CHECK] Memastikan opsi wajib tidak ter-drop Kconfig..."
for sym in \
    BR2_INIT_SYSTEMD=y \
    BR2_PACKAGE_NGINX=y \
    BR2_PACKAGE_SAMBA4=y \
    BR2_PACKAGE_CURL=y \
    BR2_PACKAGE_IPROUTE2=y \
    BR2_PACKAGE_ARKANODE_RINGLOG=y \
    BR2_PACKAGE_ARKANODE_RINGTEST=y; do
    if ! grep -q "^${sym}$" "$OUT_DIR/.config"; then
        echo "[ERROR] Opsi wajib hilang setelah olddefconfig: $sym"
        echo "        Periksa versi Buildroot LTS atau dependensi toolchain di $OUT_DIR/.config."
        exit 1
    fi
done

echo "[4/4] Menyimpan savedefconfig kelompok..."
make -C "$BR_DIR" O="$OUT_DIR" BR2_EXTERNAL="$EXT_DIR" \
    BR2_DEFCONFIG="$EXT_DIR/configs/arkanode_aarch64_defconfig" savedefconfig

echo "[OK] defconfig tersimpan di: $EXT_DIR/configs/arkanode_aarch64_defconfig"
