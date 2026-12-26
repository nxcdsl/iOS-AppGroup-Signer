@echo off
rem Normalize exactly one UTF-8 BOM for Windows PowerShell 5.1 and use a generic shortcut name.
powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command "$p='%~dp0Signer.ps1'; $c=[IO.File]::ReadAllText($p).TrimStart([char]0xFEFF); [IO.File]::WriteAllText($p,$c,(New-Object System.Text.UTF8Encoding($true))); $desktop=[Environment]::GetFolderPath('Desktop'); $old=Join-Path $desktop 'GestaltX 签名工具.lnk'; $new=Join-Path $desktop 'iOS AppGroup 签名工具.lnk'; if ((Test-Path -LiteralPath $old) -and -not (Test-Path -LiteralPath $new)) { Rename-Item -LiteralPath $old -NewName 'iOS AppGroup 签名工具.lnk' }"
start "" powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0Signer.ps1"
