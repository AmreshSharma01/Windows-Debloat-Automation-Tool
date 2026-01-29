@echo off
set "SCRIPT=%~dp0WindowsOSDebloat.ps1"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%"
pause
