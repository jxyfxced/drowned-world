@echo off
rem Double-click: starts the talk page and opens it in Edge (mic works in Edge/Chrome).
cd /d %~dp0\..\..
start "" msedge http://127.0.0.1:8766
python tools\talk\talk.py
