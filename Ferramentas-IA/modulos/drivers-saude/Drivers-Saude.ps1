<#
.SYNOPSIS
    Diagnostico de drivers e saude de hardware + atualizacao de drivers. Funciona em qualquer PC Windows 10/11.

.DESCRIPTION
    Acoes:
      Diagnostico   - dispositivos com problema, componentes ausentes/danificados, discos, bateria,
                      memoria, erros de hardware no log, drivers pendentes no Windows Update. Nao altera nada.
      Atualizar     - ponto de restauracao, drivers do Windows Update, ferramenta do fabricante
                      (Dell Command Update, Lenovo System Update, HP Image Assistant), reescaneia dispositivos.
      InstalarLocal - instala todos os .inf de uma pasta (pendrive, pasta de rede, download do fabricante).
      Backup        - exporta os drivers de terceiros instalados.
      Completo      - Diagnostico + Atualizar + Diagnostico final.

    O fabricante, tipo de chassi e componentes sao detectados em tempo de execucao.
    Relatorio HTML salvo em .\relatorios, log em .\logs.

.EXAMPLE
    .\Drivers-Saude.ps1
    .\Drivers-Saude.ps1 -Acao Atualizar
    .\Drivers-Saude.ps1 -Acao InstalarLocal -Pasta E:\Drivers
