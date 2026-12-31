@echo off
rem Fetches MINI-UNIX's disk for ROM bank 14, the PDP-11, and starts the simulator with it. get-unix.ps1 says how.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0get-unix.ps1" %*
if errorlevel 1 pause
