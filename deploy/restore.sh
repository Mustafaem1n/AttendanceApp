#!/bin/sh
# Yedekten geri yükleme. Sunucuda, depo kök dizininde:
#
#   docker compose -f docker-compose.prod.yml stop api
#   docker compose -f docker-compose.prod.yml run --rm --entrypoint /restore.sh backup \
#       /backups/yoklama-....dump
#   docker compose -f docker-compose.prod.yml start api
#
# Veritabanındaki mevcut tablolar silinip yedektekiyle değiştirilir.
set -eu

file=${1:?Kullanım: restore.sh /backups/yoklama-YYYYmmdd-HHMMSS.dump}
[ -f "$file" ] || { echo "Dosya yok: $file" >&2; exit 1; }

pg_restore --clean --if-exists --no-owner --exit-on-error --single-transaction \
    --dbname="$PGDATABASE" "$file"
echo "Geri yüklendi: $file"
