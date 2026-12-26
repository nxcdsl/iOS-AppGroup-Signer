@echo off
rem Normalize exactly one UTF-8 BOM for Windows PowerShell 5.1.
powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command "$p='%~dp0Signer.ps1'; $c=[IO.File]::ReadAllText($p).TrimStart([char]0xFEFF); [IO.File]::WriteAllText($p,$c,(New-Object System.Text.UTF8Encoding($true)))"
start "" powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0Signer.ps1"
