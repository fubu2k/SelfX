@echo off
rem SelfX package wizard (window): starts tools\Wizard\SelfXWizardGui.ps1 with a single-threaded apartment (WPF) in PowerShell 7 when
rem it is installed in its folder under %ProgramFiles%, else in Windows PowerShell 5.1.
rem Context: build machine, own user account (no administrator rights needed). The console version tools\New-SelfXPackage.ps1 stays for automation
rem (answer file).
rem Version 1.0.0 (2026-11-27): Initial version.
rem Version 1.0.1 (2026-12-02): PSModulePath is cleared for this process before Windows PowerShell starts. Started from a PowerShell 7
rem session, this cmd.exe inherits the module path of PowerShell 7, and Windows PowerShell 5.1 then loads modules it cannot use
rem (Get-FileHash not found). Without the variable Windows PowerShell builds its default path itself (CurrentUser, AllUsers, $PSHOME).
rem setlocal keeps the change in this process; nothing is written to the machine or the user settings.
rem Version 1.1.0 (2026-12-02): B14: PowerShell 7 is preferred (the dark title bar needs SelfXNative.dll, which loads only there). It is taken from its
rem fixed folder under %ProgramFiles% only, never from the search path (a folder a user can write); without it the start falls back to Windows
rem PowerShell 5.1 as before (the title bar then keeps the colors of Windows).
rem Version 1.2.0 (2026-12-09): The window starts with start "" and a hidden console (-WindowStyle Hidden); this cmd.exe ends at once, so
rem no empty console window stays open next to the wizard. The window shows its own errors; the exit code of the wizard is no longer passed on.
setlocal
set "PSModulePath="
if not exist "%ProgramFiles%\PowerShell\7\pwsh.exe" goto windowspowershell
start "" "%ProgramFiles%\PowerShell\7\pwsh.exe" -NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File "%~dp0Wizard\SelfXWizardGui.ps1"
exit /b 0
:windowspowershell
start "" "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File "%~dp0Wizard\SelfXWizardGui.ps1"
exit /b 0
