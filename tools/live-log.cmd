@echo off
rem Double-click: live log of both AIs (this PC's AI live, the other through GitHub).
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0live-log.ps1" %*
