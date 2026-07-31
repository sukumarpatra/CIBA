@echo off
REM Double-click this to download the research page images into the folder.
REM It runs the PowerShell script sitting next to it.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Download-Research-Images.ps1"
