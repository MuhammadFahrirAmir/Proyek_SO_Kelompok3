# Laporan Perbandingan Ukuran Kernel — Arkanode

* **Versi Buildroot:** 2025.02.9
* **Tanggal Pengukuran:** 2026-12-19T22:19:55+08:00
* **Arsitektur / Kernel Base:** ARM64 (`qemu_aarch64_virt_defconfig`)

| Konfigurasi Kernel | Ukuran (`byte`) | Ukuran (`human`) |
| :--- | ---: | ---: |
| Bawaan (`qemu_aarch64_virt_defconfig`) | 12505600 | 12M |
| Minimal (`+ linux-arkanode.fragment`) | 11497984 | 11M |
| **Selisih (Penghematan)** | **1007616** | **8,06%** |

> Modul B3 (`arkanode_ringlog.ko`) telah di-build ulang agar cocok dengan kernel minimal final.
