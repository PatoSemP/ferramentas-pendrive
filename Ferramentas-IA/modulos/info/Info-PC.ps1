<#
.SYNOPSIS
    Ficha rapida do PC (para chamado/inventario). Mostra na tela, copia para a area de transferencia
    e salva em .\fichas no pendrive.
#>
$ErrorActionPreference = 'SilentlyContinue'

$cs   = Get-CimInstance Win32_ComputerSystem
$bios = Get-CimInstance Win32_BIOS
$os   = Get-CimInstance Win32_OperatingSystem
$cpu  = Get-CimInstance Win32_Processor | Select-Object -First 1
$gpus = (Get-CimInstance Win32_VideoController | Select-Object -ExpandProperty Name) -join '; '
$mods = Get-CimInstance Win32_PhysicalMemory
$slots = (Get-CimInstance Win32_PhysicalMemoryArray | Where-Object { $_.Use -eq 3 } | Measure-Object MemoryDevices -Sum).Sum
$discos = (Get-PhysicalDisk | ForEach-Object { "$($_.FriendlyName) $([math]::Round($_.Size / 1GB))GB $($_.MediaType) [$($_.HealthStatus)]" }) -join '; '
$c = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$($env:SystemDrive)'"
$redes = (Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway } | ForEach-Object {
    "$($_.InterfaceAlias): $($_.IPv4Address.IPAddress) gw $($_.IPv4DefaultGateway.NextHop) MAC $((Get-NetAdapter -InterfaceIndex $_.InterfaceIndex).MacAddress)"
}) -join '; '
$uptime = (Get-Date) - $os.LastBootUpTime

$ficha = [ordered]@{
    'Computador'      = $env:COMPUTERNAME
    'Usuario'         = "$env:USERDOMAIN\$env:USERNAME"
    'Dominio/Grupo'   = $cs.Domain
    'Fabricante'      = $cs.Manufacturer
    'Modelo'          = $cs.Model
    'Serial / Tag'    = $bios.SerialNumber
    'BIOS'            = "$($bios.SMBIOSBIOSVersion) ($($bios.ReleaseDate.ToString('dd/MM/yyyy')))"
    'Windows'         = "$($os.Caption) $((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').DisplayVersion) build $($os.BuildNumber)"
    'Instalado em'    = $os.InstallDate.ToString('dd/MM/yyyy')
    'Ligado ha'       = "{0}d {1}h {2}min" -f $uptime.Days, $uptime.Hours, $uptime.Minutes
    'Processador'     = $cpu.Name.Trim()
    'Memoria'         = "{0} GB ({1} de {2} slots)" -f [math]::Round($cs.TotalPhysicalMemory / 1GB, 1), @($mods).Count, $slots
    'Video'           = $gpus
    'Discos'          = $discos
    "Livre em $($env:SystemDrive)" = "{0} GB de {1} GB" -f [math]::Round($c.FreeSpace / 1GB), [math]::Round($c.Size / 1GB)
    'Rede'            = $redes
}

$texto = ($ficha.GetEnumerator() | ForEach-Object { '{0,-16}: {1}' -f $_.Key, $_.Value }) -join "`r`n"
Write-Host "`n$texto`n" -ForegroundColor Cyan

Set-Clipboard -Value $texto
$pasta = Join-Path $PSScriptRoot '..\..\fichas'
New-Item -ItemType Directory -Path $pasta -Force | Out-Null
$arq = Join-Path (Resolve-Path $pasta) ("{0}-{1:yyyyMMdd-HHmm}.txt" -f $env:COMPUTERNAME, (Get-Date))
Set-Content -Path $arq -Value $texto -Encoding UTF8
Write-Host "Copiado para a area de transferencia e salvo em $arq" -ForegroundColor Green
