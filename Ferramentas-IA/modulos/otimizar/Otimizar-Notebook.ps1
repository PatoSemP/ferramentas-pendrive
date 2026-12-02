#Requires -Version 5.1
<#
.SYNOPSIS
    Otimizacao segura para notebooks com hardware fraco.
.DESCRIPTION
    Ajusta plano de energia de forma inteligente (considera bateria/tomada),
    limpa arquivos temporarios e cache, esvazia a lixeira, compacta o
    working set de processos em segundo plano e gera um log com o resumo
    do espaco liberado.
.PARAMETER PularPontoDeRestauracao
    Nao cria um Ponto de Restauracao do Windows antes de aplicar as mudancas.
.PARAMETER ForcarAltoDesempenho
    Forca o plano de Alto Desempenho mesmo se o notebook estiver na bateria
    (nao recomendado - reduz a autonomia).
.NOTES
    Autor: Script revisado e aprimorado
    Requer: Execucao como Administrador
#>

[CmdletBinding()]
param(
    [switch]$PularPontoDeRestauracao,
    [switch]$ForcarAltoDesempenho
)

# ============================================================
# 0. ELEVACAO DE PRIVILEGIOS (ROBUSTA)
# ============================================================
function Test-IsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not (Test-IsAdmin)) {
    # $PSCommandPath pode vir vazio se o script for colado no console ou rodado via ISE.
    $scriptPath = $PSCommandPath
    if ([string]::IsNullOrWhiteSpace($scriptPath)) {
        Write-Host "Nao foi possivel localizar o caminho do script para reabrir como Administrador." -ForegroundColor Red
        Write-Host "Salve este conteudo em um arquivo .ps1 e execute-o novamente." -ForegroundColor Red
        Read-Host "Pressione ENTER para fechar"
        Exit 1
    }

    $argList = @(
        "-NoProfile",
        "-ExecutionPolicy", "Bypass",
        "-File", "`"$scriptPath`""
    )
    if ($PularPontoDeRestauracao) { $argList += "-PularPontoDeRestauracao" }
    if ($ForcarAltoDesempenho)   { $argList += "-ForcarAltoDesempenho" }

    try {
        Start-Process -FilePath "powershell.exe" -ArgumentList $argList -Verb RunAs -ErrorAction Stop
    } catch {
        Write-Host "Elevacao cancelada ou falhou: $($_.Exception.Message)" -ForegroundColor Red
        Read-Host "Pressione ENTER para fechar"
    }
    Exit
}

# ============================================================
# CONFIGURACAO DE LOG
# ============================================================
$LogDir  = Join-Path $env:ProgramData "OtimizacaoNotebook"
$LogFile = Join-Path $LogDir ("otimizacao_{0}.log" -f (Get-Date -Format "yyyyMMdd_HHmmss"))
New-Item -ItemType Directory -Path $LogDir -Force -ErrorAction SilentlyContinue | Out-Null

function Write-Log {
    param([string]$Mensagem, [string]$Cor = "White")
    Write-Host $Mensagem -ForegroundColor $Cor
    Add-Content -Path $LogFile -Value ("[{0}] {1}" -f (Get-Date -Format "HH:mm:ss"), $Mensagem) -ErrorAction SilentlyContinue
}

function Get-FolderSizeMB {
    param([string]$Path)
    if (-not (Test-Path $Path)) { return 0 }
    try {
        $bytes = (Get-ChildItem -Path $Path -Recurse -Force -ErrorAction SilentlyContinue |
                  Measure-Object -Property Length -Sum -ErrorAction SilentlyContinue).Sum
        if ($null -eq $bytes) { return 0 }
        return [math]::Round($bytes / 1MB, 2)
    } catch { return 0 }
}

Clear-Host
Write-Host "===================================================" -ForegroundColor Cyan
Write-Host "   OTIMIZACAO PARA NOTEBOOKS COM HARDWARE FRACO     " -ForegroundColor Cyan
Write-Host "===================================================" -ForegroundColor Cyan
Write-Log "Log desta execucao: $LogFile" "DarkGray"
Write-Host ""

# ============================================================
# 0.1 PONTO DE RESTAURACAO (RECOMENDADO)
# ============================================================
if (-not $PularPontoDeRestauracao) {
    Write-Log "[0/5] Criando ponto de restauracao do sistema..." "Yellow"
    try {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
        Checkpoint-Computer -Description "Antes da Otimizacao Notebook" -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop
        Write-Log "- Ponto de restauracao criado com sucesso." "Green"
    } catch {
        Write-Log "- Nao foi possivel criar o ponto de restauracao (pode estar desativado ou limitado por politica). Prosseguindo mesmo assim." "DarkYellow"
    }
    Write-Host ""
}

# ============================================================
# 1. PLANO DE ENERGIA (INTELIGENTE PARA NOTEBOOK)
# ============================================================
Write-Log "[1/5] Ajustando plano de energia..." "Yellow"
try {
    $estaNaBateria = $false
    $bateria = Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue
    if ($bateria) {
        # BatteryStatus 1 = descarregando (na bateria)
        $estaNaBateria = ($bateria.BatteryStatus -eq 1)
    }

    $AltoDesempenhoGUID = "8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c"  # Alto Desempenho
    $EquilibradoGUID    = "381b4222-f694-41f0-9685-ff5bb260df2e"  # Equilibrado

    if ($estaNaBateria -and -not $ForcarAltoDesempenho) {
        powercfg /setactive $EquilibradoGUID
        Write-Log "- Notebook detectado na BATERIA: plano Equilibrado ativado (preserva autonomia e evita superaquecimento)." "Green"
        Write-Log "  Use -ForcarAltoDesempenho para sobrepor este comportamento." "DarkGray"
    } else {
        if (-not (powercfg /list | Select-String $AltoDesempenhoGUID)) {
            powercfg /duplicateScheme $AltoDesempenhoGUID | Out-Null
        }
        powercfg /setactive $AltoDesempenhoGUID
        $motivo = if ($bateria) { "notebook conectado na tomada" } else { "nenhuma bateria detectada (desktop ou forcado)" }
        Write-Log "- Plano de Alto Desempenho ativado ($motivo)." "Green"
    }
} catch {
    Write-Log "- Falha ao ajustar plano de energia: $($_.Exception.Message)" "Red"
}
Write-Host ""

# ============================================================
# 2. LIMPEZA DE ARQUIVOS TEMPORARIOS E CACHE
# ============================================================
Write-Log "[2/5] Limpando arquivos temporarios e cache..." "Yellow"

$TempPaths = @(
    "$env:USERPROFILE\AppData\Local\Temp",
    "C:\Windows\Temp",
    "C:\Windows\SoftwareDistribution\Download",
    "$env:USERPROFILE\AppData\Local\Microsoft\Windows\Explorer"  # cache de thumbnails
)

$espacoAntes = 0
foreach ($p in $TempPaths) { $espacoAntes += (Get-FolderSizeMB -Path $p) }

$servicoWU = Get-Service -Name wuauserv -ErrorAction SilentlyContinue
if ($servicoWU) {
    try { Stop-Service -Name wuauserv -Force -ErrorAction Stop } catch {
        Write-Log "- Aviso: nao foi possivel parar o servico Windows Update (pode estar em uso)." "DarkYellow"
    }
}

foreach ($p in $TempPaths) {
    if (Test-Path $p) {
        Get-ChildItem -Path $p -Force -ErrorAction SilentlyContinue | ForEach-Object {
            Remove-Item $_.FullName -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

if ($servicoWU) {
    try { Start-Service -Name wuauserv -ErrorAction Stop } catch {
        Write-Log "- Aviso: nao foi possivel reiniciar o servico Windows Update." "DarkYellow"
    }
}

$espacoDepois = 0
foreach ($p in $TempPaths) { $espacoDepois += (Get-FolderSizeMB -Path $p) }
$liberadoTemp = [math]::Round($espacoAntes - $espacoDepois, 2)
if ($liberadoTemp -lt 0) { $liberadoTemp = 0 }

Write-Log "- Arquivos temporarios e caches limpos (~$liberadoTemp MB liberados)." "Green"
Write-Host ""

# ============================================================
# 3. LIMPEZA DA LIXEIRA
# ============================================================
Write-Log "[3/5] Esvaziando a Lixeira do Windows..." "Yellow"
try {
    Clear-RecycleBin -Force -ErrorAction Stop
    Write-Log "- Lixeira esvaziada com sucesso." "Green"
} catch {
    Write-Log "- Lixeira ja estava vazia ou nao pode ser acessada." "DarkYellow"
}
Write-Host ""

# ============================================================
# 4. COMPACTACAO DE MEMORIA (WORKING SET TRIM REAL)
# ============================================================
# Observacao tecnica: [GC]::Collect() so afeta o proprio processo PowerShell,
# nao libera RAM do sistema como um todo. Para um efeito real em hardware
# fraco, compactamos o working set de processos em segundo plano usando a
# API nativa do Windows (EmptyWorkingSet), o que forca essas paginas a
# serem re-paginadas sob demanda e reduz o consumo aparente de RAM.
Write-Log "[4/5] Compactando memoria de processos em segundo plano..." "Yellow"

$definicaoAPI = @"
using System;
using System.Runtime.InteropServices;
public class MemTrim {
    [DllImport("psapi.dll")]
    public static extern int EmptyWorkingSet(IntPtr hProcess);
}
"@

try {
    Add-Type -TypeDefinition $definicaoAPI -ErrorAction Stop

    # Processos do proprio usuario que normalmente NAO devem ser mexidos,
    # para evitar instabilidade (explorer e o proprio powershell ficam de fora
    # da lista de exclusao proposital: explorer.exe pode ser compactado com seguranca).
    $processosIgnorados = @("csrss", "wininit", "services", "lsass", "smss", "System", "Idle")

    $processosTrimados = 0
    Get-Process -ErrorAction SilentlyContinue | Where-Object {
        $_.Id -ne $PID -and ($processosIgnorados -notcontains $_.ProcessName)
    } | ForEach-Object {
        try {
            [void][MemTrim]::EmptyWorkingSet($_.Handle)
            $processosTrimados++
        } catch { }
    }

    Write-Log "- Working set compactado em $processosTrimados processo(s)." "Green"
} catch {
    Write-Log "- Nao foi possivel compactar a memoria via API nativa: $($_.Exception.Message)" "DarkYellow"
}
Write-Host ""

# ============================================================
# 5. RESUMO FINAL
# ============================================================
Write-Log "[5/5] Otimizacao concluida." "Yellow"
Write-Host ""
Write-Host "===================================================" -ForegroundColor Cyan
Write-Host "   RESUMO DA EXECUCAO                              " -ForegroundColor Cyan
Write-Host "===================================================" -ForegroundColor Cyan
Write-Host " Espaco em disco liberado (aprox.): $liberadoTemp MB" -ForegroundColor White
Write-Host " Log completo salvo em: $LogFile" -ForegroundColor White
Write-Host "===================================================" -ForegroundColor Cyan
Write-Host ""

Read-Host "Pressione ENTER para fechar esta janela..."