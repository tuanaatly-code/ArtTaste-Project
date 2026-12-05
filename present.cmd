@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\present.ps1"
if errorlevel 1 (
  echo.
  echo ArtTaste presentation launcher failed. Read the error above.
  pause
)
