<#
.SYNOPSIS
    Baixa CPU-Z, GPU-Z e CrystalDiskInfo para pastas na raiz do pendrive.
    So diz que baixou se o .exe existir e for um programa de verdade.
#>
param(
    [ValidateSet('CPUZ', 'GPUZ', 'Crystal', 'Faltando')]
    [string]$Item = 'Faltando',
    [switch]$Forcar
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Raiz = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$ua = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36'
. (Join-Path $PSScriptRoot 'Aparencia.ps1')

function Escrever([string]$Texto, [string]$Cor = 'Gray') { Write-Host $Texto -ForegroundColor $Cor }

function Test-Exe([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return $false }
    $item = Get-Item -LiteralPath $Path
    if ($item.Length -lt 200KB) { return $false }
    $fs = [System.IO.File]::OpenRead($item.FullName)
    try {
        $b = New-Object byte[] 2
        [void]$fs.Read($b, 0, 2)
        return ($b[0] -eq 0x4D -and $b[1] -eq 0x5A)
    } finally { $fs.Close() }
}

function Get-UrlWinget([string]$Id) {
    $out = winget show $Id --source winget --disable-interactivity --accept-source-agreements | Out-String
    $m = [regex]::Matches($out, 'https://\S+')
    $url = $m | ForEach-Object { $_.Value.TrimEnd('.', ')') } | Where-Object { $_ -match '\.exe($|/download$)' } | Select-Object -Last 1
    if (-not $url) { throw "winget nao devolveu o instalador de $Id" }
    return $url
}

function Baixar([string]$Url, [string]$Destino) {
    Escrever "  $Url" 'DarkGray'
    $req = [System.Net.HttpWebRequest]::Create($Url)
    $req.UserAgent = $ua
    $req.AllowAutoRedirect = $true
    $resp = $req.GetResponse()
    try {
        $total = $resp.ContentLength
        $entrada = $resp.GetResponseStream()
        $saida = [System.IO.File]::Create($Destino)
        try {
            $buf = New-Object byte[] 65536
            $lido = [int64]0
            while (($n = $entrada.Read($buf, 0, $buf.Length)) -gt 0) {
                if (Test-TeclaCancelar) {
                    $script:Cancelado = $true
                    throw 'cancelado pelo usuario'
                }
                $saida.Write($buf, 0, $n)
                $lido += $n
                $pct = if ($total -gt 0) { [int](100 * $lido / $total) } else { 0 }
                Write-Barra $pct ("download {0:N1} MB" -f ($lido / 1MB))
            }
            Write-Barra 100 ("download {0:N1} MB" -f ($lido / 1MB))
        } finally { $saida.Close(); $entrada.Close() }
    } finally { $resp.Close() }
    $item = Get-Item -LiteralPath $Destino
    if ($item.Length -lt 100KB) { throw "arquivo pequeno demais ($($item.Length) bytes), nao e o programa" }
}

function Expandir-Onde([string]$Zip, [string]$Pasta, [string[]]$Exes, [string]$NomeFinal) {
    $tmp = Join-Path $env:TEMP ("fx-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Path $tmp -Force | Out-Null
    try {
        Expand-Archive -Path $Zip -DestinationPath $tmp -Force
        $achado = $null
        foreach ($exe in $Exes) {
            $achado = Get-ChildItem $tmp -Recurse -Filter $exe -File | Select-Object -First 1
            if ($achado) { break }
        }
        if (-not $achado) { throw "o zip nao contem $($Exes -join ' nem ')" }
        New-Item -ItemType Directory -Path $Pasta -Force | Out-Null
        Copy-Item $achado.FullName (Join-Path $Pasta $NomeFinal) -Force
    } finally {
        Remove-Item $tmp, $Zip -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Receive-Winget([string]$Id) {
    $dir = Join-Path $env:TEMP ("wg-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $log = Join-Path $dir 'winget.log'
    $winget = (Get-Command winget).Source
    $codigo = Wait-ProcessoBarra -Arquivo $winget -Argumentos @(
        'download', $Id, '--download-directory', $dir,
        '--skip-dependencies', '--accept-source-agreements', '--disable-interactivity'
    ) -Texto "winget baixando $Id"
    if ($codigo -eq -2) { throw 'cancelado pelo usuario' }
    if ($codigo -ne 0) {
        $txt = if (Test-Path $log) { Get-Content $log -Raw } else { '' }
        throw "winget nao baixou $Id (codigo $codigo). $txt"
    }
    $exe = Get-ChildItem $dir -Filter *.exe -File | Select-Object -First 1
    if (-not $exe) { throw "winget nao gravou o exe de $Id" }
    return $exe.FullName
}

function Garantir([string]$Destino, [scriptblock]$Acao) {
    if ((Test-Exe $Destino) -and -not $Forcar) {
        $mb = [math]::Round((Get-Item -LiteralPath $Destino).Length / 1MB, 1)
        Escrever "  ja esta no pendrive ($mb MB)" 'Green'
        return
    }
    if (Test-Path -LiteralPath $Destino) { Remove-Item -LiteralPath $Destino -Force }
    & $Acao
    if (-not (Test-Exe $Destino)) { throw "baixou, mas $Destino nao e um programa valido" }
    $mb = [math]::Round((Get-Item -LiteralPath $Destino).Length / 1MB, 1)
    Escrever "  baixado: $Destino ($mb MB)" 'Green'
}

function Get-CpuZ {
    $exeUrl = Get-UrlWinget 'CPUID.CPU-Z'
    $zipUrl = $exeUrl -replace '\.exe$', '.zip'
    $zip = Join-Path $env:TEMP 'cpu-z.zip'
    Baixar $zipUrl $zip
    Expandir-Onde $zip (Join-Path $Raiz 'CPU-Z') @('cpuz_x64.exe', 'cpuz.exe') 'cpuz.exe'
}

function Get-GpuZ {
    $origem = Receive-Winget 'TechPowerUp.GPU-Z'
    $pasta = Join-Path $Raiz 'GPU-Z'
    New-Item -ItemType Directory -Path $pasta -Force | Out-Null
    Copy-Item $origem (Join-Path $pasta 'GPU-Z.exe') -Force
}

function Get-Crystal {
    $origem = Receive-Winget 'CrystalDewWorld.CrystalDiskInfo'
    $pasta = Join-Path $Raiz 'CrystalDiskInfo'
    New-Item -ItemType Directory -Path $pasta -Force | Out-Null
    Copy-Item $origem (Join-Path $pasta 'CrystalDiskInfo.exe') -Force
}

$passos = [ordered]@{
    CPUZ    = { Garantir (Join-Path $Raiz 'CPU-Z\cpuz.exe') { Get-CpuZ } }
    GPUZ    = { Garantir (Join-Path $Raiz 'GPU-Z\GPU-Z.exe') { Get-GpuZ } }
    Crystal = { Garantir (Join-Path $Raiz 'CrystalDiskInfo\CrystalDiskInfo.exe') { Get-Crystal } }
}

$destinos = @{
    CPUZ    = Join-Path $Raiz 'CPU-Z\cpuz.exe'
    GPUZ    = Join-Path $Raiz 'GPU-Z\GPU-Z.exe'
    Crystal = Join-Path $Raiz 'CrystalDiskInfo\CrystalDiskInfo.exe'
}
$lista = if ($Item -eq 'Faltando') { @($passos.Keys) } else { @($Item) }
$jaTemTudo = ($destinos.Values | Where-Object { -not (Test-Exe $_) }).Count -eq 0
if ($Item -eq 'Faltando' -and $jaTemTudo) {
    $Forcar = $true
    Escrever 'Os tres ja estao no pendrive. Reinstalando e atualizando...' 'Yellow'
}

$falhas = @()
$feito = 0
foreach ($nome in $lista) {
    if ($script:Cancelado) { break }
    $pct = [int](100 * $feito / $lista.Count)
    Write-Barra $pct "etapa $($feito+1)/$($lista.Count)  $nome"
    Escrever $nome 'Cyan'
    try { & $passos[$nome] } catch {
        if ("$($_.Exception.Message)" -match 'cancelado') {
            Escrever '  Cancelado.' 'Yellow'
            break
        }
        Escrever "  falhou: $($_.Exception.Message)" 'Red'
        $falhas += $nome
    }
    $feito++
}
Write-Barra 100 ("{0}/$($lista.Count) etapas" -f ($lista.Count - $falhas.Count))
if ($falhas.Count) { exit 1 }
exit 0
