@echo off
title Cruise Infra - Full Backend Stopper
cd /d "%~dp0"

echo Stopping full Cruise backend stack (DB + Redis + 5 API services)...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0manage.ps1" down-backend
pause
