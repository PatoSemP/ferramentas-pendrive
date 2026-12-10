param([ValidateSet('Menu', 'Portateis')][string]$Tela = 'Menu')

$Raiz = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$Locais = Join-Path $Raiz 'Ferramentas-IA\locais'
$Mod = Join-Path $Raiz 'Ferramentas-IA\modulos'
$ver = '?.?.?'
$arqVer = Join-Path $Raiz 'Ferramentas-IA\versao.txt'
if (Test-Path $arqVer) { $ver = (Get-Content $arqVer -Raw).Trim() }

function Linha([string]$Tecla, [string]$Nome, [string]$Estado) {
    $cor = switch ($Estado) {
        'pronto' { 'Green' }
        'local' { 'Green' }
        'online' { 'Yellow' }
        'atencao' { 'Yellow' }
        default { 'Red' }
    }
    Write-Host ('  [{0}] {1,-28}' -f $Tecla, $Nome) -NoNewline
    Write-Host $Estado -ForegroundColor $cor
}

function Tem([string]$Relativo) { Test-Path (Join-Path $Raiz $Relativo) }

if ($Tela -eq 'Menu') {
    Write-Host ''
    Write-Host '  PAINEL DE FERRAMENTAS - TI' -NoNewline
    Write-Host "   v$ver" -ForegroundColor Cyan
    Write-Host '  ------------------------------------------------'
    Write-Host '  ONLINE'
    Linha '1' 'Chris Titus WinUtil' $(if (Tem 'Ferramentas-IA\locais\WinUtil.ps1') { 'local' } else { 'online' })
    Linha '2' 'Win11Debloat (menu)' $(if (Tem 'Ferramentas-IA\locais\Win11Debloat.ps1') { 'local' } else { 'online' })
    Linha '3' 'Debloat Reddit Defaults' $(if (Tem 'Ferramentas-IA\locais\Win11Debloat.ps1') { 'local' } else { 'online' })
    Linha '4' 'Ativar Windows (MAS)' 'online'
    Linha '5' 'DriverDiag' $(if (Tem 'Ferramentas-IA\locais\DriverDiag.ps1') { 'local' } else { 'online' })
    Write-Host ''
    Write-Host '  LOCAIS'
    Linha '6' 'Turbo Rede' $(if (Tem 'Ferramentas-IA\modulos\rede-turbo\Turbo-Rede.ps1') { 'pronto' } else { 'falta' })
    Linha '7' 'Drivers e Saude do PC' $(if (Tem 'Ferramentas-IA\modulos\drivers-saude\Drivers-Saude.ps1') { 'pronto' } else { 'falta' })
    Linha '8' 'Otimizar Notebook' $(if (Tem 'Ferramentas-IA\modulos\otimizar\Otimizar-Notebook.ps1') { 'pronto' } else { 'falta' })
    $portas = @('CPU-Z\cpuz.exe', 'GPU-Z\GPU-Z.exe', 'CrystalDiskInfo\DiskInfo64.exe') | Where-Object { -not (Tem $_) }
    Linha '9' 'Programas portateis' $(if ($portas.Count -eq 0) { 'pronto' } elseif ($portas.Count -eq 3) { 'falta' } else { 'atencao' })
    Linha 'F' 'Ficha do PC' $(if (Tem 'Ferramentas-IA\modulos\info\Info-PC.ps1') { 'pronto' } else { 'falta' })
    Write-Host ''
    Write-Host '  [B] Baixar o que falta para o pendrive' -ForegroundColor Yellow
    Write-Host '  [0] Sair'
    Write-Host ''
    Write-Host '  verde = pode usar    amarelo = ainda depende da internet    vermelho = falta ou falhou'
    Write-Host "  Computador: $env:COMPUTERNAME"
    Write-Host ''
    return
}

Write-Host ''
Write-Host '  PROGRAMAS PORTATEIS'
Write-Host '  ------------------------------------------------'
Linha '1' 'CPU-Z' $(if (Tem 'CPU-Z\cpuz.exe') { 'pronto' } else { 'falta' })
Linha '2' 'GPU-Z' $(if (Tem 'GPU-Z\GPU-Z.exe') { 'pronto' } else { 'falta' })
Linha '3' 'CrystalDiskInfo' $(if (Tem 'CrystalDiskInfo\DiskInfo64.exe') { 'pronto' } else { 'falta' })
Write-Host ''
Write-Host '  [4] Baixar os que faltam' -ForegroundColor Yellow
Write-Host '  [0] Voltar'
Write-Host ''
