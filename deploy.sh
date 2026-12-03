#!/bin/bash
# deploy.sh — обновление Habits на продакшн-сервере
# Запуск на VPS: bash /var/www/habits/deploy.sh

set -euo pipefail

HABITS_DIR="/var/www/habits"
BACKEND_DIR="$HABITS_DIR/backend"
FRONTEND_DIR="$HABITS_DIR/frontend"
ENV_FILE="$BACKEND_DIR/.env"
VENV_ACTIVATE="$BACKEND_DIR/venv/bin/activate"
NGINX_SRC="$HABITS_DIR/habits_nginx.conf"
NGINX_DST="/etc/nginx/sites-available/habits"

echo "======================================"
echo " Habits — деплой обновлений"
echo "======================================"

cd "$HABITS_DIR"

echo "[1/7] Получение кода..."
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  git fetch --all --prune
  git pull --ff-only
else
  echo "      ⚠ Не git-репозиторий — пропускаю pull"
fi

echo "[2/7] Проверка .env..."
if [ ! -f "$ENV_FILE" ]; then
  echo "      ✗ Нет $ENV_FILE"
  echo "        Скопируйте backend/.env.example → backend/.env и заполните SECRET_KEY / ALLOWED_HOSTS / VAPID_*"
  exit 1
fi

# shellcheck disable=SC1090
set -a
# Читаем ключевые переменные без source всего файла (кавычки/пробелы)
LOCAL_VAL=$(grep -E '^[[:space:]]*LOCAL=' "$ENV_FILE" | tail -n1 | cut -d= -f2- | tr -d '[:space:]"' | tr '[:upper:]' '[:lower:]' || true)
SECRET_VAL=$(grep -E '^[[:space:]]*SECRET_KEY=' "$ENV_FILE" | tail -n1 | cut -d= -f2- | tr -d '[:space:]"' || true)
ALLOWED_VAL=$(grep -E '^[[:space:]]*ALLOWED_HOSTS=' "$ENV_FILE" | tail -n1 | cut -d= -f2- | tr -d '[:space:]"' || true)
set +a

if [ "$LOCAL_VAL" != "false" ] && [ "$LOCAL_VAL" != "0" ] && [ "$LOCAL_VAL" != "no" ]; then
  echo "      ✗ LOCAL должен быть False в продакшене (сейчас: '${LOCAL_VAL:-unset}')"
  exit 1
fi
if [ -z "$SECRET_VAL" ] || [ "$SECRET_VAL" = "change-me-to-a-long-random-secret" ]; then
  echo "      ✗ Задайте надёжный SECRET_KEY в $ENV_FILE"
  exit 1
fi
if [ -z "$ALLOWED_VAL" ]; then
  echo "      ✗ Задайте ALLOWED_HOSTS в $ENV_FILE"
  exit 1
fi
echo "      ✓ .env выглядит валидно"

echo "[3/7] Backend deps + migrate + collectstatic..."
cd "$BACKEND_DIR"
if [ ! -f "$VENV_ACTIVATE" ]; then
  echo "      ✗ Нет venv: $VENV_ACTIVATE"
  exit 1
fi
# shellcheck disable=SC1090
source "$VENV_ACTIVATE"
pip install -r ../requirements.txt --quiet
python manage.py migrate --noinput
python manage.py collectstatic --noinput
echo "      ✓ Миграции и staticfiles OK"

echo "[4/7] Перезапуск Gunicorn..."
if systemctl list-unit-files | grep -q '^habits-gunicorn\.service'; then
  sudo systemctl restart habits-gunicorn
  sudo systemctl is-active --quiet habits-gunicorn && echo "      ✓ habits-gunicorn"
elif systemctl list-unit-files | grep -q '^habits\.service'; then
  sudo systemctl restart habits
  sudo systemctl is-active --quiet habits && echo "      ✓ habits"
else
  echo "      ✗ systemd-сервис gunicorn не найден"
  exit 1
fi

echo "[5/7] Сборка frontend..."
cd "$FRONTEND_DIR"
if [ -f package-lock.json ]; then
  npm ci --prefer-offline
else
  npm install
fi
npm run build
echo "      ✓ frontend/build готов"

echo "[6/7] Nginx (media через Django)..."
if [ -f "$NGINX_SRC" ]; then
  if [ -f "$NGINX_DST" ]; then
    sudo cp "$NGINX_DST" "${NGINX_DST}.bak.$(date +%Y%m%d%H%M%S)"
  fi
  sudo cp "$NGINX_SRC" "$NGINX_DST"
  if [ ! -e /etc/nginx/sites-enabled/habits ]; then
    sudo ln -sf "$NGINX_DST" /etc/nginx/sites-enabled/habits || true
  fi
  sudo nginx -t
  sudo systemctl reload nginx
  echo "      ✓ nginx обновлён и перезагружен"
else
  echo "      ⚠ $NGINX_SRC не найден — только reload"
  sudo nginx -t && sudo systemctl reload nginx
fi

echo "[7/7] Smoke-check..."
sleep 1
HTTP_CODE=$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:8000/api/ || true)
echo "      Backend /api/ → HTTP $HTTP_CODE"

echo ""
echo "======================================"
echo " Деплой завершён"
echo "======================================"
echo " Проверьте: https://self-tracker.ru/"
echo " Логи: sudo journalctl -u habits-gunicorn -n 80 --no-pager"
echo "       sudo journalctl -u habits -n 80 --no-pager"
