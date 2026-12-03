@echo off
chcp 65001 >nul
echo ===================================================
echo   Запуск проекта Habits (Backend + Frontend)
echo ===================================================

echo [1/2] Запуск Django Backend на http://127.0.0.1:8000 ...
start "Habits - Django Backend" cmd /k "cd /d %~dp0backend && .venv\Scripts\python.exe manage.py runserver 127.0.0.1:8000"

echo [2/2] Запуск React Frontend на http://localhost:3000 ...
start "Habits - React Frontend" cmd /k "cd /d %~dp0frontend && npm start"

echo.
echo ===================================================
echo   Серверы запущены в отдельных окнах:
echo   - Frontend: http://localhost:3000
echo   - API:      http://127.0.0.1:8000/api/
echo   - Admin:    http://127.0.0.1:8000/admin/
echo ===================================================
pause
