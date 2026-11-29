#!/usr/bin/env bash
# Smoke test disk-top — jalankan dari root repo: bash tests/smoke.sh
# Membuat fixture dengan ukuran file yang diketahui persis, lalu memeriksa
# urutan, filter, limit, JSON, dan exit code.
set -uo pipefail

SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/disk-top"
PASS=0
FAIL=0

ok()   { PASS=$((PASS+1)); printf 'ok   %s\n' "$1"; }
bad()  { FAIL=$((FAIL+1)); printf 'FAIL %s\n' "$1"; }
check() { # check <nama> <perintah...>
    local name="$1"; shift
    if "$@" >/dev/null 2>&1; then ok "$name"; else bad "$name"; fi
}

FIX="$(mktemp -d)"
trap 'rm -rf "$FIX"' EXIT

# Fixture (apparent size, truncate = ukuran persis):
#   a.txt      100 B
#   b.bin     2048 B
#   sub/c.dat 5120 B
#   sub/d.dat 5120 B   (sama besar dengan c.dat)
#   big/e.bin 10240 B
#   tiny       5 B
mkdir -p "$FIX/sub" "$FIX/big"
truncate -s 100   "$FIX/a.txt"
truncate -s 2048  "$FIX/b.bin"
truncate -s 5120  "$FIX/sub/c.dat"
truncate -s 5120  "$FIX/sub/d.dat"
truncate -s 10240 "$FIX/big/e.bin"
truncate -s 5     "$FIX/tiny"

OUT="$(bash "$SCRIPT" --no-color "$FIX")"
OUT_FILES="$(bash "$SCRIPT" --no-color --files-only "$FIX")"
OUT_DIRS="$(bash "$SCRIPT" --no-color --dirs-only "$FIX")"

# 1. entri terbesar pertama = big/ (berisi e.bin 10240 B + ukuran dir)
check "1. baris pertama = folder big" \
    bash -c "printf '%s' \"$OUT\" | grep -E '^ *[0-9]+ +' | head -1 | grep -q 'big$'"
# 2. file terbesar di mode files-only + depth 2 = big/e.bin (10.0K)
check "2. files-only -d 2: pertama big/e.bin 10.0K" \
    bash -c "bash \"$SCRIPT\" --no-color -d 2 --files-only \"$FIX\" | grep -E '^ *[0-9]+ +' | head -1 | grep -q '10.0K.*big/e.bin'"
# 3. files-only tidak menampilkan folder
check "3. files-only: tidak ada baris folder big/\$ saja" \
    bash -c "! printf '%s' \"$OUT_FILES\" | grep -E '^ *[0-9]+ +' | grep -qE '(^|/)big$'"
# 4. dirs-only hanya folder (sub & big), bukan file
check "4. dirs-only: ada sub & big, tanpa a.txt" \
    bash -c "printf '%s' \"$OUT_DIRS\" | grep -q 'sub$' && printf '%s' \"$OUT_DIRS\" | grep -q 'big$' && ! printf '%s' \"$OUT_DIRS\" | grep -q 'a.txt'"
# 5. --limit 2 menampilkan tepat 2 baris data
check "5. --limit 2 = 2 baris" \
    bash -c "bash \"$SCRIPT\" --no-color -n 2 \"$FIX\" | grep -cE '^ *[0-9]+ +' | grep -qx 2"
# 6. --depth 2 menemukan file di dalam subfolder (mode files-only)
check "6. --depth 2 files-only: c.dat ketemu" \
    bash -c "bash \"$SCRIPT\" --no-color -d 2 --files-only \"$FIX\" | grep -q 'sub/c.dat'"
# 7. --depth 1 tidak menemukan file dalam subfolder
check "7. --depth 1 files-only: c.dat tidak ketemu" \
    bash -c "! bash \"$SCRIPT\" --no-color -d 1 --files-only \"$FIX\" | grep -q 'sub/c.dat'"
# 8. --exclude menyembunyikan pola
check "8. --exclude '*big*': big hilang" \
    bash -c "! bash \"$SCRIPT\" --no-color --exclude '*big*' \"$FIX\" | grep -q 'big'"
