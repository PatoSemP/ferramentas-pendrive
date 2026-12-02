@echo off
setlocal
set "PS1=%~dp0Drivers-Saude.ps1"

net session >nul 2>&1
if errorlevel 1 (
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

:menu
cls
echo ==========================================
echo   Drivers e Saude do Hardware - TI Enebra
echo ==========================================
echo   1 - Diagnostico (nao altera nada)
echo   2 - Atualizar drivers (Windows Update + fabricante)
echo   3 - Completo (diagnostico + atualizar + diagnostico final)
echo   4 - Instalar drivers de uma pasta local / pendrive
echo   5 - Backup dos drivers instalados
echo   0 - Sair
echo.
choice /c 123450 /n /m "Opcao: "
set OP=%errorlevel%

if %OP%==1 powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -Acao Diagnostico
if %OP%==2 powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -Acao Atualizar
if %OP%==3 powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -Acao Completo
if %OP%==4 powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -Acao InstalarLocal
if %OP%==5 powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -Acao Backup
if %OP%==6 exit /b

echo.
pause
goto menu
