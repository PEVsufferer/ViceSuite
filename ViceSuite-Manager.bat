@echo off
rem ViceSuite Manager launcher: runs ViceSuite-Manager.ps1 from this folder without changing the execution policy.
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0ViceSuite-Manager.ps1" %*
if errorlevel 1 if "%~1"=="" pause