#>
[CmdletBinding()]
param(
    [ValidateSet('Diagnostico', 'Atualizar', 'InstalarLocal', 'Backup', 'Completo')]
    [string]$Acao = 'Diagnostico',
    [string]$Pasta,
    [switch]$SemFabricante,
    [switch]$SemWindowsUpdate,
    [switch]$SemPontoRestauracao,
    [int]$Dias = 30
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$Base = $PSScriptRoot
$Achados = New-Object System.Collections.Generic.List[object]
$script:ReiniciarNecessario = $false

function Escrever([string]$Texto, [string]$Cor = 'Gray') { Write-Host $Texto -ForegroundColor $Cor }
function Titulo([string]$Texto) { Escrever "`n=== $Texto ===" 'Cyan' }

function Achado([string]$Categoria, [ValidateSet('OK', 'Info', 'Aviso', 'Critico')][string]$Severidade,
                [string]$Item, [string]$Detalhe, [string]$Recomendacao = '') {
    $Achados.Add([pscustomobject]@{
        Severidade = $Severidade; Categoria = $Categoria; Item = $Item; Detalhe = $Detalhe; Recomendacao = $Recomendacao
    })
    $cor = @{ OK = 'Green'; Info = 'Gray'; Aviso = 'Yellow'; Critico = 'Red' }[$Severidade]
    Escrever ("  [{0}] {1}: {2}" -f $Severidade.ToUpper(), $Item, $Detalhe) $cor
}

function Testar-Admin {
    $id = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    return $id.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Tentar([scriptblock]$Bloco) { try { & $Bloco } catch { $null } }

# ---------------------------------------------------------------- Maquina

function Obter-Maquina {
    $cs = Get-CimInstance Win32_ComputerSystem
    $bios = Get-CimInstance Win32_BIOS
    $os = Get-CimInstance Win32_OperatingSystem
    $chassi = @((Get-CimInstance Win32_SystemEnclosure).ChassisTypes)
    $portateis = 8, 9, 10, 11, 12, 14, 18, 21, 30, 31, 32
    $fab = switch -Regex ($cs.Manufacturer) {
        'Dell'                  { 'Dell'; break }
        'Lenovo'                { 'Lenovo'; break }
        'HP|Hewlett'            { 'HP'; break }
        default                 { 'Outro' }
    }
    $modelo = $cs.Model
    if ($fab -eq 'Lenovo') { $modelo = (Get-CimInstance Win32_ComputerSystemProduct).Version }
    [pscustomobject]@{
        Nome        = $env:COMPUTERNAME
        Fabricante  = $cs.Manufacturer
        FabTipo     = $fab
        Modelo      = $modelo
        Serial      = $bios.SerialNumber
        BIOS        = "$($bios.SMBIOSBIOSVersion) ($($bios.ReleaseDate.ToString('yyyy-MM-dd')))"
        Portatil    = [bool]($chassi | Where-Object { $portateis -contains $_ })
        Windows     = "$($os.Caption) $($os.Version)"
        MemoriaGB   = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
    }
}

# ---------------------------------------------------------------- Diagnostico

$CodigosDriver = @{
    1 = 'Dispositivo nao configurado'; 3 = 'Driver corrompido ou sem memoria'; 18 = 'Driver precisa ser reinstalado'
    28 = 'Driver nao instalado'; 31 = 'Driver nao carregou'; 32 = 'Servico do driver desativado'
    37 = 'Falha ao iniciar o driver'; 39 = 'Driver corrompido ou ausente'; 40 = 'Registro do driver invalido'
    48 = 'Driver bloqueado'; 52 = 'Driver sem assinatura digital'; 19 = 'Configuracao no registro corrompida'
}
$CodigosHardware = @{
    10 = 'Dispositivo nao inicia'; 24 = 'Dispositivo ausente ou com defeito'
    41 = 'Driver carregou mas o hardware nao foi encontrado'; 43 = 'Dispositivo reportou falha'
    12 = 'Conflito de recursos'; 14 = 'Precisa reiniciar'; 21 = 'Sendo removido'; 47 = 'Preparado para remocao'
}

function Testar-Dispositivos {
    Titulo 'Dispositivos com problema'
    $todos = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 })
    $ausentes = @($todos | Where-Object { $_.ConfigManagerErrorCode -eq 45 })
    $problemas = @($todos | Where-Object { $_.ConfigManagerErrorCode -ne 45 })

    foreach ($d in $problemas) {
        $cod = [int]$d.ConfigManagerErrorCode
        $nome = if ($d.Name) { $d.Name } else { $d.PNPDeviceID }
        $hwid = @($d.HardwareID) | Select-Object -First 1
        if (-not $hwid) { $hwid = $d.PNPDeviceID }
        $link = 'https://www.catalog.update.microsoft.com/Search.aspx?q=' + [uri]::EscapeDataString(($hwid -replace '\\', ' '))
        if ($cod -eq 22) {
            Achado 'Dispositivos' 'Info' $nome 'Desativado manualmente' 'Reative no Gerenciador de Dispositivos se for necessario'
        } elseif ($CodigosDriver.ContainsKey($cod)) {
            Achado 'Dispositivos' 'Aviso' $nome "$($CodigosDriver[$cod]) (codigo $cod) - $hwid" "Rodar Atualizar; se persistir, buscar o ID no catalogo: $link"
        } elseif ($cod -eq 43 -or $cod -eq 41 -or $cod -eq 24 -or $cod -eq 10) {
            Achado 'Hardware' 'Critico' $nome "$($CodigosHardware[$cod]) (codigo $cod) - $hwid" 'Reinstalar o driver; se persistir, peca com defeito, mal encaixada ou cabo/porta ruim'
        } else {
            $desc = if ($CodigosHardware.ContainsKey($cod)) { $CodigosHardware[$cod] } else { 'Erro' }
            Achado 'Dispositivos' 'Aviso' $nome "$desc (codigo $cod) - $hwid" "Reiniciar e rodar Atualizar. Catalogo: $link"
        }
    }
    if (-not $problemas.Count) { Achado 'Dispositivos' 'OK' 'Gerenciador de Dispositivos' 'Nenhum dispositivo com erro' }
    if ($ausentes.Count) {
        Achado 'Dispositivos' 'Info' 'Dispositivos desconectados' "$($ausentes.Count) dispositivo(s) ja usados que nao estao conectados agora (normal para USB/monitores)"
    }

    $video = @(Get-CimInstance Win32_VideoController)
    foreach ($v in $video | Where-Object { $_.Name -match 'Basic Display|Basico|Standard VGA|VGA padr' }) {
        Achado 'Dispositivos' 'Aviso' $v.Name 'Placa de video sem driver do fabricante' 'Rodar Atualizar'
    }
}

