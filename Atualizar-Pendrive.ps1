<#
.SYNOPSIS
    Copia o painel e os modulos deste repositorio para o pendrive FERRAMENTAS.
    Nunca apaga nada do pendrive: so adiciona e sobrescreve os arquivos do proprio repositorio.

.EXAMPLE
    .\Atualizar-Pendrive.ps1
    .\Atualizar-Pendrive.ps1 -Destino K:\
#>
param(
    [string]$Destino,
    [string]$Rotulo = 'FERRAMENTAS'
)

$ErrorActionPreference = 'Stop'

if (-not $Destino) {
    $vol = Get-Volume | Where-Object { $_.FileSystemLabel -eq $Rotulo -and $_.DriveLetter } | Select-Object -First 1
    if (-not $vol) { throw "Pendrive com rotulo '$Rotulo' nao encontrado. Use -Destino X:\" }
    $Destino = "$($vol.DriveLetter):\"
}
if (-not (Test-Path $Destino)) { throw "Destino nao encontrado: $Destino" }

Write-Host "Copiando para $Destino" -ForegroundColor Cyan
Copy-Item -Path (Join-Path $PSScriptRoot 'Ferramentas - IA.bat') -Destination $Destino -Force

# /E sem /PURGE nem /MIR: nada que exista so no pendrive e apagado (relatorios, backups, fichas).
robocopy (Join-Path $PSScriptRoot 'Ferramentas-IA') (Join-Path $Destino 'Ferramentas-IA') /E /R:1 /W:1 /NP /NJH `
    /XD relatorios logs backups backup-drivers fichas | Out-Host
if ($LASTEXITCODE -ge 8) { throw "robocopy falhou (codigo $LASTEXITCODE)" }

$sha = git -C $PSScriptRoot rev-parse HEAD 2>$null
if ($sha -and -not (git -C $PSScriptRoot status --porcelain)) {
    Set-Content -Path (Join-Path $Destino 'Ferramentas-IA\commit.txt') -Value $sha -Encoding ASCII
} else {
    Write-Host 'Ha alteracoes sem commit: o pendrive vai buscar o GitHub na proxima abertura.' -ForegroundColor Yellow
    Remove-Item -Path (Join-Path $Destino 'Ferramentas-IA\commit.txt') -ErrorAction SilentlyContinue
}

Write-Host 'Pendrive atualizado.' -ForegroundColor Green
exit 0
