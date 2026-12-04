@echo off
rem Startet das Software-Center (fragt nach Administratorrechten).
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0SoftwareCenter.ps1"
