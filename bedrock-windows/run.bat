@echo off
rem Double-click to start the Bedrock server. Arguments are passed to run.ps1,
rem e.g. "run.bat stop" or "run.bat logs".
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run.ps1" %*
if "%~1"=="" pause