function Testar-Componentes($Maq) {
    Titulo 'Componentes esperados'
    $nics = @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue)
    if (-not $nics.Count) {
        Achado 'Hardware' 'Critico' 'Rede' 'Nenhuma placa de rede fisica detectada' 'Verificar placa/driver; a placa pode estar desativada na BIOS ou com defeito'
    } else {
        foreach ($n in $nics) { Achado 'Hardware' 'OK' "Rede: $($n.Name)" "$($n.InterfaceDescription) - $($n.Status)" }
    }
    $wifi = $nics | Where-Object { $_.PhysicalMediaType -match '802\.11' -or $_.InterfaceDescription -match 'Wi-?Fi|Wireless|WLAN|802\.11' }
    if ($Maq.Portatil -and -not $wifi) {
        Achado 'Hardware' 'Critico' 'Wi-Fi' 'Notebook sem placa Wi-Fi detectada' 'Placa Wi-Fi ausente, desconectada, desativada na BIOS ou sem driver'
    }

    $som = @(Get-CimInstance Win32_SoundDevice -ErrorAction SilentlyContinue)
    if (-not $som.Count) { Achado 'Hardware' 'Aviso' 'Audio' 'Nenhum dispositivo de audio detectado' 'Verificar driver de audio / chipset' }
    else { Achado 'Hardware' 'OK' 'Audio' (($som | Select-Object -ExpandProperty Name) -join '; ') }

    if ($Maq.Portatil) {
        $cam = @(Tentar { Get-PnpDevice -PresentOnly -Class Camera, Image -ErrorAction Stop } |
            Where-Object { $_.Class -eq 'Camera' -or $_.FriendlyName -match 'cam|video' })
        if (-not $cam.Count) { Achado 'Hardware' 'Aviso' 'Webcam' 'Notebook sem webcam detectada' 'Pode estar desligada por tecla/chave fisica, na BIOS, ou com cabo solto' }
        else { Achado 'Hardware' 'OK' 'Webcam' (($cam | Select-Object -ExpandProperty FriendlyName) -join '; ') }

        $bat = @(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue)
        if (-not $bat.Count) { Achado 'Hardware' 'Critico' 'Bateria' 'Notebook sem bateria detectada' 'Bateria ausente, desconectada ou morta' }
    }
}

function Testar-Bateria($Maq) {
    if (-not $Maq.Portatil) { return }
    Titulo 'Bateria'
    $proj = @(Tentar { Get-CimInstance -Namespace root\wmi -ClassName BatteryStaticData -ErrorAction Stop })
    $cheia = @(Tentar { Get-CimInstance -Namespace root\wmi -ClassName BatteryFullChargedCapacity -ErrorAction Stop })
    $design = ($proj | Measure-Object DesignedCapacity -Sum).Sum
    $atual = ($cheia | Measure-Object FullChargedCapacity -Sum).Sum
    if (-not $design -or -not $atual) {
        $motivo = if (Testar-Admin) { 'Driver nao informa capacidade' } else { 'Leitura exige administrador' }
        Achado 'Bateria' 'Info' 'Capacidade' $motivo; return
    }
    $saude = [math]::Round(100 * $atual / $design)
    $det = "$saude% da capacidade original ($atual de $design mWh)"
    if ($saude -lt 50) { Achado 'Bateria' 'Critico' 'Desgaste' $det 'Trocar a bateria' }
    elseif ($saude -lt 70) { Achado 'Bateria' 'Aviso' 'Desgaste' $det 'Planejar troca da bateria' }
    else { Achado 'Bateria' 'OK' 'Desgaste' $det }
}

function Testar-Discos {
    Titulo 'Discos'
    $discos = @(Tentar { Get-PhysicalDisk -ErrorAction Stop })
    foreach ($d in $discos) {
        $nome = "$($d.FriendlyName) ($($d.MediaType), $([math]::Round($d.Size / 1GB)) GB)"
        if ($d.HealthStatus -ne 'Healthy') {
            Achado 'Disco' 'Critico' $nome "Saude: $($d.HealthStatus) / $($d.OperationalStatus -join ',')" 'Fazer backup imediato e trocar o disco'
        } else {
            Achado 'Disco' 'OK' $nome 'Saude: Healthy'
        }
        $r = Tentar { $d | Get-StorageReliabilityCounter -ErrorAction Stop }
        if ($r) {
            if ($r.Wear -ge 80) { Achado 'Disco' 'Critico' $nome "Desgaste do SSD em $($r.Wear)%" 'Trocar o SSD' }
            elseif ($r.Wear -ge 50) { Achado 'Disco' 'Aviso' $nome "Desgaste do SSD em $($r.Wear)%" 'Planejar troca' }
            if ($r.ReadErrorsUncorrected -gt 0) { Achado 'Disco' 'Critico' $nome "$($r.ReadErrorsUncorrected) erros de leitura nao corrigidos" 'Backup imediato; disco falhando' }
            if ($r.Temperature -ge 65) { Achado 'Disco' 'Aviso' $nome "Temperatura $($r.Temperature) C" 'Verificar ventilacao' }
        }
    }
    $smart = @(Tentar { Get-CimInstance -Namespace root\wmi -ClassName MSStorageDriver_FailurePredictStatus -ErrorAction Stop })
    foreach ($s in $smart | Where-Object { $_.PredictFailure }) {
        Achado 'Disco' 'Critico' $s.InstanceName 'SMART prevendo falha do disco' 'Backup imediato e troca do disco'
    }
    $c = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$($env:SystemDrive)'"
    $livre = [math]::Round(100 * $c.FreeSpace / $c.Size)
    if ($livre -lt 10) { Achado 'Disco' 'Aviso' "Unidade $($env:SystemDrive)" "Apenas $livre% livre" 'Liberar espaco (atualizacoes podem falhar)' }
}

