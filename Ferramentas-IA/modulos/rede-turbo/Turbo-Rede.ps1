<#
.SYNOPSIS
    Ajusta a pilha TCP/IP e as interfaces de rede fisicas para maximo throughput (download/upload).

.DESCRIPTION
    Acoes:
      Status    - mostra a configuracao atual (nao precisa de admin)
      Aplicar   - salva backup e aplica os ajustes
      Restaurar - volta ao estado do backup mais recente (ou -Arquivo)

    Ajustes aplicados:
      - TCP: autotuning de janela normal, RSS e RSC ligados, congestion provider CUBIC
      - Placa: buffers RX/TX no maximo, filas RSS no maximo, offloads (checksum/LSO/RSC) ligados,
        economia de energia (EEE, Green Ethernet, ULP, Selective Suspend) desligada
      - Wi-Fi (quando o driver expoe): potencia de transmissao maxima, MIMO sem economia,
        Throughput Booster ligado, U-APSD desligado
      - Windows nao desliga a placa para economizar energia
      - NetworkThrottlingIndex desativado (Windows limita rede quando ha midia tocando)
      - Opcional (-AltoDesempenho): plano de energia Alto Desempenho

.EXAMPLE
    .\Turbo-Rede.ps1 -Acao Aplicar -Simular
    .\Turbo-Rede.ps1 -Acao Aplicar -AltoDesempenho
    .\Turbo-Rede.ps1 -Acao Restaurar
#>
[CmdletBinding()]
param(
    [ValidateSet('Status', 'Aplicar', 'Restaurar')]
    [string]$Acao = 'Status',
    [string[]]$Adaptador,
    [switch]$Simular,
    [switch]$AltoDesempenho,
    [string]$Arquivo
)

$ErrorActionPreference = 'Stop'
$PastaBackup = Join-Path $PSScriptRoot 'backups'
$ChaveMultimidia = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'

# Regras por RegistryKeyword padrao NDIS. 'max' = maior valor aceito pelo driver.
$RegrasKeyword = @(
    @{ Keyword = '*ReceiveBuffers';          Valor = 'max' }
    @{ Keyword = '*TransmitBuffers';         Valor = 'max' }
    @{ Keyword = '*RSS';                     Valor = '1' }
    @{ Keyword = '*NumRssQueues';            Valor = 'max' }
    @{ Keyword = '*InterruptModeration';     Valor = '1' }
    @{ Keyword = '*LsoV2IPv4';               Valor = '1' }
    @{ Keyword = '*LsoV2IPv6';               Valor = '1' }
    @{ Keyword = '*RscIPv4';                 Valor = '1' }
    @{ Keyword = '*RscIPv6';                 Valor = '1' }
    @{ Keyword = '*IPChecksumOffloadIPv4';   Valor = '3' }
    @{ Keyword = '*TCPChecksumOffloadIPv4';  Valor = '3' }
    @{ Keyword = '*TCPChecksumOffloadIPv6';  Valor = '3' }
    @{ Keyword = '*UDPChecksumOffloadIPv4';  Valor = '3' }
    @{ Keyword = '*UDPChecksumOffloadIPv6';  Valor = '3' }
    @{ Keyword = '*EEE';                     Valor = '0' }
    @{ Keyword = 'EEELinkAdvertisement';     Valor = '0' }
    @{ Keyword = 'AdvancedEEE';              Valor = '0' }
    @{ Keyword = 'EnableGreenEthernet';      Valor = '0' }
    @{ Keyword = 'GigaLite';                 Valor = '0' }
    @{ Keyword = 'PowerSavingMode';          Valor = '0' }
    @{ Keyword = 'ULPMode';                  Valor = '0' }
    @{ Keyword = 'AutoPowerSaveModeEnabled'; Valor = '0' }
    @{ Keyword = '*SelectiveSuspend';        Valor = '0' }
)

# Regras por nome exibido (drivers Wi-Fi usam keywords proprias). Alvo = regex do valor exibido.
$RegrasNome = @(
    @{ Nome = 'Transmit Power|Pot.ncia de transmiss';  Alvo = 'Highest|Mais alt|M.xim|^5\.' }
    @{ Nome = 'MIMO Power Save';                       Alvo = 'No SMPS|Sem SMPS' }
    @{ Nome = 'Throughput Booster|Refor.o de taxa';    Alvo = '^(Enabled|Habilitado|Ativado)$' }
    @{ Nome = 'U-APSD|UAPSD';                          Alvo = '^(Disabled|Desabilitado|Desativado)$' }
    @{ Nome = 'Preferred Band|Banda preferencial';     Alvo = '5G first|Prefer 5|5 ?GHz' }
    @{ Nome = '^5G.*(Wireless Mode|Modo Wireless)|^(Wireless Mode|Modo Wireless).*5'; Alvo = 'max' }
    @{ Nome = '^2\.4G.*(Wireless Mode|Modo Wireless)|^(Wireless Mode|Modo Wireless).*2\.4'; Alvo = 'max' }
)

