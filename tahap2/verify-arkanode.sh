#!/bin/sh
set -eu

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
EXPECTED_TOKEN="Kelompok3-IK25B-003"
EXPECTED_DEV="arkanode"
PASS=0
FAIL=0

check_file() {
    if [ -f "$REPO_ROOT/$1" ]; then
        echo "[OK]   $1"
        PASS=$((PASS + 1))
    else
        echo "[FAIL] $1 (hilang)"
        FAIL=$((FAIL + 1))
    fi
}

check_exec() {
    if [ -x "$REPO_ROOT/$1" ]; then
        echo "[OK]   exec $1"
    else
        echo "[FAIL] $1 tidak executable (chmod +x)"
        FAIL=$((FAIL + 1))
    fi
}

for f in \
    .gitignore \
    .gitattributes \
    tahap2/external.desc \
    tahap2/external.mk \
    tahap2/Config.in \
    tahap2/configs/linux-arkanode.fragment \
    tahap2/configs/arkanode_features.fragment \
    tahap2/apply-defconfig.sh \
    tahap2/overlay/etc/hostname \
    tahap2/overlay/etc/issue \
    tahap2/overlay/etc/motd \
    tahap2/overlay/etc/profile.d/arkanode.sh \
    tahap2/overlay/etc/systemd/network/10-eth.network \
    tahap2/users_table.txt \
    tahap2/post-build.sh \
    tahap2/overlay/etc/nginx/nginx.conf \
    tahap2/overlay/srv/www/index.html \
    tahap2/overlay/etc/samba/smb.conf \
    tahap2/overlay/srv/share/public/README.txt \
    tahap2/overlay/usr/local/bin/arkanode-ringlog-ctl.sh \
    tahap2/overlay/etc/systemd/system/nginx.service \
    tahap2/overlay/etc/systemd/system/smb.service \
    tahap2/overlay/etc/systemd/system/arkanode-ringlog.service \
    tahap2/overlay/etc/systemd/system/arkanode-boot.service \
    tahap2/overlay/etc/udev/rules.d/99-arkanode-ringlog.rules \
    tahap2/overlay/usr/local/bin/arkanode-boot-log.sh \
    tahap2/package/arkanode-ringlog/Config.in \
    tahap2/package/arkanode-ringlog/arkanode-ringlog.mk \
    tahap2/package/arkanode-ringlog/src/Kbuild \
    tahap2/package/arkanode-ringlog/src/arkanode_cfg.h \
    tahap2/package/arkanode-ringlog/src/arkanode_ringlog.c \
    tahap2/package/arkanode-ringtest/Config.in \
    tahap2/package/arkanode-ringtest/arkanode-ringtest.mk \
    tahap2/package/arkanode-ringtest/src/arkanode_test_cfg.h \
    tahap2/package/arkanode-ringtest/src/arkanode_ringtest.c \
    tahap2/compare-kernel.sh \
    tahap2/run.sh \
    tahap2/verify-arkanode.sh \
    tahap2/README.md; do
    check_file "$f"
done

for s in \
    tahap2/apply-defconfig.sh \
    tahap2/post-build.sh \
    tahap2/overlay/usr/local/bin/arkanode-ringlog-ctl.sh \
    tahap2/overlay/usr/local/bin/arkanode-boot-log.sh \
    tahap2/compare-kernel.sh \
    tahap2/run.sh \
    tahap2/verify-arkanode.sh; do
    check_exec "$s"
done

for t in \
    tahap2/overlay/etc/issue \
    tahap2/package/arkanode-ringlog/src/arkanode_cfg.h \
    tahap2/package/arkanode-ringtest/src/arkanode_test_cfg.h; do
    if grep -qF "$EXPECTED_TOKEN" "$REPO_ROOT/$t"; then
        echo "[OK]   token cocok di $t"
    else
        echo "[FAIL] token tidak ditemukan di $t"
        FAIL=$((FAIL + 1))
    fi
done

for d in \
    tahap2/package/arkanode-ringlog/src/arkanode_cfg.h \
    tahap2/package/arkanode-ringtest/src/arkanode_test_cfg.h; do
    if grep -qF "$EXPECTED_DEV" "$REPO_ROOT/$d"; then
        echo "[OK]   device /dev/$EXPECTED_DEV cocok di $d"
    else
        echo "[FAIL] device /dev/$EXPECTED_DEV tidak cocok di $d"
        FAIL=$((FAIL + 1))
    fi
done

echo "=== Ringkasan: $PASS berkas wajib OK, $FAIL gagal ==="
[ "$FAIL" -eq 0 ]