function Testar-Memoria($Maq) {
    Titulo 'Memoria'
    $mods = @(Get-CimInstance Win32_PhysicalMemory)
    $slots = (Get-CimInstance Win32_PhysicalMemoryArray | Where-Object { $_.Use -eq 3 } | Measure-Object MemoryDevices -Sum).Sum
    $instGB = [math]::Round((($mods | Measure-Object Capacity -Sum).Sum) / 1GB, 1)
    $desc = ($mods | ForEach-Object { "$($_.DeviceLocator): $([math]::Round($_.Capacity / 1GB))GB $($_.Speed)MHz" }) -join '; '
    Achado 'Memoria' 'Info' 'Modulos' "$($mods.Count) de $slots slot(s), $instGB GB instalados, $($Maq.MemoriaGB) GB utilizaveis - $desc"
    if ($instGB -gt 0 -and $Maq.MemoriaGB / $instGB -lt 0.75) {
        Achado 'Memoria' 'Aviso' 'Memoria utilizavel' "Windows usa so $($Maq.MemoriaGB) de $instGB GB" 'Pente com defeito/mal encaixado, ou muita memoria reservada para video na BIOS'
    }
}

function Contar-Eventos([hashtable]$Filtro) {
    $Filtro.LogName = 'System'
    $Filtro.StartTime = (Get-Date).AddDays(-$Dias)
    @(Tentar { Get-WinEvent -FilterHashtable $Filtro -ErrorAction Stop }).Count
}

function Testar-Eventos {
    Titulo "Erros de hardware no log (ultimos $Dias dias)"
    $whea = Contar-Eventos @{ ProviderName = 'Microsoft-Windows-WHEA-Logger' }
    $controladora = (Contar-Eventos @{ ProviderName = 'Microsoft-Windows-Ntfs'; Id = 55 }) +
                    (Contar-Eventos @{ ProviderName = 'stornvme', 'storahci', 'iaStorAC', 'iaStorVD'; Id = 129, 9, 11 })
    $tela = Contar-Eventos @{ ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; Id = 1001 }
    $desl = Contar-Eventos @{ ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 41 }

    if ($whea -ge 10) { Achado 'Eventos' 'Critico' 'Erros de hardware (WHEA)' "$whea ocorrencias" 'Falha de CPU, memoria ou barramento PCIe; testar memoria (mdsched) e verificar superaquecimento' }
    elseif ($whea -gt 0) { Achado 'Eventos' 'Aviso' 'Erros de hardware (WHEA)' "$whea ocorrencias" 'Acompanhar; rodar teste de memoria (mdsched)' }

    $evDisco = @(Tentar { Get-WinEvent -ErrorAction Stop -FilterHashtable @{
        LogName = 'System'; ProviderName = 'disk'; Id = 7, 11, 51, 153; StartTime = (Get-Date).AddDays(-$Dias) } })
    $discos = @(Tentar { Get-Disk -ErrorAction Stop })
    foreach ($g in $evDisco | Group-Object { if ($_.Message -match 'Harddisk(\d+)') { [int]$Matches[1] } else { -1 } }) {
        $num = [int]$g.Name
        $d = $discos | Where-Object { $_.Number -eq $num } | Select-Object -First 1
        $externo = (-not $d) -or $d.BusType -eq 'USB' -or $d.BusType -eq 'SD'
        $nome = if ($d) { "Disco $num - $($d.FriendlyName) ($($d.BusType))" } elseif ($num -ge 0) { "Disco $num (nao conectado agora)" } else { 'Disco nao identificado' }
        $det = "$($g.Count) erros de leitura/controlador, ultimo em $($g.Group[0].TimeCreated.ToString('dd/MM HH:mm'))"
        if ($externo) {
            Achado 'Eventos' 'Aviso' $nome $det 'Pendrive/HD externo/leitor de cartao com defeito ou porta USB ruim'
        } elseif ($g.Count -ge 5) {
            Achado 'Eventos' 'Critico' $nome $det 'Disco interno falhando ou conector ruim; fazer backup imediato'
        } else {
            Achado 'Eventos' 'Aviso' $nome $det 'Rodar chkdsk e acompanhar'
        }
    }
    if ($controladora -gt 0) { Achado 'Eventos' 'Aviso' 'Controladora de disco / NTFS' "$controladora ocorrencias" 'Rodar chkdsk; verificar driver de armazenamento' }
    $disco = $evDisco.Count + $controladora
    if ($tela -gt 0) { Achado 'Eventos' 'Aviso' 'Telas azuis' "$tela ocorrencias" 'Ver dumps em C:\Windows\Minidump; drivers ou memoria' }
    if ($desl -ge 3) { Achado 'Eventos' 'Aviso' 'Desligamentos inesperados' "$desl ocorrencias" 'Fonte, bateria, superaquecimento ou travamentos' }
    if (-not ($whea + $disco + $tela) -and $desl -lt 3) { Achado 'Eventos' 'OK' 'Log do sistema' 'Sem erros de hardware relevantes' }
}

