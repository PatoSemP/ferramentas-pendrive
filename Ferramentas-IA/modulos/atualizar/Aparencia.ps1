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
        cmd /c "mode con: cols=118 lines=36" | Out-Null
    } catch { }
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
    $linha = "  [{0}] {1,3}%  {2}" -f $bar, $Porcento, $Texto
    Write-Host ("`r" + $linha.PadRight(110)) -NoNewline -ForegroundColor $Cor
    if ($Porcento -ge 100) { Write-Host '' }
}

Set-FontePainel
