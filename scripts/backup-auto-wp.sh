#!/bin/bash

BASE_DIR="/opt/backup-system"
DATE=$(date +"%Y-%m-%d")
BACKUP_DIR="$BASE_DIR/backups/$DATE"
LOG_FILE="$BASE_DIR/logs/backup-$DATE.log"

SCAN_DIRS=("/var/www" "/home")

mkdir -p "$BACKUP_DIR"
mkdir -p "$BASE_DIR/logs"

send_telegram() {
    source /opt/backup-system/config/telegram.conf
    MESSAGE=$1
    curl -s -X POST "https://api.telegram.org/bot$BOT_TOKEN/sendMessage" \
        -d chat_id="$CHAT_ID" \
        -d text="$MESSAGE"
}

echo "===== AUTO BACKUP START: $(date) =====" >> $LOG_FILE

ERROR_COUNT=0

WP_CONFIGS=$(find ${SCAN_DIRS[@]} -type f -name "wp-config.php" 2>/dev/null)

for CONFIG in $WP_CONFIGS
do
    SITE_PATH=$(dirname "$CONFIG")

    DB_NAME=$(grep "DB_NAME" $CONFIG | cut -d "'" -f4)
    DB_USER=$(grep "DB_USER" $CONFIG | cut -d "'" -f4)
    DB_PASS=$(grep "DB_PASSWORD" $CONFIG | cut -d "'" -f4)
    DB_HOST=$(grep "DB_HOST" $CONFIG | cut -d "'" -f4)

    DB_HOST=${DB_HOST:-localhost}

    if [[ -z "$DB_NAME" || -z "$DB_USER" ]]; then
        echo "[SKIP] $CONFIG (missing DB info)" >> $LOG_FILE
        continue
    fi

    START_TIME=$(date +%s)

    FILE_NAME="$BACKUP_DIR/${DB_NAME}_$(basename $SITE_PATH).sql.gz"

    mysqldump -h"$DB_HOST" -u"$DB_USER" -p"$DB_PASS" "$DB_NAME" | gzip > "$FILE_NAME"

    END_TIME=$(date +%s)
    DURATION=$((END_TIME - START_TIME))

    if [ -f "$FILE_NAME" ]; then
        SIZE=$(du -h "$FILE_NAME" | cut -f1)
        echo "[SUCCESS] $DB_NAME | $SITE_PATH | Size: $SIZE | Time: ${DURATION}s" >> $LOG_FILE
    else
        echo "[ERROR] $DB_NAME | $SITE_PATH backup failed" >> $LOG_FILE
        ERROR_COUNT=$((ERROR_COUNT+1))
    fi

done

find "$BASE_DIR/backups/" -type d -mtime +5 -exec rm -rf {} \;

if [ "$ERROR_COUNT" -gt 0 ]; then
    send_telegram "🚨 Backup FAILED on $(hostname) - Errors: $ERROR_COUNT"
else
    send_telegram "✅ Backup SUCCESS on $(hostname)"
fi

echo "===== BACKUP END =====" >> $LOG_FILE