function Testar-Temperatura {
    $zonas = @(Tentar { Get-CimInstance -Namespace root\wmi -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction Stop })
    foreach ($z in $zonas) {
        $c = [math]::Round($z.CurrentTemperature / 10 - 273.15)
        if ($c -ge 90) { Achado 'Hardware' 'Critico' 'Temperatura' "$c C em $($z.InstanceName)" 'Limpar ventoinha/dissipador, trocar pasta termica' }
        elseif ($c -ge 80) { Achado 'Hardware' 'Aviso' 'Temperatura' "$c C em $($z.InstanceName)" 'Verificar ventilacao' }
    }
}

# ---------------------------------------------------------------- Windows Update

function Buscar-DriversWU {
    Titulo 'Drivers no Windows Update (pode levar alguns minutos)'
    $sessao = New-Object -ComObject Microsoft.Update.Session
    $busca = $sessao.CreateUpdateSearcher()
    $busca.ServerSelection = 2   # Windows Update direto, mesmo em PCs gerenciados por WSUS
    $res = $busca.Search("IsInstalled=0 and Type='Driver' and IsHidden=0")
    $lista = @()
    foreach ($u in $res.Updates) { $lista += $u }
    if (-not $lista.Count) { Achado 'Drivers' 'OK' 'Windows Update' 'Nenhum driver pendente' }
    foreach ($u in $lista) {
        Achado 'Drivers' 'Info' $u.Title "Disponivel: $($u.DriverClass) $($u.DriverVerDate.ToString('yyyy-MM-dd'))" 'Rodar Atualizar'
    }
    return @{ Sessao = $sessao; Updates = $lista }
}

function Instalar-DriversWU {
    $r = Buscar-DriversWU
    if (-not $r.Updates.Count) { return }
    $col = New-Object -ComObject Microsoft.Update.UpdateColl
    foreach ($u in $r.Updates) { if (-not $u.EulaAccepted) { $u.AcceptEula() }; [void]$col.Add($u) }

    Escrever "  Baixando $($col.Count) driver(s)..." 'Yellow'
    $dl = $r.Sessao.CreateUpdateDownloader(); $dl.Updates = $col; [void]$dl.Download()

    Escrever '  Instalando...' 'Yellow'
    $inst = $r.Sessao.CreateUpdateInstaller(); $inst.Updates = $col
    $res = $inst.Install()
    $textos = @{ 2 = 'OK'; 3 = 'OK com avisos'; 4 = 'FALHOU'; 5 = 'Abortado' }
    for ($i = 0; $i -lt $col.Count; $i++) {
        $rc = $res.GetUpdateResult($i).ResultCode
        $cor = if ($rc -le 3) { 'Green' } else { 'Red' }
        Escrever ("  [{0}] {1}" -f $textos[[int]$rc], $col.Item($i).Title) $cor
    }
    if ($res.RebootRequired) { $script:ReiniciarNecessario = $true }
}

