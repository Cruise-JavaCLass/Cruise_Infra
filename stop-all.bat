@echo off
title Cruise Infra - Full Stack Stopper
cd /d "%~dp0"

echo Stopping full Cruise stack (DB + Redis + 5 API services + Web + Proxy)...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0manage.ps1" down-all
pause
