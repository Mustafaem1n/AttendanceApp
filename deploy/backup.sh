#!/bin/sh
# Günlük PostgreSQL yedeği (docker-compose.prod.yml → backup servisi).
#
# Her gün BACKUP_HOUR'dan (yerel saat, TZ) sonra bir kez /backups/yoklama-YYYYmmdd-HHMMSS.dump
# yazar (pg_dump özel biçim, sıkıştırılmış), BACKUP_KEEP_DAYS günden eski yedekleri siler.
# Bağlantı: PGHOST, PGUSER, PGPASSWORD, PGDATABASE ortam değişkenleri.
# BACKUP_ONCE=1 → bir yedek alıp çıkar (elle yedek / test).
set -eu

DIR=${BACKUP_DIR:-/backups}
HOUR=${BACKUP_HOUR:-3}
KEEP=${BACKUP_KEEP_DAYS:-14}

backup() {
    name="yoklama-$(date +%Y%m%d-%H%M%S).dump"
    # Yarım kalan yedek, tamamlanmış gibi görünmesin: önce geçici ada yaz.
    pg_dump --format=custom --compress=9 --no-owner --file="$DIR/.$name.tmp"
    mv "$DIR/.$name.tmp" "$DIR/$name"
    find "$DIR" -name 'yoklama-*.dump' -mtime +"$KEEP" -delete
    echo "$(date '+%F %T') yedek alındı: $name ($(du -h "$DIR/$name" | cut -f1))"
}

mkdir -p "$DIR"
if [ "${BACKUP_ONCE:-0}" = 1 ]; then
    backup
    exit 0
fi

until pg_isready -q; do sleep 5; done
echo "Yedekleme servisi: her gün saat $HOUR:00'dan sonra, $KEEP gün saklanır."
while true; do
    today=$(date +%Y%m%d)
    if [ "$(expr "$(date +%H)" + 0)" -ge "$HOUR" ] && ! ls "$DIR"/yoklama-"$today"-*.dump >/dev/null 2>&1; then
        backup || echo "$(date '+%F %T') YEDEK ALINAMADI" >&2
    fi
    sleep 600
done
