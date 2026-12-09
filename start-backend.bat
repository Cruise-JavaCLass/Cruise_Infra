@echo off
title Cruise Infra - Full Backend Launcher
cd /d "%~dp0"

echo ==========================================================
echo  CRUISE INFRA - STARTING FULL BACKEND STACK (DOCKER)
echo ==========================================================
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0manage.ps1" up-backend
if errorlevel 1 (
    echo.
    echo [ERROR] Failed to start full backend stack.
    pause
    exit /b 1
)

echo.
echo [OK] Full backend stack is up!
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0manage.ps1" status-backend
pause
