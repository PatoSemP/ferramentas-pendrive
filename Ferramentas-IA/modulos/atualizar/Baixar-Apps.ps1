<#
.SYNOPSIS
    Baixa para o pendrive os programas e scripts que o painel usava so online.
    Nao apaga o que ja existe. So grava de novo se -Forcar.
#>
param(
    [ValidateSet('WinUtil', 'Debloat', 'DriverDiag', 'CPUZ', 'GPUZ', 'Crystal', 'Faltando')]
    [string]$Item = 'Faltando',
    [switch]$Forcar
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Raiz = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$Locais = Join-Path $Raiz 'Ferramentas-IA\locais'
New-Item -ItemType Directory -Path $Locais -Force | Out-Null

function Escrever([string]$Texto, [string]$Cor = 'Gray') { Write-Host $Texto -ForegroundColor $Cor }

function Baixar([string]$Url, [string]$Destino) {
    Escrever "  $($Url.Split('?')[0])" 'DarkGray'
    Invoke-WebRequest -Uri $Url -OutFile $Destino -UseBasicParsing -Headers @{ 'User-Agent' = 'Ferramentas-IA' }
}

function Garantir([string]$Destino, [scriptblock]$Acao) {
    if ((Test-Path $Destino) -and -not $Forcar) {
        Escrever "  ja esta no pendrive" 'Green'
        return
    }
    & $Acao
    if (-not (Test-Path $Destino)) { throw "nao gravou $Destino" }
    Escrever "  salvo" 'Green'
}

function Expandir-Onde([string]$Zip, [string]$Pasta, [string]$Exe) {
    $tmp = Join-Path $env:TEMP ("fx-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Path $tmp -Force | Out-Null
    try {
        Expand-Archive -Path $Zip -DestinationPath $tmp -Force
        $achado = Get-ChildItem $tmp -Recurse -Filter $Exe -File | Select-Object -First 1
        if (-not $achado) { throw "o zip nao contem $Exe" }
        New-Item -ItemType Directory -Path $Pasta -Force | Out-Null
        Copy-Item $achado.FullName (Join-Path $Pasta $Exe) -Force
    } finally {
        Remove-Item $tmp, $Zip -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Get-CpuZ {
    $html = (Invoke-WebRequest 'https://www.cpuid.com/softwares/cpu-z.html' -UseBasicParsing).Content
    $m = [regex]::Match($html, 'https://download\.cpuid\.com/cpu-z/cpu-z_[0-9.]+-en\.zip')
    if (-not $m.Success) { throw 'link do CPU-Z nao encontrado' }
    $zip = Join-Path $env:TEMP 'cpu-z.zip'
    Baixar $m.Value $zip
    Expandir-Onde $zip (Join-Path $Raiz 'CPU-Z') 'cpuz.exe'
}

function Get-GpuZ {
    $html = (Invoke-WebRequest 'https://www.techpowerup.com/download/techpowerup-gpu-z/' -UseBasicParsing -Headers @{ 'User-Agent' = 'Ferramentas-IA' }).Content
    $m = [regex]::Match($html, 'https://[^"''\s]+GPU-Z[^"''\s]+\.exe')
    if (-not $m.Success) { throw 'link do GPU-Z nao encontrado' }
    $pasta = Join-Path $Raiz 'GPU-Z'
    New-Item -ItemType Directory -Path $pasta -Force | Out-Null
    Baixar $m.Value (Join-Path $pasta 'GPU-Z.exe')
}

function Get-Crystal {
    $rel = Invoke-RestMethod 'https://api.github.com/repos/hiromu-y/CrystalDiskInfo/releases/latest' -Headers @{ 'User-Agent' = 'Ferramentas-IA' }
    $asset = $rel.assets | Where-Object { $_.name -match '\.zip$' -and $_.name -notmatch 'Source' } | Select-Object -First 1
    if (-not $asset) { throw 'zip do CrystalDiskInfo nao encontrado' }
    $zip = Join-Path $env:TEMP 'crystal.zip'
    Baixar $asset.browser_download_url $zip
    Expandir-Onde $zip (Join-Path $Raiz 'CrystalDiskInfo') 'DiskInfo64.exe'
}

$passos = [ordered]@{
    WinUtil    = { Garantir (Join-Path $Locais 'WinUtil.ps1') { Baixar 'https://christitus.com/win' (Join-Path $Locais 'WinUtil.ps1') } }
    Debloat    = { Garantir (Join-Path $Locais 'Win11Debloat.ps1') { Baixar 'https://debloat.raphi.re/' (Join-Path $Locais 'Win11Debloat.ps1') } }
    DriverDiag = { Garantir (Join-Path $Locais 'DriverDiag.ps1') { Baixar 'https://raw.githubusercontent.com/PatoSemP/DriverDiag/main/bootstrap.ps1' (Join-Path $Locais 'DriverDiag.ps1') } }
    CPUZ       = { Garantir (Join-Path $Raiz 'CPU-Z\cpuz.exe') { Get-CpuZ } }
    GPUZ       = { Garantir (Join-Path $Raiz 'GPU-Z\GPU-Z.exe') { Get-GpuZ } }
    Crystal    = { Garantir (Join-Path $Raiz 'CrystalDiskInfo\DiskInfo64.exe') { Get-Crystal } }
}

$lista = if ($Item -eq 'Faltando') { @($passos.Keys) } else { @($Item) }
$falhas = @()
foreach ($nome in $lista) {
    Escrever $nome 'Cyan'
    try { & $passos[$nome] } catch {
        Escrever "  falhou: $($_.Exception.Message)" 'Red'
        $falhas += $nome
    }
}
if ($falhas.Count) { exit 1 }
exit 0