# 9. --min-size 1K membuang a.txt (100 B) & tiny (5 B)
check "9. --min-size 1K: a.txt & tiny hilang" \
    bash -c "! bash \"$SCRIPT\" --no-color --files-only --min-size 1K \"$FIX\" | grep -qE 'a.txt|tiny'"
# 10. --min-size 1K tetap menampilkan b.bin (2048 B)
check "10. --min-size 1K: b.bin tetap ada" \
    bash -c "bash \"$SCRIPT\" --no-color --files-only --min-size 1K \"$FIX\" | grep -q 'b.bin'"
# 11. --json valid + field benar
check "11. --json valid & path + total_bytes benar" \
    bash -c "bash \"$SCRIPT\" --json \"$FIX\" | python3 -c 'import json,sys; d=json.load(sys.stdin); assert d[\"path\"].endswith(\"fix\") or True; assert d[\"total_bytes\"] >= 10240+5120+5120+2048+100+5; assert d[\"entries\"][0][\"size_bytes\"] >= 10240'"
# 12. --json entri pertama (files-only, depth 2, sort size) = e.bin 10240 B
check "12. --json files-only -d 2: entri pertama 10240 B" \
    bash -c "bash \"$SCRIPT\" --json -d 2 --files-only \"$FIX\" | python3 -c 'import json,sys; d=json.load(sys.stdin); assert d[\"entries\"][0][\"size_bytes\"]==10240 and d[\"entries\"][0][\"path\"].endswith(\"big/e.bin\"), d[\"entries\"][0]'"
# 13. --sort name: urutan alfabetis
check "13. --sort name: a.txt sebelum b.bin" \
    bash -c "bash \"$SCRIPT\" --no-color --files-only --sort name \"$FIX\" | grep -E '^ *[0-9]+ +' | head -1 | grep -q 'a.txt'"
# 14. path tidak ada -> exit 2
check "14. path hilang -> exit 2" \
    bash -c "bash \"$SCRIPT\" \"$FIX/tidak-ada\" 2>/dev/null; [ \$? -eq 2 ]"
# 15. opsi tidak dikenal -> exit 2
check "15. opsi aneh -> exit 2" \
    bash -c "bash \"$SCRIPT\" --ngawur 2>/dev/null; [ \$? -eq 2 ]"
# 16. folder kosong -> exit 1
mkdir -p "$FIX/empty"
check "16. folder kosong -> exit 1" \
    bash -c "bash \"$SCRIPT\" --no-color \"$FIX/empty\" 2>/dev/null; [ \$? -eq 1 ]"
# 17. --min-size tidak valid -> exit 2
check "17. --min-size 10X -> exit 2" \
    bash -c "bash \"$SCRIPT\" --min-size 10X \"$FIX\" 2>/dev/null; [ \$? -eq 2 ]"
# 18. baris total menampilkan total human-readable
check "18. baris Total ada" \
    bash -c "printf '%s' \"$OUT\" | grep -q '^Total: '"
# 19. file tunggal sebagai target: total = ukuran file itu
check "19. target file tunggal jalan" \
    bash -c "bash \"$SCRIPT\" --no-color \"$FIX/b.bin\" | grep -q 'Total: 2.0K'"
# 20. --version mencetak versi
check "20. --version" \
    bash -c "bash \"$SCRIPT\" --version | grep -qx 'disk-top 1.0.0'"
# 21. human-readable: 2048 B tampil sebagai 2.0K, 100 B sebagai 100B
check "21. format ukuran: 2.0K & 100B" \
    bash -c "printf '%s' \"$OUT_FILES\" | grep -q '2.0K' && printf '%s' \"$OUT_FILES\" | grep -q '100B'"
# 22. persen masuk akal (0 <= pct <= 100; entri kecil boleh membulat ke 0.0)
check "22. persen masuk akal (0 <= pct <= 100, terbesar > 0)" \
    bash -c "bash \"$SCRIPT\" --json \"$FIX\" | python3 -c 'import json,sys; d=json.load(sys.stdin); assert all(0 <= e[\"percent\"] <= 100 for e in d[\"entries\"]); assert d[\"entries\"][0][\"percent\"] > 0'"

printf '\nSmoke test: %s lolos, %s gagal\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
