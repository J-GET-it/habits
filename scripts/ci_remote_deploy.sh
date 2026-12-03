#!/bin/bash
# Запускается на VPS после того, как CI залил файлы.
# Не трогает .env, media и sqlite — только код + миграции + сервисы.
set -euo pipefail

HABITS_DIR="/var/www/habits"
BACKEND_DIR="$HABITS_DIR/backend"
VENV_ACTIVATE="$BACKEND_DIR/venv/bin/activate"
ENV_FILE="$BACKEND_DIR/.env"

echo "======================================"
echo " Habits — CI remote deploy"
echo "======================================"

if [ ! -f "$ENV_FILE" ]; then
  echo "✗ Нет $ENV_FILE — останавливаюсь"
  exit 1
fi

LOCAL_VAL=$(grep -E '^[[:space:]]*LOCAL=' "$ENV_FILE" | tail -n1 | cut -d= -f2- | tr -d '[:space:]"' | tr '[:upper:]' '[:lower:]' || true)
if [ "$LOCAL_VAL" != "false" ] && [ "$LOCAL_VAL" != "0" ] && [ "$LOCAL_VAL" != "no" ]; then
  echo "✗ LOCAL должен быть False в продакшене"
  exit 1
fi

echo "[1/5] Права на файлы..."
chown -R www-data:www-data "$HABITS_DIR"
# Вернуть безопасные права на секреты и БД
chmod 640 "$ENV_FILE" "$HABITS_DIR/.env" 2>/dev/null || true
chmod 660 "$BACKEND_DIR/db.sqlite3" 2>/dev/null || true

echo "[2/5] Python deps + migrate + collectstatic..."
cd "$BACKEND_DIR"
# shellcheck disable=SC1090
source "$VENV_ACTIVATE"
mkdir -p static assets
pip install -r ../requirements.txt --quiet
python manage.py migrate --noinput
python manage.py collectstatic --noinput
echo "      ✓ backend OK"

echo "[3/5] Restart Gunicorn..."
if systemctl list-unit-files | grep -q '^habits-gunicorn\.service'; then
  systemctl restart habits-gunicorn
  systemctl is-active --quiet habits-gunicorn
  echo "      ✓ habits-gunicorn"
elif systemctl list-unit-files | grep -q '^habits\.service'; then
  systemctl restart habits
  systemctl is-active --quiet habits
  echo "      ✓ habits"
else
  echo "✗ gunicorn unit не найден"
  exit 1
fi

echo "[4/5] Nginx..."
if [ -f "$HABITS_DIR/habits_nginx.conf" ]; then
  TS=$(date +%Y%m%d%H%M%S)
  cp /etc/nginx/sites-available/habits "/etc/nginx/sites-available/habits.bak.$TS" || true
  cp "$HABITS_DIR/habits_nginx.conf" /etc/nginx/sites-available/habits
fi
nginx -t
systemctl reload nginx
echo "      ✓ nginx"

echo "[5/5] Smoke..."
sleep 1
curl -s -o /dev/null -w "home:%{http_code}\n" -k https://127.0.0.1/ -H "Host: self-tracker.ru" || true
curl -s -o /dev/null -w "api:%{http_code}\n" https://self-tracker.ru/api/ || true
echo "DEPLOY_OK"
