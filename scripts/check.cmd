@echo off
REM Runs Python and Flutter checks with a process-scoped execution policy.
powershell -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0check.ps1"
