# Arkanode — Tahap 2 (Kelompok 3 IK25B: Server Web/File Ringan)

Sistem Linux minimal berbasis **Buildroot** (`BR2_EXTERNAL=ARKANODE_EXT`), arsitektur **ARM64**, init **systemd**, dilengkapi **nginx** (:80), **Samba4** (:445), **curl**, **iproute2**, serta modul kernel **B3** *character device ring buffer log* (`/dev/arkanode`) dan program uji user-space `arkanode-ringtest`.

* **Token Wajib:** `Kelompok3-IK25B-003`
* **User Non-Root:** `arkadmin` (home `/srv/share`)

## Cara Build dari Nol (Non-Root)

1. Pastikan Buildroot LTS sesuai arahan dosen tersedia di `~/buildroot`.
2. Jalankan:
   ```bash
   ./tahap2/apply-defconfig.sh ~/buildroot ~/arkanode-out
   make -C ~/buildroot O=~/arkanode-out BR2_EXTERNAL="$(pwd)/tahap2" -j"$(nproc)"
   ./tahap2/verify-arkanode.sh
   ./tahap2/compare-kernel.sh ~/buildroot ~/arkanode-out
   ./tahap2/run.sh
   ```
   (Untuk konfigurasi kernel interaktif bila diminta saat demo: `make -C ~/buildroot O=~/arkanode-out BR2_EXTERNAL="$(pwd)/tahap2" linux-menuconfig`.)

## Pengujian di Dalam QEMU

* Login `root` (password `root`) atau `arkadmin`.
* Cek init & layanan: `systemctl status nginx smb arkanode-ringlog arkanode-boot`
* Cek HTTP: `cekweb` (atau buka `http://127.0.0.1:8080` di browser host)
* Cek Samba: `ceksmb` (atau dari host Linux: `smbclient -L //127.0.0.1 -p 4445 -N`)
* Cek port terbuka: `cekport` (`ss -tuln`) — diharapkan `:80` & `:445`
* Cek B3 ring buffer: `ceklog`, `ujilog`, `arkanode-ringtest -f` (tes wrap-around)
* Uji unload/load dinamis: `systemctl stop arkanode-ringlog && lsmod && /usr/local/bin/arkanode-ringlog-ctl.sh start 512`
* Jika butuh akun Samba terautentikasi saat demo: `smbpasswd -a arkadmin`
