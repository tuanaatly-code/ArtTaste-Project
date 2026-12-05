@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\save-demo.ps1"
if errorlevel 1 (
  echo.
  echo Could not save the ArtTaste Emulator data. Read the error above.
)
pause
