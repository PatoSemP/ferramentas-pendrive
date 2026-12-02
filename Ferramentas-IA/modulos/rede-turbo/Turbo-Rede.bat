@echo off
setlocal
set "PS1=%~dp0Turbo-Rede.ps1"

net session >nul 2>&1
if errorlevel 1 (
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

:menu
cls
echo ==========================================
echo   Turbo Rede - TI Enebra
echo ==========================================
echo   1 - Ver status / ajustes pendentes
echo   2 - Simular (mostra o que seria alterado)
echo   3 - Aplicar ajustes
echo   4 - Aplicar ajustes + plano Alto Desempenho
echo   5 - Restaurar ultimo backup
echo   0 - Sair
echo.
choice /c 123450 /n /m "Opcao: "
set OP=%errorlevel%

if %OP%==1 powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -Acao Status
if %OP%==2 powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -Acao Aplicar -Simular
if %OP%==3 powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -Acao Aplicar
if %OP%==4 powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -Acao Aplicar -AltoDesempenho
if %OP%==5 powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" -Acao Restaurar
if %OP%==6 exit /b

echo.
pause
goto menu
