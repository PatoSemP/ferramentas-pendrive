# Drivers e Saúde do Hardware

Diagnostica drivers e hardware e atualiza drivers em qualquer PC com Windows 10 ou 11. Fabricante, modelo, tipo de máquina (notebook ou desktop), placas, discos e bateria são detectados na hora.

## Uso

Copie a pasta para a máquina (ou rode de um pendrive ou pasta de rede) e dê dois cliques em `Drivers-Saude.bat`:

1. Diagnóstico: não altera nada.
2. Atualizar drivers.
3. Completo: diagnóstico, atualização e diagnóstico final.
4. Instalar drivers de uma pasta local ou pendrive (todos os `.inf`, inclusive em subpastas).
5. Backup dos drivers instalados (dá para reinstalar depois com a opção 4).

Pela linha de comando:

```powershell
.\Drivers-Saude.ps1                                   # diagnóstico
.\Drivers-Saude.ps1 -Acao Atualizar [-SemFabricante] [-SemWindowsUpdate]
.\Drivers-Saude.ps1 -Acao InstalarLocal -Pasta E:\Drivers
.\Drivers-Saude.ps1 -Acao Backup
```

## De onde vêm os drivers

| Fonte | Quando |
|---|---|
| Windows Update | Sempre. Consulta direto a Microsoft, mesmo em PCs com WSUS |
| Dell Command Update | Máquinas Dell (instala via winget se faltar) |
| Lenovo System Update | Máquinas Lenovo (instala via winget se faltar) |
| HP Image Assistant | Máquinas HP (instala via winget se faltar) |
| Pasta local | Opção 4: pacote baixado do site do fabricante, pendrive ou backup |
| Driver store do Windows | `pnputil /scan-devices` ao final da atualização |

Outros fabricantes (Acer, Asus, Positivo, PC montado) usam o Windows Update e a pasta local. Para cada dispositivo sem driver, o relatório traz um link de busca no Microsoft Update Catalog pelo ID do hardware.

## O que o diagnóstico verifica

- Dispositivos com erro no Gerenciador de Dispositivos, separando problema de driver de suspeita de hardware (códigos 10, 24, 41 e 43).
- Componentes esperados que faltam: placa de rede, Wi-Fi, áudio e, em notebooks, webcam e bateria.
- Discos: saúde, desgaste de SSD, erros de leitura, temperatura, aviso SMART e espaço livre.
- Bateria: porcentagem da capacidade original.
- Memória: pentes por slot e memória instalada contra a utilizável.
- Log do sistema: erros de hardware (WHEA), erros por disco (indicando se é interno ou USB), telas azuis e desligamentos inesperados.
- Temperatura, quando o firmware informa.

O relatório HTML fica em `relatorios\` e o log completo em `logs\`. Antes de atualizar, o programa cria um ponto de restauração. Atualizações de BIOS e firmware dos fabricantes não são aplicadas, só drivers.
