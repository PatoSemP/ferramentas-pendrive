# Ferramentas do pendrive (TI Enebra)

Painel de suporte técnico que roda direto do pendrive `FERRAMENTAS`, em qualquer PC com Windows 10 ou 11.

## Estrutura

```
Ferramentas - IA.bat            painel principal (vai na raiz do pendrive)
Ferramentas-IA/modulos/
  rede-turbo/                   ajuste de TCP e placa de rede, com backup por PC
  drivers-saude/                diagnóstico de hardware e atualização de drivers
  otimizar/                     limpeza e plano de energia para notebook
  info/                         ficha do PC para chamado
  atualizar/                    baixa a versão mais nova do GitHub (opção [U])
Atualizar-Pendrive.ps1          copia este repositório para o pendrive
```

Os programas portáteis (CPU-Z, GPU-Z, CrystalDiskInfo) e os instaladores ficam só no pendrive e não entram no git.

## Fluxo de trabalho

1. Edite ou crie um módulo em `Ferramentas-IA/modulos/<nome>/`.
2. Adicione a opção no `Ferramentas - IA.bat`.
3. Faça o commit e o push.
4. Com o pendrive conectado, rode `.\Atualizar-Pendrive.ps1`.

Outra opção é usar o **[U]** no painel em qualquer PC com internet: ele baixa a versão mais nova do GitHub direto para o pendrive.

Nenhum dos dois modos de atualização apaga nada no pendrive. Relatórios, backups e fichas gerados nas máquinas ficam no pendrive, dentro de cada módulo e em `Ferramentas-IA/fichas/`.

## Regras

- Nunca versionar certificados (`.pfx`), senhas ou `.env`. O `.gitignore` já bloqueia esses arquivos.
- Os módulos devem detectar a máquina em tempo de execução (fabricante, hardware), sem valores fixos.
- Qualquer alteração no sistema precisa ter modo de simulação ou backup e restauração.
