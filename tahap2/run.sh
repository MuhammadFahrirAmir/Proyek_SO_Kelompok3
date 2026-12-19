#!/bin/sh
set -eu

OUT_DIR="${OUT_DIR:-$HOME/arkanode-out}"
HTTP_PORT="${HTTP_PORT:-8080}"
SMB_PORT="${SMB_PORT:-4445}"
IMG="$OUT_DIR/images/Image"
ROOTFS="$OUT_DIR/images/rootfs.ext4"
SNAP_FLAG=""

if [ "${1:-}" = "--snapshot" ]; then
    SNAP_FLAG="-snapshot"
    shift
fi

if [ ! -f "$IMG" ] || [ ! -f "$ROOTFS" ]; then
    echo "[ERROR] Artefak tidak ditemukan di $OUT_DIR/images/"
    echo "        Pastikan Image dan rootfs.ext4 sudah selesai di-build."
    exit 1
fi

echo "=== Arkanode QEMU Launcher ==="
echo "Kernel : $(ls -lhL "$IMG" | awk '{print $5, $9}')"
echo "RootFS : $(ls -lhL "$ROOTFS" | awk '{print $5, $9}')"
echo "HTTP   : http://127.0.0.1:${HTTP_PORT}  (forward ke guest :80 nginx)"
echo "SMB    : //127.0.0.1:${SMB_PORT}/public (forward ke guest :445 samba4)"
echo "Keluar : tekan Ctrl+A lalu X"
echo "=============================="

exec qemu-system-aarch64 \
    -M virt \
    -cpu cortex-a53 \
    -nographic \
    -smp 2 \
    -m 1024 \
    $SNAP_FLAG \
    -kernel "$IMG" \
    -append "rootwait root=/dev/vda console=ttyAMA0" \
    -netdev "user,id=eth0,hostfwd=tcp::${HTTP_PORT}-:80,hostfwd=tcp::${SMB_PORT}-:445" \
    -device virtio-net-device,netdev=eth0 \
    -drive "file=${ROOTFS},if=none,format=raw,id=hd0" \
    -device virtio-blk-device,drive=hd0
