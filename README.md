# disk-top

Tampilkan file & folder terbesar di satu path, dalam tabel yang enak dibaca —
wrapper `du` dengan ukuran human-readable, persentase, dan bar chart ASCII.

```text
$ disk-top -n 5 /var/log
Top 5 entri terbesar di /var/log
RANK  SIZE      PCT  BAR                             PATH
   1  2.1G    41.2%  ##############################  /var/log/journal
   2  840.5M  16.1%  ############                    /var/log/syslog.1
   3  512.0M   9.8%  #######                         /var/log/kern.log
   4  210.3M   4.0%  ###                             /var/log/auth.log
   5  96.0M    1.8%  #                               /var/log/apt
Total: 5.1G di /var/log (5 entri ditampilkan dari 42)
```

## Install

Butuh Bash + GNU `du` (sudah ada di hampir semua Linux). Tanpa dependensi lain.

```sh
git clone https://github.com/ardi969/disk-top.git
cd disk-top
chmod +x disk-top
# opsional, biar bisa dipanggil dari mana saja:
sudo ln -s "$PWD/disk-top" /usr/local/bin/disk-top
```

## Pakai

```sh
disk-top                    # top 20 di direktori saat ini
disk-top -n 10 /var/log     # top 10 di /var/log
disk-top -d 2 --files-only ~/Downloads
disk-top --min-size 100M --dirs-only /home
disk-top --exclude '*.cache' --exclude 'node_modules' ~/proyek
disk-top --sort name /etc
disk-top --json /var/log | python3 -m json.tool
```

## Opsi

| Opsi | Default | Keterangan |
| --- | --- | --- |
| `-n, --limit N` | 20 | Jumlah entri yang ditampilkan |
| `-d, --depth N` | 1 | Kedalaman pemindaian |
| `--files-only` | — | Hanya file, bukan folder |
| `--dirs-only` | — | Hanya folder, bukan file |
| `--exclude POLA` | — | Lewati path yang cocok pola (boleh diulang) |
| `--min-size SIZE` | — | Lewati entri lebih kecil dari SIZE (`512`, `1K`, `10M`, `2G`) |
| `--sort size\|name` | `size` | Urutan hasil (terbesar dulu / alfabetis) |
| `--json` | — | Output JSON, bukan tabel |
| `--color` / `--no-color` | auto | Warna ukuran (merah ≥1G, kuning ≥100M, hijau ≥10M) |
| `-h, --help` | — | Bantuan |
| `--version` | — | Versi |

## Exit code

| Kode | Arti |
| --- | --- |
| 0 | OK |
| 1 | Tidak ada entri (folder kosong atau semua terfilter) |
| 2 | Salah pakai, atau path tidak ditemukan / tidak bisa dibaca |

## Catatan

- Ukuran yang ditampilkan adalah **apparent size** (`du --bytes`), bukan
  pemakaian blok disk — jadi angka file cocok dengan `ls -l`.
- Hanya membaca; `disk-top` tidak menghapus atau mengubah apa pun.
- Entri yang tidak bisa dibaca (mis. izin ditolak) memunculkan peringatan
  di stderr, tapi pemindaian tetap jalan.
- Nama file yang mengandung newline tidak didukung (keterbatasan parsing
  output `du`).
- Symlink tidak diikuti (perilaku default `du`).

## Test

```sh
bash tests/smoke.sh   # 22 kasus, butuh python3 untuk validasi JSON
```

## Lisensi

MIT — lihat [LICENSE](LICENSE).
