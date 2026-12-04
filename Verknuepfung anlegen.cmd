@echo off
rem Legt eine Verknuepfung "Software-Center" auf dem Desktop und im Startmenue an.
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "%~dp0SoftwareCenter.ps1" -CreateShortcut
