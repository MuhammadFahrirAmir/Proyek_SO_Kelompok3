#!/bin/sh
set -eu

DEV="/dev/arkanode"
TOKEN="Kelompok3-IK25B-003"
GROUP="Kelompok 3 (IK25B)"

mkdir -p /srv/share/public /srv/share/upload /run/samba /var/lib/samba/private /var/cache/samba /var/log/samba
chown arkadmin:arkadmin /srv/share/upload 2>/dev/null || true
chmod 0775 /srv/share/upload 2>/dev/null || true

i=0
while [ ! -e "$DEV" ] && [ "$i" -lt 30 ]; do
    sleep 0.1
    i=$((i + 1))
done

if [ -e "$DEV" ]; then
    chmod 0666 "$DEV" 2>/dev/null || true
    printf 'boot-ok: %s systemd services ready (nginx + samba4)\n' "$GROUP" > "$DEV"
fi

{
    echo "Arkanode Status Snapshot"
    echo "Kelompok : $GROUP"
    echo "Token    : $TOKEN"
    echo "Kernel   : $(uname -r)"
    echo "Hostname : $(hostname)"
    echo "Uptime   : $(cat /proc/uptime 2>/dev/null || echo -)"
    echo "Web/File : nginx (:80), samba4 (:445)"
    echo "Driver   : $DEV"
} > /srv/www/status.txt
