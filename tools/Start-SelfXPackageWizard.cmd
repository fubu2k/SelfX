@echo off
rem SelfX package wizard (window): starts tools\Wizard\SelfXWizardGui.ps1 in Windows PowerShell 5.1 with a single-threaded apartment
rem (WPF). Context: build machine, own user account (no administrator rights needed). The console version tools\New-SelfXPackage.ps1
rem stays for automation (answer file).
rem Version 1.0.0 (2026-11-27): Initial version.
rem Version 1.0.1 (2026-12-02): PSModulePath is cleared for this process before Windows PowerShell starts. Started from a PowerShell 7
rem session, this cmd.exe inherits the module path of PowerShell 7, and Windows PowerShell 5.1 then loads modules it cannot use
rem (Get-FileHash not found). Without the variable Windows PowerShell builds its default path itself (CurrentUser, AllUsers, $PSHOME).
rem setlocal keeps the change in this process; nothing is written to the machine or the user settings.
setlocal
set "PSModulePath="
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0Wizard\SelfXWizardGui.ps1"
exit /b %ERRORLEVEL%
