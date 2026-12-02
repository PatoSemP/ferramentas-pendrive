@echo off
setlocal EnableExtensions
title FERRAMENTAS DE SUPORTE TECNICO - TI ENEBRA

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

mode con: cols=74 lines=34
color 0A

:MENU
cls
echo.
echo  ╔════════════════════════════════════════════════════════════════════╗
echo  ║ PAINEL DE FERRAMENTAS - TI ENEBRA                                  ║
echo  ╠════════════════════════════════════════════════════════════════════╣
echo  ║ ONLINE (precisa de internet)                                       ║
echo  ║   [1] Chris Titus WinUtil       (GUI / tweaks / apps)              ║
echo  ║   [2] Win11Debloat (Raphire)    (menu interativo)                  ║
echo  ║   [3] Debloat Reddit Defaults   (silencioso: tira Xbox, BT ok)     ║
echo  ║   [4] Ativar Windows (MAS)                                         ║
echo  ║   [5] DriverDiag                (drivers / Catalog / OEM)          ║
echo  ║                                                                    ║
echo  ║ LOCAIS (rodam do pendrive)                                         ║
echo  ║   [6] Turbo Rede                (download / upload mais rapidos)   ║
echo  ║   [7] Drivers e Saude do PC     (atualizar / pecas com defeito)    ║
echo  ║   [8] Otimizar Notebook         (limpeza + plano de energia)       ║
echo  ║   [9] Programas portateis       (CPU-Z / GPU-Z / CrystalDisk)      ║
echo  ║   [F] Ficha do PC               (copia dados p/ chamado)           ║
echo  ║                                                                    ║
echo  ║   [U] Atualizar este painel pelo GitHub                            ║
echo  ║   [0] Sair                                                         ║
echo  ╚════════════════════════════════════════════════════════════════════╝
echo    Computador: %COMPUTERNAME%
echo.
choice /c 123456789F0U /n /m " Selecione uma opcao: "
set OP=%errorlevel%
if %OP%==12 goto ATUALIZAR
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
if %OP%==11 goto SAIR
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
echo  - Defaults do Raphire + remove Xbox/Game Bar
echo  - Telemetria, Bing, sugestoes, Copilot, Widgets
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

:ATUALIZAR
cls
call :INTERNET || goto MENU
:: O painel fecha para que o proprio .bat possa ser sobrescrito; o atualizador reabre no final.
start "Atualizar painel" powershell -NoProfile -ExecutionPolicy Bypass -File "%MOD%\atualizar\Atualizar-Painel.ps1" -Relancar
exit

:FICHA
cls
%PS% "%MOD%\info\Info-PC.ps1"
echo.
pause
goto MENU

:PORTATEIS
cls
echo.
echo  ===== PROGRAMAS PORTATEIS =====
echo.
echo   [1] CPU-Z            (processador, placa-mae, memoria)
echo   [2] GPU-Z            (placa de video)
echo   [3] CrystalDiskInfo  (saude SMART dos discos)
echo   [0] Voltar
echo.
choice /c 1230 /n /m " Opcao: "
set OP=%errorlevel%
if %OP%==4 goto MENU
if %OP%==1 call :ABRIR "%~dp0CPU-Z\cpuz.exe"
if %OP%==2 call :ABRIR "%~dp0GPU-Z\GPU-Z.exe"
if %OP%==3 call :ABRIR "%~dp0CrystalDiskInfo\DiskInfo64.exe"
goto PORTATEIS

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
color 0F
echo.
echo  Fechando o painel de suporte...
timeout /t 2 >nul
exit /b
