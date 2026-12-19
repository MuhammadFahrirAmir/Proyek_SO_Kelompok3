#!/bin/sh
set -eu
TARGET_DIR="$1"

mkdir -p "${TARGET_DIR}/srv/www" "${TARGET_DIR}/srv/share/public" "${TARGET_DIR}/srv/share/upload"
mkdir -p "${TARGET_DIR}/etc/systemd/system/multi-user.target.wants"
chmod 0755 "${TARGET_DIR}/srv/www" "${TARGET_DIR}/srv/share/public"
chmod 0777 "${TARGET_DIR}/srv/share/upload"

for old_unit in smb.service smbd.service nmb.service nmbd.service winbind.service winbindd.service samba.service nginx.service; do
    rm -f "${TARGET_DIR}/etc/systemd/system/multi-user.target.wants/${old_unit}"
done

ln -sf /etc/systemd/system/nginx.service \
    "${TARGET_DIR}/etc/systemd/system/multi-user.target.wants/nginx.service"
ln -sf /etc/systemd/system/smb.service \
    "${TARGET_DIR}/etc/systemd/system/multi-user.target.wants/smb.service"
ln -sf /etc/systemd/system/arkanode-ringlog.service \
    "${TARGET_DIR}/etc/systemd/system/multi-user.target.wants/arkanode-ringlog.service"
ln -sf /etc/systemd/system/arkanode-boot.service \
    "${TARGET_DIR}/etc/systemd/system/multi-user.target.wants/arkanode-boot.service"

if [ -f "${TARGET_DIR}/usr/lib/systemd/system/systemd-networkd.service" ]; then
    ln -sf /usr/lib/systemd/system/systemd-networkd.service \
        "${TARGET_DIR}/etc/systemd/system/multi-user.target.wants/systemd-networkd.service"
fi

for s in arkanode-ringlog-ctl.sh arkanode-boot-log.sh; do
    if [ -f "${TARGET_DIR}/usr/local/bin/${s}" ]; then
        chmod 0755 "${TARGET_DIR}/usr/local/bin/${s}"
    fi
done
