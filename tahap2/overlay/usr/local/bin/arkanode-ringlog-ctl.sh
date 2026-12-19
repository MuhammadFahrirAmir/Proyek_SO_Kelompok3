#!/bin/sh
set -eu

ACTION="${1:-start}"
BUF_SIZE="${2:-4096}"

case "$ACTION" in
    start)
        if grep -q '^arkanode_ringlog ' /proc/modules 2>/dev/null; then
            echo "[INFO] arkanode_ringlog sudah dimuat."
            exit 0
        fi
        KO=""
        for f in /lib/modules/*/updates/arkanode_ringlog.ko /lib/modules/*/extra/arkanode_ringlog.ko; do
            if [ -f "$f" ]; then
                KO="$f"
                break
            fi
        done
        if [ -z "$KO" ]; then
            echo "[ERROR] Modul arkanode_ringlog.ko tidak ditemukan."
            exit 1
        fi
        insmod "$KO" buf_size="$BUF_SIZE"
        ;;
    stop)
        if grep -q '^arkanode_ringlog ' /proc/modules 2>/dev/null; then
            rmmod arkanode_ringlog
        fi
        ;;
    *)
        echo "Pemakaian: $0 {start [buf_size]|stop}"
        exit 1
        ;;
esac