# ---------------------------------------------------------------- Fabricante

function Instalar-Winget([string[]]$Ids) {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { Escrever '  winget indisponivel nesta maquina.' 'Red'; return $false }
    foreach ($id in $Ids) {
        Escrever "  Instalando $id via winget..." 'Yellow'
        winget install --id $id -e --silent --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Null
        if ($LASTEXITCODE -eq 0 -or $LASTEXITCODE -eq -1978335189) { return $true }   # -1978335189 = ja instalado
    }
    return $false
}

function Achar-Exe([string[]]$Caminhos, [string]$Nome, [string[]]$Raizes = @()) {
    foreach ($c in $Caminhos) { if (Test-Path $c) { return $c } }
    foreach ($r in $Raizes | Where-Object { Test-Path $_ }) {
        $f = Get-ChildItem -Path $r -Filter $Nome -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($f) { return $f.FullName }
    }
    return $null
}

function Atualizar-Fabricante($Maq) {
    Titulo "Ferramenta do fabricante ($($Maq.Fabricante))"
    switch ($Maq.FabTipo) {
        'Dell' {
            $caminhos = 'C:\Program Files\Dell\CommandUpdate\dcu-cli.exe', 'C:\Program Files (x86)\Dell\CommandUpdate\dcu-cli.exe'
            $exe = Achar-Exe $caminhos 'dcu-cli.exe'
            if (-not $exe -and (Instalar-Winget 'Dell.CommandUpdate.Universal', 'Dell.CommandUpdate')) { $exe = Achar-Exe $caminhos 'dcu-cli.exe' }
            if (-not $exe) { Escrever '  Dell Command Update nao disponivel.' 'Red'; return }
            & $exe /applyUpdates -updateType=driver -reboot=disable -silent | Out-Host
            switch ($LASTEXITCODE) {
                0 { Escrever '  Drivers Dell aplicados.' 'Green' }
                1 { Escrever '  Drivers Dell aplicados (reinicio necessario).' 'Green'; $script:ReiniciarNecessario = $true }
                5 { Escrever '  Ha um reinicio pendente; reinicie e rode de novo.' 'Yellow'; $script:ReiniciarNecessario = $true }
                500 { Escrever '  Nenhuma atualizacao Dell pendente.' 'Green' }
                default { Escrever "  Dell Command Update retornou codigo $LASTEXITCODE." 'Yellow' }
            }
        }
        'Lenovo' {
            $caminhos = @('C:\Program Files (x86)\Lenovo\System Update\tvsu.exe')
            $exe = Achar-Exe $caminhos 'tvsu.exe'
            if (-not $exe -and (Instalar-Winget 'Lenovo.SystemUpdate')) { $exe = Achar-Exe $caminhos 'tvsu.exe' }
            if (-not $exe) { Escrever '  Lenovo System Update nao disponivel.' 'Red'; return }
            $argumentos = '/CM -search A -action INSTALL -includerebootpackages 1,3,4 -noicon -noreboot -nolicense'
            $chave = 'HKLM:\SOFTWARE\Policies\Lenovo\System Update\UserSettings\General'
            New-Item -Path $chave -Force | Out-Null
            Set-ItemProperty -Path $chave -Name AdminCommandLine -Value $argumentos
            Start-Process -FilePath $exe -ArgumentList $argumentos -Wait
            Escrever '  Lenovo System Update concluido.' 'Green'
            $script:ReiniciarNecessario = $true
        }
        'HP' {
            $raizes = 'C:\Program Files\HP', 'C:\Program Files (x86)\HP', 'C:\SWSetup', "$env:LOCALAPPDATA\Microsoft\WinGet\Packages"
            $exe = Achar-Exe @() 'HPImageAssistant.exe' $raizes
            if (-not $exe -and (Instalar-Winget 'HP.ImageAssistant')) { $exe = Achar-Exe @() 'HPImageAssistant.exe' $raizes }
            if (-not $exe) { Escrever '  HP Image Assistant nao disponivel.' 'Red'; return }
            $pastaHP = Join-Path $env:TEMP 'HPIA'
            $argumentos = "/Operation:Analyze /Action:Install /Category:Drivers /Selection:All /Silent /Noninteractive /ReportFolder:`"$pastaHP\Relatorio`" /SoftpaqDownloadFolder:`"$pastaHP\Softpaqs`""
            $p = Start-Process -FilePath $exe -ArgumentList $argumentos -Wait -PassThru
            switch ($p.ExitCode) {
                0 { Escrever '  Drivers HP aplicados.' 'Green' }
                256 { Escrever '  Nenhuma atualizacao HP pendente.' 'Green' }
                3010 { Escrever '  Drivers HP aplicados (reinicio necessario).' 'Green'; $script:ReiniciarNecessario = $true }
                default { Escrever "  HP Image Assistant retornou codigo $($p.ExitCode). Relatorio em $pastaHP\Relatorio" 'Yellow' }
            }
        }
        default {
            Escrever '  Fabricante sem ferramenta automatica suportada (Acer, Asus, Positivo, montado etc).' 'Yellow'
            Escrever '  Os drivers vem do Windows Update. Para o restante, baixe o pacote no site do fabricante' 'Yellow'
            Escrever "  (modelo: $($Maq.Modelo), serial: $($Maq.Serial)) e use a opcao InstalarLocal." 'Yellow'
        }
    }
}

