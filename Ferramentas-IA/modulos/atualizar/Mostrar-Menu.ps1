param([ValidateSet('Menu', 'Portateis')][string]$Tela = 'Menu')

$Raiz = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
. (Join-Path $PSScriptRoot 'Aparencia.ps1')
$ver = '?.?.?'
$arqVer = Join-Path $Raiz 'Ferramentas-IA\versao.txt'
if (Test-Path $arqVer) { $ver = (Get-Content $arqVer -Raw).Trim() }

function CorEstado([string]$Estado) {
    switch ($Estado) {
        'pronto' { 'Green' }
        'local' { 'Green' }
        'online' { 'Yellow' }
        'atencao' { 'Yellow' }
        default { 'Red' }
    }
}

function Fit([string]$Texto, [int]$N) {
    if ($null -eq $Texto) { $Texto = '' }
    if ($Texto.Length -gt $N) { return $Texto.Substring(0, $N) }
    return $Texto.PadRight($N)
}

function Tem([string]$Relativo) { Test-Path (Join-Path $Raiz $Relativo) }

function Celula([string]$Tecla, [string]$Nome, [string]$Estado) {
    [pscustomobject]@{ Tecla = $Tecla; Nome = $Nome; Estado = $Estado; Cor = CorEstado $Estado }
}

function CelulaTxt($c) {
    if (-not $c) { return @{ Esq = ' ' * 25; Estado = ' ' * 8 } }
    $nome = Fit $c.Nome 21
    @{ Esq = Fit (' [{0}] {1}' -f $c.Tecla, $nome) 26; Estado = Fit $c.Estado 8; Cor = $c.Cor }
}

function LinhaDupla($Esq, $Dir) {
    $a = CelulaTxt $Esq
    $b = CelulaTxt $Dir
    Write-Host '  │' -NoNewline -ForegroundColor Gray
    Write-Host $a.Esq -NoNewline -ForegroundColor White
    Write-Host $a.Estado -NoNewline -ForegroundColor $(if ($a.Cor) { $a.Cor } else { 'White' })
    Write-Host '│' -NoNewline -ForegroundColor Gray
    Write-Host $b.Esq -NoNewline -ForegroundColor White
    Write-Host $b.Estado -NoNewline -ForegroundColor $(if ($b.Cor) { $b.Cor } else { 'White' })
    Write-Host '│' -ForegroundColor Gray
}

function LinhaCaixa([string]$Texto) {
    Write-Host '  │ ' -NoNewline -ForegroundColor Gray
    Write-Host (Fit $Texto 67) -NoNewline -ForegroundColor White
    Write-Host ' │' -ForegroundColor Gray
}

$temCrystal = (Tem 'CrystalDiskInfo\CrystalDiskInfo.exe') -or (Tem 'CrystalDiskInfo\DiskInfo64.exe')
$temCpu = Tem 'CPU-Z\cpuz.exe'
$temGpu = Tem 'GPU-Z\GPU-Z.exe'
$tudoBaixado = $temCpu -and $temGpu -and $temCrystal
$faltamPorta = @()
if (-not $temCpu) { $faltamPorta += 'CPU-Z' }
if (-not $temGpu) { $faltamPorta += 'GPU-Z' }
if (-not $temCrystal) { $faltamPorta += 'Crystal' }
$estadoPorta = if ($faltamPorta.Count -eq 0) { 'pronto' } elseif ($faltamPorta.Count -eq 3) { 'falta' } else { 'atencao' }

