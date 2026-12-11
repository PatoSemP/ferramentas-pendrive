# Fonte 22 e barra de porcentagem. Fundo azul escuro, texto branco.
$script:BarraLargura = 32
$script:FontePainel = 22

function Set-FontePainel {
    param([int]$Tamanho = $script:FontePainel)
    try {
        $ui = $Host.UI.RawUI
        $ui.BackgroundColor = 'DarkBlue'
        $ui.ForegroundColor = 'White'
        if (-not ([System.Management.Automation.PSTypeName]'ConsFontePainel').Type) {
            Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class ConsFontePainel {
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
  public struct FONT {
    public uint cbSize;
    public uint nFont;
    public short dwFontSizeX;
    public short dwFontSizeY;
    public int FontFamily;
    public int FontWeight;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]
    public string FaceName;
  }
  [DllImport("kernel32.dll", SetLastError = true)] public static extern IntPtr GetStdHandle(int n);
  [DllImport("kernel32.dll", SetLastError = true)] public static extern bool SetCurrentConsoleFontEx(IntPtr h, bool max, ref FONT info);
  public static void Aplicar(short tamanho) {
    FONT inf = new FONT();
    inf.cbSize = (uint)Marshal.SizeOf(inf);
    inf.FaceName = "Consolas";
    inf.dwFontSizeY = tamanho;
    inf.FontWeight = 400;
    inf.FontFamily = 54;
    SetCurrentConsoleFontEx(GetStdHandle(-11), false, ref inf);
  }
}
"@
        }
        [ConsFontePainel]::Aplicar([int16]$Tamanho)
        cmd /c "mode con: cols=110 lines=48" | Out-Null
        try {
            $ui = $Host.UI.RawUI
            $ui.BufferSize = New-Object System.Management.Automation.Host.Size 110, 4000
        } catch { }
    } catch { }
}

$script:Cancelado = $false

function Test-TeclaCancelar {
    try {
        while ([Console]::KeyAvailable) {
            $k = [Console]::ReadKey($true)
            if ($k.Key -eq 'C' -or $k.Key -eq 'Escape') { return $true }
        }
    } catch { }
    return $false
}

function Confirm-NaoCancelado {
    if ($script:Cancelado -or (Test-TeclaCancelar)) {
        $script:Cancelado = $true
        throw 'cancelado pelo usuario'
    }
}

function Write-Barra {
    param(
        [int]$Porcento,
        [string]$Texto = '',
        [string]$Cor = 'Cyan'
    )
    if ($Porcento -lt 0) { $Porcento = 0 }
    if ($Porcento -gt 100) { $Porcento = 100 }
    $cheio = [int][math]::Round($script:BarraLargura * $Porcento / 100)
    $bar = ('#' * $cheio).PadRight($script:BarraLargura, '-')
    $extra = if ($Porcento -lt 100) { '  [C] cancelar' } else { '' }
    $linha = "  [{0}] {1,3}%  {2}{3}" -f $bar, $Porcento, $Texto, $extra
    Write-Host ("`r" + $linha.PadRight(108)) -NoNewline -ForegroundColor $Cor
    if ($Porcento -ge 100) { Write-Host '' }
}

function Fim-Barra { Write-Host '' }

function Wait-ProcessoBarra {
    param(
        [Parameter(Mandatory)][string]$Arquivo,
        [string[]]$Argumentos = @(),
        [string]$Texto = 'executando'
    )
    Write-Barra 0 $Texto
    $p = Start-Process -FilePath $Arquivo -ArgumentList $Argumentos -PassThru -WindowStyle Hidden
    $inicio = Get-Date
    while (-not $p.HasExited) {
        Start-Sleep -Milliseconds 400
        if (Test-TeclaCancelar) {
            $script:Cancelado = $true
            cmd /c "taskkill /PID $($p.Id) /T /F" | Out-Null
            Write-Host ''
            Write-Host '  Cancelado.' -ForegroundColor Yellow
            return -2
        }
        $s = [int]((Get-Date) - $inicio).TotalSeconds
        Write-Barra 0 ("{0}  {1}s" -f $Texto, $s)
    }
    Write-Barra 100 ("{0}  {1}s" -f $Texto, [int]((Get-Date) - $inicio).TotalSeconds)
    return $p.ExitCode
}

Set-FontePainel
