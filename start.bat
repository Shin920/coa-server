@echo off
rem Run in this window only (closes when window closes)
cd /d "%~dp0"
py -3 server.py %* || python server.py %*
pause
