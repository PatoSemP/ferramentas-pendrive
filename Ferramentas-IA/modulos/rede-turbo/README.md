# Turbo Rede

Ajusta a pilha TCP/IP do Windows e as placas de rede físicas conectadas para priorizar velocidade de download e upload. Faz backup antes de mudar e tem restauração.

## Uso

Dê dois cliques em `Turbo-Rede.bat` (ele pede permissão de administrador) e escolha no menu:

1. Status: mostra a configuração atual e o que ainda falta ajustar.
2. Simular: lista as mudanças sem aplicar.
3. Aplicar.
4. Aplicar e trocar o plano de energia para Alto Desempenho.
5. Restaurar o último backup.

Pela linha de comando:

```powershell
.\Turbo-Rede.ps1 -Acao Status
.\Turbo-Rede.ps1 -Acao Aplicar -Simular
.\Turbo-Rede.ps1 -Acao Aplicar -Adaptador "Ethernet" -AltoDesempenho
.\Turbo-Rede.ps1 -Acao Restaurar [-Arquivo .\backups\backup-AAAAMMDD-HHMMSS.json]
```

Ao aplicar, a placa reinicia e a rede cai por alguns segundos. Cuidado ao rodar por acesso remoto.

## O que o script altera

- **TCP:** autotuning da janela em `normal`, RSS e RSC ligados, controle de congestionamento CUBIC.
- **Placa cabeada:** buffers RX/TX e filas RSS no máximo, offloads ligados, economia de energia desligada (EEE, Green Ethernet, ULP).
- **Wi-Fi:** prefere 5 GHz, usa o padrão mais moderno (ax/ac) e, quando o driver permite, potência de transmissão máxima e desativa a economia de energia do MIMO e o U-APSD.
- **Windows:** não desliga a placa para economizar energia e desativa o `NetworkThrottlingIndex`.

Jumbo frames e MTU não são alterados, porque exigem suporte em switch e roteador.

Os backups ficam em `backups\`.
