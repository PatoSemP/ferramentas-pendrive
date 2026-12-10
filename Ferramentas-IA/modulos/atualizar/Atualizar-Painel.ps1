<#
.SYNOPSIS
    Baixa a versao mais nova do painel do GitHub e atualiza o pendrive.
    Nunca apaga nada: so adiciona e sobrescreve os arquivos do repositorio.

.PARAMETER Relancar
    Reabre o painel ao terminar (usado quando chamado pelo proprio painel).
#>
param(
    [switch]$Relancar,
    [switch]$Forcar,
    [switch]$Checar
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Repo = 'PatoSemP/ferramentas-pendrive'
$Raiz = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$ArqCommit = Join-Path $Raiz 'Ferramentas-IA\commit.txt'
$Painel = Join-Path $Raiz 'Ferramentas - IA.bat'

# Dentro do clone o painel nao se sobrescreve. No pendrive nao existe .git.
if ($Checar -and (Test-Path (Join-Path $Raiz '.git'))) { exit 0 }

function Escrever([string]$Texto, [string]$Cor = 'Gray') { Write-Host $Texto -ForegroundColor $Cor }

function Test-Internet {
    $placas = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' -and $_.HardwareInterface })
    if (-not $placas.Count) { return $false }
    $tcp = New-Object System.Net.Sockets.TcpClient
    try {
        $espera = $tcp.BeginConnect('1.1.1.1', 443, $null, $null)
        if (-not $espera.AsyncWaitHandle.WaitOne(2000)) { return $false }
        $tcp.EndConnect($espera)
        return $true
    } catch {
        return $false
    } finally {
        $tcp.Close()
    }
}

try {
    # O painel acabou de fechar; espera o cmd soltar o .bat antes de sobrescrever.
    if ($Relancar) { Start-Sleep -Seconds 2 }

    if (-not (Test-Internet)) {
        if ($Checar) {
            Escrever 'Sem internet ou sem placa ativa. O painel abre assim mesmo.' 'Yellow'
            exit 0
        }
        throw 'Sem internet ou sem placa de rede ativa.'
    }

    if (-not $Checar) { Escrever "Verificando atualizacoes em github.com/$Repo ..." 'Cyan' }
    $commit = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/commits/main" -Headers @{ 'User-Agent' = 'Ferramentas-IA' }
    $remota = $commit.sha
    $local = if (Test-Path $ArqCommit) { (Get-Content $ArqCommit -Raw).Trim() } else { '' }

    if (-not $Checar) {
        Escrever "  Versao no pendrive: $(if ($local) { $local.Substring(0, 7) } else { 'desconhecida' })"
        Escrever "  Versao no GitHub:   $($remota.Substring(0, 7)) - $($commit.commit.message.Split("`n")[0])"
    }

    if ($local -eq $remota -and -not $Forcar) {
        if (-not $Checar) { Escrever "`nO painel ja esta atualizado." 'Green' }
        if ($Checar) { exit 0 }
    } elseif ($Checar) {
        exit 2
    } else {
        $tmp = Join-Path $env:TEMP ("ferramentas-ia-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
        New-Item -ItemType Directory -Path $tmp -Force | Out-Null
        $zip = Join-Path $tmp 'main.zip'
        Escrever "`nBaixando..." 'Yellow'
        Invoke-WebRequest -Uri "https://github.com/$Repo/archive/refs/heads/main.zip" -OutFile $zip -UseBasicParsing
        Expand-Archive -Path $zip -DestinationPath $tmp -Force
        $origem = Get-ChildItem -Path $tmp -Directory | Select-Object -First 1 -ExpandProperty FullName

        Escrever 'Copiando para o pendrive...' 'Yellow'
        Copy-Item -Path (Join-Path $origem 'Ferramentas - IA.bat') -Destination $Raiz -Force
        robocopy (Join-Path $origem 'Ferramentas-IA') (Join-Path $Raiz 'Ferramentas-IA') /E /R:1 /W:1 /NP /NJH /NJS /NFL /NDL `
            /XD relatorios logs backups backup-drivers fichas | Out-Null
        if ($LASTEXITCODE -ge 8) { throw "robocopy falhou (codigo $LASTEXITCODE)" }

        Set-Content -Path $ArqCommit -Value $remota -Encoding ASCII
        Remove-Item -Path $tmp -Recurse -Force -ErrorAction SilentlyContinue
        Escrever "`nPainel atualizado para $($remota.Substring(0, 7))." 'Green'
    }
} catch {
    if ($Checar) { exit 0 }
    Escrever "`nFalha ao atualizar: $($_.Exception.Message)" 'Red'
    Escrever 'Verifique a internet. Nada foi apagado do pendrive.' 'Yellow'
}

if ($Relancar) {
    Start-Sleep -Seconds 2
    Start-Process -FilePath $Painel -WorkingDirectory $Raiz
}
