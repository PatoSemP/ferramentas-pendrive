# Ferramentas do pendrive (TI)

Versão **1.2.0** (`Ferramentas-IA/versao.txt`).

Painel de suporte técnico que roda direto do pendrive `FERRAMENTAS`, em qualquer PC com Windows 10 ou 11.

Ao abrir, o painel olha se existe placa de rede ativa e se a internet responde (teste de 2 segundos). Sem placa ou sem rede, abre na hora e não chama o GitHub. Com rede, consulta o GitHub: se houver commit novo, baixa, aplica e reabre. No clone deste repositório a checagem não sobrescreve os arquivos.

Menu em **duas colunas** (online à esquerda, locais à direita), resumo no topo (ok / atenção / falta) e fundo azul escuro. Fonte 22. Verde = pode usar, amarelo = internet, vermelho = falta. WinUtil, Debloat e DriverDiag continuam online. **[B]** baixa CPU-Z, GPU-Z e CrystalDiskInfo; quando os três já estão no pendrive, o botão vira **Corrigir instalação** (reinstala e atualiza). Download e instalação mostram porcentagem.

O diagnóstico (item 7) ignora erro de pendrive/USB, não trata reset NVMe 129 como falha e, no **diagnóstico final**, não relê os 30 dias de log — atualizar driver não apaga evento antigo.

## Estrutura

```
Ferramentas - IA.bat            painel principal (vai na raiz do pendrive)
Ferramentas-IA/modulos/
  rede-turbo/                   ajuste de TCP e placa de rede, com backup por PC
  drivers-saude/                diagnóstico de hardware e atualização de drivers
  otimizar/                     limpeza e plano de energia para notebook
  info/                         ficha do PC para chamado
  atualizar/                    confere o GitHub ao abrir e baixa os apps que faltam
Atualizar-Pendrive.ps1          copia este repositório para o pendrive
```

Os programas portáteis (CPU-Z, GPU-Z, CrystalDiskInfo) e os instaladores ficam só no pendrive e não entram no git.

## Fluxo de trabalho

1. Edite ou crie um módulo em `Ferramentas-IA/modulos/<nome>/`.
2. Adicione a opção no `Ferramentas - IA.bat`.
3. Faça o commit e o push.
4. Com o pendrive conectado, rode `.\Atualizar-Pendrive.ps1`.

No pendrive, a abertura do painel faz o mesmo download quando o GitHub está à frente.

Nenhum dos dois modos de atualização apaga nada no pendrive. Relatórios, backups e fichas gerados nas máquinas ficam no pendrive, dentro de cada módulo e em `Ferramentas-IA/fichas/`.

## Regras

- Nunca versionar certificados (`.pfx`), senhas ou `.env`. O `.gitignore` já bloqueia esses arquivos.
- Os módulos devem detectar a máquina em tempo de execução (fabricante, hardware), sem valores fixos.
- Qualquer alteração no sistema precisa ter modo de simulação ou backup e restauração.
