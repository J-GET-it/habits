Write-Host "===================================================" -ForegroundColor Cyan
Write-Host "  Запуск проекта Habits (Backend + Frontend)" -ForegroundColor Cyan
Write-Host "===================================================" -ForegroundColor Cyan

$backendDir = Join-Path $PSScriptRoot "backend"
$frontendDir = Join-Path $PSScriptRoot "frontend"

Write-Host "[1/2] Запуск Django Backend на http://127.0.0.1:8000 ..." -ForegroundColor Green
Start-Process powershell -ArgumentList "-NoExit", "-Command", "Set-Location '$backendDir'; .\.venv\Scripts\python.exe manage.py runserver 127.0.0.1:8000"

Write-Host "[2/2] Запуск React Frontend на http://localhost:3000 ..." -ForegroundColor Green
Start-Process powershell -ArgumentList "-NoExit", "-Command", "Set-Location '$frontendDir'; npm.cmd start"

Write-Host "`nГотово! Серверы запущены в отдельных окнах." -ForegroundColor Yellow
Write-Host "Frontend: http://localhost:3000" -ForegroundColor White
Write-Host "API:      http://127.0.0.1:8000/api/" -ForegroundColor White
Write-Host "Admin:    http://127.0.0.1:8000/admin/" -ForegroundColor White
