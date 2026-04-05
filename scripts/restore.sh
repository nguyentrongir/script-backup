#!/bin/bash

BASE_DIR="/opt/backup-system/backups"

DATE=$1
DB_NAME=$2

if [[ -z "$DATE" || -z "$DB_NAME" ]]; then
    echo "Usage: restore.sh YYYY-MM-DD DB_NAME"
    exit 1
fi

FILE="$BASE_DIR/$DATE/${DB_NAME}.sql.gz"

if [ ! -f "$FILE" ]; then
    echo "Backup file not found!"
    exit 1
fi

CONFIG=$(find /var/www -name wp-config.php | xargs grep -l "DB_NAME.*$DB_NAME" | head -n 1)

DB_USER=$(grep "DB_USER" $CONFIG | cut -d "'" -f4)
DB_PASS=$(grep "DB_PASSWORD" $CONFIG | cut -d "'" -f4)
DB_HOST=$(grep "DB_HOST" $CONFIG | cut -d "'" -f4)

DB_HOST=${DB_HOST:-localhost}

gunzip < "$FILE" | mysql -h"$DB_HOST" -u"$DB_USER" -p"$DB_PASS" "$DB_NAME"

if [ $? -eq 0 ]; then
    echo "Restore success!"
else
    echo "Restore failed!"
fi