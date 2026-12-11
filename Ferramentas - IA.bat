@echo off
setlocal EnableExtensions
title FERRAMENTAS DE SUPORTE TECNICO - TI

chcp 65001 >nul

:: Eleva para administrador (net session funciona em qualquer edicao do Windows)
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo [!] Solicitando elevacao de privilegios...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

cd /d "%~dp0"
set "MOD=%~dp0Ferramentas-IA\modulos"
set "PS=powershell -NoProfile -ExecutionPolicy Bypass -File"

color 1F
mode con: cols=110 lines=48

echo.
echo  Verificando atualizacao...
%PS% "%MOD%\atualizar\Atualizar-Painel.ps1" -Checar
if errorlevel 2 (
    echo  Atualizacao encontrada. Baixando e reabrindo...
    start "Atualizar painel" powershell -NoProfile -ExecutionPolicy Bypass -File "%MOD%\atualizar\Atualizar-Painel.ps1" -Relancar
    exit
)

:MENU
cls
%PS% "%MOD%\atualizar\Mostrar-Menu.ps1" -Tela Menu
choice /c 123456789FB0 /n /m " Selecione uma opcao: "
set OP=%errorlevel%
if %OP%==12 goto SAIR
if %OP%==11 goto BAIXAR
if %OP%==1  goto WINUTILS
if %OP%==2  goto RAPHIRE_GUI
if %OP%==3  goto RAPHIRE_NOGUI
if %OP%==4  goto ATIVAR
if %OP%==5  goto DRIVERDIAG
if %OP%==6  goto REDE
if %OP%==7  goto DRIVERS
if %OP%==8  goto OTIMIZAR
if %OP%==9  goto PORTATEIS
if %OP%==10 goto FICHA
goto MENU

:: ------------------------------------------------------------- online

:INTERNET
ping -n 1 -w 2000 1.1.1.1 >nul 2>&1
if errorlevel 1 ping -n 1 -w 2000 8.8.8.8 >nul 2>&1
if errorlevel 1 (
    echo.
    echo  [!] Sem internet. Esta opcao baixa o script online.
    echo.
    pause
    exit /b 1
)
exit /b 0

:ABERTO
echo  Aberto em outra janela. Volte aqui quando terminar.
timeout /t 3 >nul
exit /b

:ATIVAR
cls
call :INTERNET || goto MENU
echo  STATUS: Microsoft Activation Scripts
START "Microsoft Activation Scripts" powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://get.activated.win | iex"
call :ABERTO
goto MENU

:WINUTILS
cls
call :INTERNET || goto MENU
echo  STATUS: Windows Utility (Chris Titus)
START "Chris Titus WinUtil" powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://christitus.com/win | iex"
call :ABERTO
goto MENU

:RAPHIRE_GUI
cls
call :INTERNET || goto MENU
echo  STATUS: Win11Debloat (Raphire) - menu interativo
START "Win11Debloat (Raphire)" powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((irm 'https://debloat.raphi.re/')))"
call :ABERTO
goto MENU

:RAPHIRE_NOGUI
cls
call :INTERNET || goto MENU
echo  STATUS: Debloat Reddit Defaults (Win11Debloat silencioso)
START "Debloat Reddit Defaults" powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((irm 'https://debloat.raphi.re/'))) -CreateRestorePoint -RunDefaults -RemoveGamingApps -DisableDVR -DisableGameBarIntegration -DisableTelemetry -DisableBing -DisableSuggestions -DisableCopilot -DisableWidgets -Silent"
call :ABERTO
goto MENU

:DRIVERDIAG
cls
call :INTERNET || goto MENU
echo  STATUS: DriverDiag
START "DriverDiag" powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((irm 'https://raw.githubusercontent.com/PatoSemP/DriverDiag/main/bootstrap.ps1')))"
call :ABERTO
goto MENU

:BAIXAR
cls
call :INTERNET || goto MENU
echo  Baixando ou corrigindo CPU-Z, GPU-Z e CrystalDiskInfo...
echo.
%PS% "%MOD%\atualizar\Baixar-Apps.ps1" -Item Faltando
echo.
pause
goto MENU

:: ------------------------------------------------------------- turbo rede

