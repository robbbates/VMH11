@echo off
rem Starts the simulator, with your own files from the folder VMH11-files beside this repository. start.ps1 says how.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0start.ps1" %*
if errorlevel 1 pause
