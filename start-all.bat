@echo off
title Cruise Infra - Full Stack Launcher (API + Web + Proxy)
cd /d "%~dp0"

echo ==========================================================
echo  CRUISE INFRA - STARTING FULL STACK (DB + API + WEB)
echo ==========================================================
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0manage.ps1" up-all
if errorlevel 1 (
    echo.
    echo [ERROR] Failed to start full Cruise stack. Make sure Docker Desktop is running.
    pause
    exit /b 1
)

echo.
echo [OK] Full Cruise stack is up!
echo   - Web Portal (Nginx Proxy): http://localhost
echo   - Web Direct Port:          http://localhost:3000
echo   - API Gateway Health:       http://localhost/api/health
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0manage.ps1" status-all
pause