:REDE
cls
echo.
echo  ===== TURBO REDE =====
echo.
echo   [1] Status / ajustes pendentes
echo   [2] Simular (mostra o que mudaria)
echo   [3] Aplicar
echo   [4] Aplicar + plano Alto Desempenho
echo   [5] Restaurar backup deste PC
echo   [0] Voltar
echo.
choice /c 123450 /n /m " Opcao: "
set OP=%errorlevel%
if %OP%==6 goto MENU
cls
if %OP%==1 %PS% "%MOD%\rede-turbo\Turbo-Rede.ps1" -Acao Status
if %OP%==2 %PS% "%MOD%\rede-turbo\Turbo-Rede.ps1" -Acao Aplicar -Simular
if %OP%==3 %PS% "%MOD%\rede-turbo\Turbo-Rede.ps1" -Acao Aplicar
if %OP%==4 %PS% "%MOD%\rede-turbo\Turbo-Rede.ps1" -Acao Aplicar -AltoDesempenho
if %OP%==5 %PS% "%MOD%\rede-turbo\Turbo-Rede.ps1" -Acao Restaurar
echo.
pause
goto REDE

:: ------------------------------------------------------------- drivers

:DRIVERS
cls
echo.
echo  ===== DRIVERS E SAUDE DO PC =====
echo.
echo   [1] Diagnostico (nao altera nada)
echo   [2] Atualizar drivers (Windows Update + fabricante)
echo   [3] Completo (diagnostico + atualizar + diagnostico final)
echo   [4] Instalar drivers de uma pasta / pendrive
echo   [5] Backup dos drivers deste PC
echo   [6] Abrir pasta de relatorios
echo   [0] Voltar
echo.
choice /c 1234560 /n /m " Opcao: "
set OP=%errorlevel%
if %OP%==7 goto MENU
if %OP%==6 (
    if not exist "%MOD%\drivers-saude\relatorios" mkdir "%MOD%\drivers-saude\relatorios"
    start "" explorer "%MOD%\drivers-saude\relatorios"
    goto DRIVERS
)
cls
if %OP%==1 %PS% "%MOD%\drivers-saude\Drivers-Saude.ps1" -Acao Diagnostico
if %OP%==2 %PS% "%MOD%\drivers-saude\Drivers-Saude.ps1" -Acao Atualizar
if %OP%==3 %PS% "%MOD%\drivers-saude\Drivers-Saude.ps1" -Acao Completo
if %OP%==4 %PS% "%MOD%\drivers-saude\Drivers-Saude.ps1" -Acao InstalarLocal
if %OP%==5 %PS% "%MOD%\drivers-saude\Drivers-Saude.ps1" -Acao Backup
echo.
pause
goto DRIVERS

:: ------------------------------------------------------------- locais

:OTIMIZAR
cls
%PS% "%MOD%\otimizar\Otimizar-Notebook.ps1"
goto MENU

:FICHA
cls
%PS% "%MOD%\info\Info-PC.ps1"
echo.
pause
goto MENU

:PORTATEIS
cls
%PS% "%MOD%\atualizar\Mostrar-Menu.ps1" -Tela Portateis
choice /c 12340 /n /m " Opcao: "
set OP=%errorlevel%
if %OP%==5 goto MENU
if %OP%==4 (
    call :INTERNET || goto PORTATEIS
    %PS% "%MOD%\atualizar\Baixar-Apps.ps1" -Item Faltando
    echo.
    pause
    goto PORTATEIS
)
if %OP%==1 call :ABRIR_OU_BAIXAR "CPU-Z\cpuz.exe" CPUZ
if %OP%==2 call :ABRIR_OU_BAIXAR "GPU-Z\GPU-Z.exe" GPUZ
if %OP%==3 call :ABRIR_CRYSTAL
goto PORTATEIS

:ABRIR_OU_BAIXAR
if exist "%~dp0%~1" (
    start "" "%~dp0%~1"
    exit /b
)
echo  [!] Ainda nao esta no pendrive.
echo   [1] Baixar agora
echo   [0] Voltar
choice /c 10 /n /m " Opcao: "
if errorlevel 2 exit /b
call :INTERNET || exit /b
%PS% "%MOD%\atualizar\Baixar-Apps.ps1" -Item %~2
if exist "%~dp0%~1" start "" "%~dp0%~1"
exit /b

:ABRIR_CRYSTAL
if exist "%~dp0CrystalDiskInfo\DiskInfo64.exe" (
    start "" "%~dp0CrystalDiskInfo\DiskInfo64.exe"
    exit /b
)
call :ABRIR_OU_BAIXAR "CrystalDiskInfo\CrystalDiskInfo.exe" Crystal
exit /b

:ABRIR
if exist "%~1" (
    start "" "%~1"
) else (
    echo  [!] Nao encontrado: %~1
    pause
)
exit /b

:SAIR
cls
color 07
echo.
echo  Fechando o painel de suporte...
timeout /t 2 >nul
exit /b