# ---------------------------------------------------------------- Acoes

function Rodar-Diagnostico($Maq) {
    Testar-Dispositivos
    Testar-Componentes $Maq
    Testar-Bateria $Maq
    Testar-Discos
    Testar-Memoria $Maq
    Testar-Eventos
    Testar-Temperatura
    if (-not $SemWindowsUpdate) { Tentar { [void](Buscar-DriversWU) } }
}

function Criar-PontoRestauracao {
    if ($SemPontoRestauracao) { return }
    Titulo 'Ponto de restauracao'
    try {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
        Checkpoint-Computer -Description 'Antes de atualizar drivers (Drivers-Saude)' -RestorePointType MODIFY_SETTINGS
        Escrever '  Ponto de restauracao criado.' 'Green'
    } catch {
        Escrever "  Nao foi possivel criar ($($_.Exception.Message)). O Windows so permite um a cada 24h." 'Yellow'
    }
}

function Rodar-Atualizar($Maq) {
    Criar-PontoRestauracao
    if (-not $SemWindowsUpdate) {
        try { Instalar-DriversWU } catch { Escrever "  Windows Update falhou: $($_.Exception.Message)" 'Red' }
    }
    if (-not $SemFabricante) {
        try { Atualizar-Fabricante $Maq } catch { Escrever "  Ferramenta do fabricante falhou: $($_.Exception.Message)" 'Red' }
    }
    Titulo 'Reescaneando dispositivos'
    pnputil /scan-devices | Out-Null
    Escrever '  Concluido.' 'Green'
}

function Rodar-InstalarLocal {
    if (-not $Pasta) { $Pasta = Read-Host 'Pasta com os drivers (.inf), ex: E:\Drivers' }
    $Pasta = $Pasta.Trim('"')
    if (-not (Test-Path $Pasta)) { throw "Pasta nao encontrada: $Pasta" }
    $infs = @(Get-ChildItem -Path $Pasta -Filter *.inf -Recurse -ErrorAction SilentlyContinue)
    if (-not $infs.Count) { throw "Nenhum .inf em $Pasta. Se for .exe/.zip do fabricante, extraia ou execute o instalador." }
    Titulo "Instalando $($infs.Count) driver(s) de $Pasta"
    pnputil /add-driver (Join-Path $Pasta '*.inf') /subdirs /install | Out-Host
    if ($LASTEXITCODE -eq 3010) { $script:ReiniciarNecessario = $true }
    pnputil /scan-devices | Out-Null
}

