@echo off
REM Opens a PowerShell session with the local ArtTaste toolchain on PATH.
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -NoExit -File "%~dp0dev.ps1"
