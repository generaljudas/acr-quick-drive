@echo off
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0Timing-Drive.ps1" -Drive
pause