if ($Tela -eq 'Menu') {
    $online = @(
        Celula '1' 'Chris Titus WinUtil' 'online'
        Celula '2' 'Win11Debloat' 'online'
        Celula '3' 'Debloat Reddit' 'online'
        Celula '4' 'Ativar Windows' 'online'
        Celula '5' 'DriverDiag' 'online'
    )
    $locais = @(
        Celula '6' 'Turbo Rede' $(if (Tem 'Ferramentas-IA\modulos\rede-turbo\Turbo-Rede.ps1') { 'pronto' } else { 'falta' })
        Celula '7' 'Drivers e Saude' $(if (Tem 'Ferramentas-IA\modulos\drivers-saude\Drivers-Saude.ps1') { 'pronto' } else { 'falta' })
        Celula '8' 'Otimizar Notebook' $(if (Tem 'Ferramentas-IA\modulos\otimizar\Otimizar-Notebook.ps1') { 'pronto' } else { 'falta' })
        Celula '9' 'Programas portateis' $estadoPorta
        Celula 'F' 'Ficha do PC' $(if (Tem 'Ferramentas-IA\modulos\info\Info-PC.ps1') { 'pronto' } else { 'falta' })
    )
    $todos = $online + $locais
    $nOk = @($todos | Where-Object Estado -eq 'pronto').Count
    $nAten = @($todos | Where-Object { $_.Estado -in 'online', 'atencao' }).Count
    $nFalta = @($todos | Where-Object Estado -eq 'falta').Count
    $acao = @($todos | Where-Object Estado -ne 'pronto' | ForEach-Object { '[{0}] {1}' -f $_.Tecla, $_.Nome })

    Write-Host ''
    Write-Host ('  ┌' + ('─' * 69) + '┐') -ForegroundColor Gray
    LinhaCaixa ("PAINEL TI  v$ver   $($env:COMPUTERNAME)")
    Write-Host '  │ ' -NoNewline -ForegroundColor Gray
    Write-Host (Fit "ok $nOk" 10) -NoNewline -ForegroundColor Green
    Write-Host (Fit "atencao $nAten" 14) -NoNewline -ForegroundColor Yellow
    Write-Host (Fit "falta $nFalta" 12) -NoNewline -ForegroundColor Red
    Write-Host (' ' * 31) -NoNewline
    Write-Host ' │' -ForegroundColor Gray
    Write-Host ('  ├' + ('─' * 34) + '┬' + ('─' * 34) + '┤') -ForegroundColor Gray
    Write-Host ('  │' + (Fit '  ONLINE' 34) + '│' + (Fit '  LOCAIS' 34) + '│') -ForegroundColor Cyan
    $linhas = [math]::Max($online.Count, $locais.Count)
    for ($i = 0; $i -lt $linhas; $i++) {
        $e = if ($i -lt $online.Count) { $online[$i] } else { $null }
        $d = if ($i -lt $locais.Count) { $locais[$i] } else { $null }
        LinhaDupla $e $d
    }
    Write-Host ('  ├' + ('─' * 34) + '┴' + ('─' * 34) + '┤') -ForegroundColor Gray
    $txtAcao = if ($acao.Count) { 'Acao: ' + ($acao -join ' · ') } else { 'Acao: nada pendente' }
    LinhaCaixa $txtAcao
    if ($tudoBaixado) { LinhaCaixa '[B] Corrigir instalacao (reinstala e atualiza)          [0] Sair' }
    else { LinhaCaixa '[B] Baixar CPU-Z, GPU-Z e CrystalDiskInfo               [0] Sair' }
    Write-Host ('  └' + ('─' * 69) + '┘') -ForegroundColor Gray
    Write-Host ''
    return
}

Write-Host ''
Write-Host ('  ┌' + ('─' * 55) + '┐') -ForegroundColor Gray
Write-Host ('  │ ' + (Fit 'PROGRAMAS PORTATEIS' 53) + ' │') -ForegroundColor White
Write-Host ('  ├' + ('─' * 55) + '┤') -ForegroundColor Gray
foreach ($c in @(
        Celula '1' 'CPU-Z' $(if ($temCpu) { 'pronto' } else { 'falta' })
        Celula '2' 'GPU-Z' $(if ($temGpu) { 'pronto' } else { 'falta' })
        Celula '3' 'CrystalDiskInfo' $(if ($temCrystal) { 'pronto' } else { 'falta' })
    )) {
    $t = CelulaTxt $c
    Write-Host '  │' -NoNewline -ForegroundColor Gray
    Write-Host $t.Esq -NoNewline -ForegroundColor White
    Write-Host $t.Estado -NoNewline -ForegroundColor $t.Cor
    Write-Host (' ' * 20) -NoNewline
    Write-Host '│' -ForegroundColor Gray
}
Write-Host ('  ├' + ('─' * 55) + '┤') -ForegroundColor Gray
if ($tudoBaixado) {
    Write-Host ('  │ ' + (Fit '[4] Corrigir instalacao (reinstala e atualiza)   [0] Voltar' 53) + ' │') -ForegroundColor Cyan
} else {
    Write-Host ('  │ ' + (Fit '[4] Baixar os que faltam                         [0] Voltar' 53) + ' │') -ForegroundColor Yellow
}
Write-Host ('  └' + ('─' * 55) + '┘') -ForegroundColor Gray
Write-Host ''
