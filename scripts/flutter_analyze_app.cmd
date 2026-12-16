@echo off
setlocal

pwsh -NoProfile -File "%~dp0flutter_analyze_app.ps1" %*
exit /b %ERRORLEVEL%
