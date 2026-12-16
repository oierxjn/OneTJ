@echo off
setlocal

pwsh -NoProfile -File "%~dp0flutter_test_no_proxy.ps1" %*
exit /b %ERRORLEVEL%