function Escrever([string]$Texto, [string]$Cor = 'Gray') { Write-Host $Texto -ForegroundColor $Cor }

function Testar-Admin {
    $id = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    return $id.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Obter-Adaptadores {
    $lista = Get-NetAdapter -Physical | Where-Object { $_.Status -eq 'Up' }
    if ($Adaptador) { $lista = $lista | Where-Object { $Adaptador -contains $_.Name } }
    if (-not $lista) { throw 'Nenhum adaptador fisico conectado encontrado.' }
    return @($lista)
}

function Resolver-Alvo($Prop, [string]$Valor) {
    $validos = @($Prop.ValidRegistryValues | Where-Object { $_ -ne $null })
    if ($Valor -eq 'max') {
        $numeros = @($validos | Where-Object { $_ -match '^\d+$' } | ForEach-Object { [int64]$_ })
        if ($numeros.Count) { return [string]($numeros | Measure-Object -Maximum).Maximum }
        if ($null -ne $Prop.NumericParameterMaxValue) { return [string]$Prop.NumericParameterMaxValue }
        return $null
    }
    if ($validos.Count -and $validos -notcontains $Valor) { return $null }
    return $Valor
}

function Resolver-AlvoPorNome($Prop, [string]$Regex) {
    if ($Regex -eq 'max') { return Resolver-Alvo $Prop 'max' }
    $exibidos = @($Prop.ValidDisplayValues)
    $registro = @($Prop.ValidRegistryValues)
    for ($i = 0; $i -lt $exibidos.Count; $i++) {
        if ($exibidos[$i] -match $Regex -and $i -lt $registro.Count) { return [string]$registro[$i] }
    }
    return $null
}

# Retorna a lista de mudancas planejadas para um adaptador.
function Planejar-Adaptador($Nic) {
    $props = @(Get-NetAdapterAdvancedProperty -Name $Nic.Name -AllProperties -ErrorAction SilentlyContinue |
        Where-Object { $_.RegistryKeyword })
    $mudancas = @()
    $vistos = @{}

    foreach ($r in $RegrasKeyword) {
        $p = $props | Where-Object { $_.RegistryKeyword -eq $r.Keyword } | Select-Object -First 1
        if (-not $p) { continue }
        $alvo = Resolver-Alvo $p $r.Valor
        $atual = ($p.RegistryValue -join ',')
        $vistos[$p.RegistryKeyword] = $true
        if ($null -ne $alvo -and $atual -ne $alvo) {
            $mudancas += [pscustomobject]@{ Keyword = $p.RegistryKeyword; Nome = $p.DisplayName; De = $atual; Para = $alvo }
        }
    }

    foreach ($r in $RegrasNome) {
        $p = $props | Where-Object { $_.DisplayName -match $r.Nome -and -not $vistos[$_.RegistryKeyword] } | Select-Object -First 1
        if (-not $p) { continue }
        $alvo = Resolver-AlvoPorNome $p $r.Alvo
        $atual = ($p.RegistryValue -join ',')
        if ($null -ne $alvo -and $atual -ne $alvo) {
            $mudancas += [pscustomobject]@{ Keyword = $p.RegistryKeyword; Nome = $p.DisplayName; De = $atual; Para = $alvo }
        }
    }
    return $mudancas
}

function Obter-EstadoTcp {
    $tcp = Get-NetTCPSetting -SettingName Internet -ErrorAction SilentlyContinue | Select-Object -First 1
    $off = Get-NetOffloadGlobalSetting
    $nti = (Get-ItemProperty -Path $ChaveMultimidia -Name NetworkThrottlingIndex -ErrorAction SilentlyContinue).NetworkThrottlingIndex
    [pscustomobject]@{
        AutoTuning             = [string]$tcp.AutoTuningLevelLocal
        CongestionProvider     = [string]$tcp.CongestionProvider
        RSS                    = [string]$off.ReceiveSideScaling
        RSC                    = [string]$off.ReceiveSegmentCoalescing
        NetworkThrottlingIndex = $nti
    }
}

function Obter-PlanoEnergia {
    $saida = powercfg /getactivescheme
    if ($saida -match '([0-9a-fA-F]{8}-[0-9a-fA-F-]{27})') { return $Matches[1] }
    return $null
}

function Executar([string]$Descricao, [scriptblock]$Bloco) {
    if ($Simular) { Escrever "  [simulado] $Descricao" 'Yellow'; return }
    try {
        $global:LASTEXITCODE = 0
        $saida = & $Bloco
        if ($LASTEXITCODE) { throw ($saida | Out-String).Trim() }
        Escrever "  [ok] $Descricao" 'Green'
    }
    catch { Escrever "  [falhou] $Descricao -> $($_.Exception.Message)" 'Red' }
}

function Mostrar-Status {
    $t = Obter-EstadoTcp
    Escrever "`n=== TCP global ===" 'Cyan'
    $t | Format-List | Out-String | Write-Host
    foreach ($nic in Obter-Adaptadores) {
        Escrever "=== $($nic.Name) - $($nic.InterfaceDescription) - $($nic.LinkSpeed) ===" 'Cyan'
        $pm = Get-NetAdapterPowerManagement -Name $nic.Name -ErrorAction SilentlyContinue
        if ($pm) { Escrever "  Windows pode desligar a placa: $($pm.AllowComputerToTurnOffDevice)" }
        $plano = @(Planejar-Adaptador $nic)
        if ($plano.Count) {
            Escrever '  Ajustes pendentes:' 'Yellow'
            $plano | Format-Table Nome, Keyword, De, Para -AutoSize | Out-String | Write-Host
        } else {
            Escrever '  Placa ja esta otimizada (ou driver nao expoe os ajustes).' 'Green'
        }
    }
}

function Aplicar {
    $nics = Obter-Adaptadores
    $backup = [ordered]@{
        Data         = (Get-Date).ToString('s')
        Computador   = $env:COMPUTERNAME
        Tcp          = Obter-EstadoTcp
        PlanoEnergia = Obter-PlanoEnergia
        Adaptadores  = @()
    }

    foreach ($nic in $nics) {
        Escrever "`n=== $($nic.Name) - $($nic.InterfaceDescription) - $($nic.LinkSpeed) ===" 'Cyan'
        $plano = @(Planejar-Adaptador $nic)
        $pm = Get-NetAdapterPowerManagement -Name $nic.Name -ErrorAction SilentlyContinue
        $backup.Adaptadores += [ordered]@{
            Nome          = $nic.Name
            PowerMgmt     = if ($pm) { [string]$pm.AllowComputerToTurnOffDevice } else { $null }
            Propriedades  = @($plano | ForEach-Object { [ordered]@{ Keyword = $_.Keyword; Valor = $_.De } })
        }

        foreach ($m in $plano) {
            $n = $nic.Name; $k = $m.Keyword; $v = $m.Para
            Executar "$($m.Nome): $($m.De) -> $($m.Para)" {
                Set-NetAdapterAdvancedProperty -Name $n -RegistryKeyword $k -RegistryValue $v -NoRestart
            }.GetNewClosure()
        }
        if ($pm -and [string]$pm.AllowComputerToTurnOffDevice -eq 'Enabled') {
            $n = $nic.Name
            Executar 'Impedir Windows de desligar a placa' {
                Set-NetAdapterPowerManagement -Name $n -AllowComputerToTurnOffDevice Disabled -NoRestart
            }.GetNewClosure()
        }
        if (-not $plano.Count) { Escrever '  Nenhum ajuste de placa necessario.' 'Green' }
    }

    Escrever "`n=== TCP global ===" 'Cyan'
    Executar 'Autotuning da janela TCP = normal' { netsh int tcp set global autotuninglevel=normal }
    Executar 'RSS e RSC globais ligados' { Set-NetOffloadGlobalSetting -ReceiveSideScaling Enabled -ReceiveSegmentCoalescing Enabled }
    Executar 'Congestion provider = CUBIC' { netsh int tcp set supplemental template=internet congestionprovider=cubic }
    Executar 'NetworkThrottlingIndex desativado' {
        Set-ItemProperty -Path $ChaveMultimidia -Name NetworkThrottlingIndex -Value 0xFFFFFFFF -Type DWord
    }
    if ($AltoDesempenho) {
        Executar 'Plano de energia Alto Desempenho' { powercfg /setactive SCHEME_MIN; if ($LASTEXITCODE) { throw 'plano indisponivel' } }
    }

    if (-not $Simular) {
        New-Item -ItemType Directory -Path $PastaBackup -Force | Out-Null
        $arq = Join-Path $PastaBackup ("backup-{0}-{1:yyyyMMdd-HHmmss}.json" -f $env:COMPUTERNAME, (Get-Date))
        $backup | ConvertTo-Json -Depth 6 | Set-Content -Path $arq -Encoding UTF8
        Escrever "`nBackup salvo em: $arq" 'Cyan'

        Escrever 'Reiniciando adaptadores (a rede cai por alguns segundos)...' 'Yellow'
        foreach ($nic in $nics) { Restart-NetAdapter -Name $nic.Name -Confirm:$false }
        Escrever 'Concluido. Teste a velocidade agora.' 'Green'
    }
}

function Restaurar {
    if (-not $Arquivo) {
        $Arquivo = Get-ChildItem -Path $PastaBackup -Filter 'backup-*.json' -ErrorAction SilentlyContinue |
            Where-Object { (Get-Content $_.FullName -Raw | ConvertFrom-Json).Computador -eq $env:COMPUTERNAME } |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1 -ExpandProperty FullName
    }
    if (-not $Arquivo -or -not (Test-Path $Arquivo)) { throw "Nenhum backup encontrado para $env:COMPUTERNAME." }
    Escrever "Restaurando de: $Arquivo" 'Cyan'
    $b = Get-Content -Path $Arquivo -Raw | ConvertFrom-Json

    foreach ($a in $b.Adaptadores) {
        Escrever "`n=== $($a.Nome) ===" 'Cyan'
        foreach ($p in $a.Propriedades) {
            $n = $a.Nome; $k = $p.Keyword; $v = $p.Valor
            Executar "$k -> $v" { Set-NetAdapterAdvancedProperty -Name $n -RegistryKeyword $k -RegistryValue $v -NoRestart }.GetNewClosure()
        }
        if ($a.PowerMgmt -eq 'Enabled') {
            $n = $a.Nome
            Executar 'Permitir Windows desligar a placa' {
                Set-NetAdapterPowerManagement -Name $n -AllowComputerToTurnOffDevice Enabled -NoRestart
            }.GetNewClosure()
        }
    }

    Escrever "`n=== TCP global ===" 'Cyan'
    $t = $b.Tcp
    if ($t.AutoTuning) { Executar "Autotuning = $($t.AutoTuning)" { netsh int tcp set global "autotuninglevel=$($t.AutoTuning.ToLower())" } }
    if ($t.RSS) { Executar "RSS = $($t.RSS)" { Set-NetOffloadGlobalSetting -ReceiveSideScaling $t.RSS } }
    if ($t.RSC) { Executar "RSC = $($t.RSC)" { Set-NetOffloadGlobalSetting -ReceiveSegmentCoalescing $t.RSC } }
    if ($t.CongestionProvider) {
        Executar "Congestion provider = $($t.CongestionProvider)" {
            netsh int tcp set supplemental template=internet "congestionprovider=$($t.CongestionProvider.ToLower())"
        }
    }
    if ($null -eq $t.NetworkThrottlingIndex) {
        Executar 'NetworkThrottlingIndex removido' { Remove-ItemProperty -Path $ChaveMultimidia -Name NetworkThrottlingIndex -ErrorAction SilentlyContinue }
    } else {
        Executar "NetworkThrottlingIndex = $($t.NetworkThrottlingIndex)" {
            Set-ItemProperty -Path $ChaveMultimidia -Name NetworkThrottlingIndex -Value ([uint32]$t.NetworkThrottlingIndex) -Type DWord
        }
    }
    if ($b.PlanoEnergia -and $b.PlanoEnergia -ne (Obter-PlanoEnergia)) {
        Executar "Plano de energia = $($b.PlanoEnergia)" { powercfg /setactive $b.PlanoEnergia }
    }

    if (-not $Simular) {
        foreach ($a in $b.Adaptadores) { Restart-NetAdapter -Name $a.Nome -Confirm:$false -ErrorAction SilentlyContinue }
        Escrever "`nRestaurado." 'Green'
    }
}

if ($Acao -ne 'Status' -and -not $Simular -and -not (Testar-Admin)) {
    throw 'Execute como Administrador (ou use o Turbo-Rede.bat).'
}

switch ($Acao) {
    'Status'    { Mostrar-Status }
    'Aplicar'   { Aplicar }
    'Restaurar' { Restaurar }
}
