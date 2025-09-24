@echo off
setlocal
REM Either omit -Root (script defaults to its own folder)...
REM powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Make_Manifest_With_Contents.ps1"

REM ...or pass it safely with a trailing dot to avoid the backslash/quote issue:
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Make_Manifest_With_Contents.ps1" -Root "%~dp0."
pause
endlocal