function Rodar-Backup {
    $destino = Join-Path $Base ("backup-drivers\{0}-{1:yyyyMMdd-HHmm}" -f $env:COMPUTERNAME, (Get-Date))
    New-Item -ItemType Directory -Path $destino -Force | Out-Null
    Titulo "Exportando drivers para $destino"
    $r = Export-WindowsDriver -Online -Destination $destino
    Escrever "  $(@($r).Count) driver(s) exportados. Para reinstalar: InstalarLocal -Pasta `"$destino`"" 'Green'
}

function Salvar-Relatorio($Maq) {
    if (-not $Achados.Count) { return }
    $pastaRel = Join-Path $Base 'relatorios'
    New-Item -ItemType Directory -Path $pastaRel -Force | Out-Null
    $arq = Join-Path $pastaRel ("{0}-{1:yyyyMMdd-HHmm}.html" -f $Maq.Nome, (Get-Date))
    $ordem = @{ Critico = 0; Aviso = 1; Info = 2; OK = 3 }
    $estilo = @'
<style>
body{font-family:Segoe UI,Arial;margin:20px;color:#222} table{border-collapse:collapse;width:100%;margin-bottom:20px}
th,td{border:1px solid #ccc;padding:6px;text-align:left;font-size:13px;vertical-align:top} th{background:#eee}
tr.Critico td:first-child{background:#f8d0d0;font-weight:bold} tr.Aviso td:first-child{background:#fbeec2}
tr.OK td:first-child{background:#d6f0d6}
</style>
'@
    $cab = $Maq | ConvertTo-Html -As List -Fragment
    $tab = $Achados | Sort-Object { $ordem[$_.Severidade] }, Categoria |
        ConvertTo-Html -Fragment -Property Severidade, Categoria, Item, Detalhe, Recomendacao
    $tab = $tab -replace '<tr><td>(Critico|Aviso|Info|OK)</td>', '<tr class="$1"><td>$1</td>'
    $html = ConvertTo-Html -Head $estilo -Title "Diagnostico $($Maq.Nome)" -Body (
        "<h2>Diagnostico de drivers e hardware - $($Maq.Nome)</h2><p>$(Get-Date -Format 'dd/MM/yyyy HH:mm')</p>" +
        ($cab -join '') + '<h3>Achados</h3>' + ($tab -join ''))
    $html | Set-Content -Path $arq -Encoding UTF8

    $crit = @($Achados | Where-Object Severidade -eq 'Critico').Count
    $avis = @($Achados | Where-Object Severidade -eq 'Aviso').Count
    Titulo 'Resumo'
    Escrever "  Criticos: $crit   Avisos: $avis" $(if ($crit) { 'Red' } elseif ($avis) { 'Yellow' } else { 'Green' })
    Escrever "  Relatorio: $arq" 'Cyan'
}

# ---------------------------------------------------------------- Inicio

$admin = Testar-Admin
if (-not $admin -and $Acao -ne 'Diagnostico') { throw 'Execute como Administrador (ou use o Drivers-Saude.bat).' }

$pastaLog = Join-Path $Base 'logs'
New-Item -ItemType Directory -Path $pastaLog -Force | Out-Null
Start-Transcript -Path (Join-Path $pastaLog ("{0}-{1:yyyyMMdd-HHmmss}.log" -f $env:COMPUTERNAME, (Get-Date))) | Out-Null

try {
    $maq = Obter-Maquina
    Titulo 'Maquina'
    Escrever ("  {0} | {1} {2} | serial {3} | BIOS {4}" -f $maq.Nome, $maq.Fabricante, $maq.Modelo, $maq.Serial, $maq.BIOS)
    Escrever ("  {0} | {1} | {2} GB RAM" -f $maq.Windows, $(if ($maq.Portatil) { 'Notebook' } else { 'Desktop' }), $maq.MemoriaGB)
    if (-not $admin) { Escrever '  Sem privilegio de administrador: verificacoes de disco/SMART podem ficar incompletas.' 'Yellow' }

    switch ($Acao) {
        'Diagnostico'   { Rodar-Diagnostico $maq }
        'Atualizar'     { Rodar-Atualizar $maq }
        'InstalarLocal' { Rodar-InstalarLocal }
        'Backup'        { Rodar-Backup }
        'Completo'      {
            Rodar-Diagnostico $maq
            Rodar-Atualizar $maq
            $Achados.Clear()
            Titulo 'Diagnostico final'
            $SemWindowsUpdate = $true
            Rodar-Diagnostico $maq
        }
    }
    Salvar-Relatorio $maq
    if ($script:ReiniciarNecessario) { Escrever "`n  REINICIE o computador para concluir a instalacao dos drivers." 'Magenta' }
} finally {
    Stop-Transcript | Out-Null
}
