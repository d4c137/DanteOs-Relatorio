@"
# DanteOs — Ferramenta Portátil de Diagnóstico e Laudo Técnico

Utilitário portátil desenvolvido para assistência técnica, manutenção preventiva e auditoria de patrimônio, capaz de coletar especificações completas de hardware e sistema operacional e gerar laudos técnicos em PDF prontos para impressão.

## Funcionalidades

- **Coleta Completa de Hardware:** Placa-mãe, número de série, processador, módulos de memória RAM (capacidade, tipo e frequência), placa(s) de vídeo, discos internos (ignorando mídias removíveis/pendrives), partições, saúde da bateria e endereços MAC.
- **Multiplataforma e Ambientes Live:**
  - **Windows & Windows PE (Strelec / Hirens):** Execução via PowerShell (`Relatorio.ps1` e scripts `.bat`).
  - **Linux & Live USB/CD:** Binário nativo autossuficiente em C# (.NET 8.0) com leitura direta de `/sys`, `/proc`, `lspci` e `dmidecode`.
- **Personalização de OS:** Inserção rápida de **Tombo/Patrimônio**, **Observações Técnicas**, logomarca customizada (`logo.jpg`) e opção de layout em **meia folha** para acoplar à Ordem de Serviço.
- **Exportação Automática:** Geração silenciosa de PDF via navegador headless, com fallback automático para HTML em ambientes sem suporte gráfico.

## Estrutura do Projeto

- `Relatorio.ps1` — Script principal de diagnóstico para Windows e ambientes Windows PE.
- `Gerar_Relatorio.bat` / `Gerar_Relatorio_PE.bat` — Atalhos de execução rápida para Windows instalado e WinPE.
- `DanteOsLinux/` — Código-fonte em C# (.NET 8.0) da versão nativa para Linux.
- `logo.jpg` — Logomarca exibida no cabeçalho dos laudos gerados.

## Como Usar

### No Windows / Windows PE
1. Execute o arquivo `Gerar_Relatorio.bat` (no sistema instalado) ou `Gerar_Relatorio_PE.bat` (em ambiente Live/WinPE).
2. Informe o número de **Tombo/Patrimônio** e as **Observações Técnicas** quando solicitado.
3. O laudo será salvo automaticamente na pasta `PDF` (ou `PDF_PE`) e aberto na tela.

### No Linux / Live USB
1. Copie o executável compilado `DanteOsLinux` para uma pasta com permissão de execução (ex: `/tmp` ou `~/Downloads`).
2. Conceda permissão de execução e execute como superusuário (`sudo`) para leitura completa dos seriais e módulos de RAM:
   ```bash
   chmod +x DanteOsLinux
   sudo ./DanteOsLinux