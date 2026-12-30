# The Escapists 2 — Tradução PT-BR 🇧🇷

**Versão 7 · Windows / Steam · Tradução de fãs não oficial**

[Português](#português) | [English](#english)

## Português

Projeto de tradução de *The Escapists 2* para português brasileiro, com suporte aos textos do jogo base e às tabelas de localização das DLCs. A tradução é aplicada localmente à sua própria cópia legítima do jogo: nenhum arquivo original do jogo é distribuído neste repositório.

### Estado da tradução

| Indicador | V7 |
|---|---:|
| Campos efetivamente traduzidos | 7.477 |
| Tabelas de localização para PC | 31 |
| Cobertura dos campos de texto preenchidos | 7.628 / 7.632 (99,95%) |

Inclui interface, configurações, itens, receitas, tutoriais, missões, diálogos, cenas narrativas, editor de prisões e textos de DLCs. Nomes próprios, teclas e alguns termos convenientes foram preservados. Quatro linhas internas ou malformadas não foram modificadas. A cobertura textual não equivale a uma revisão integral no jogo: podem existir problemas de contexto, acentuação em fontes e textos longos.

### Requisitos

- Windows com Windows PowerShell 5.1 (incluído normalmente no Windows 10/11).
- Cópia legítima de The Escapists 2 na Steam, com a versão compatível identificada abaixo. As DLCs são opcionais; o patch não as desbloqueia.
- Espaço em disco para um backup de aproximadamente 100 MB e uma cópia temporária de aproximadamente 100 MB.

### Instalação rápida

1. No GitHub, selecione **Code → Download ZIP** (ou clone o repositório).
2. Extraia **todo** o ZIP para uma pasta comum; não execute o instalador dentro do ZIP.
3. Feche The Escapists 2.
4. Execute `Install-PTBR.cmd` com um duplo clique. O instalador procura automaticamente o jogo nas bibliotecas Steam. Se não encontrar, cole a pasta do jogo (Steam → Biblioteca → The Escapists 2 → Gerenciar → Explorar arquivos locais).
5. Confira o caminho exibido e confirme com **S**. Aguarde a compilação e a mensagem de sucesso. Pode levar alguns minutos.
6. Inicie o jogo pela Steam e selecione o idioma **English** nas opções. Essa coluna é substituída pelo PT-BR.

Não é necessário baixar executáveis de terceiros. Os scripts `.cmd` e `.ps1` estão disponíveis para auditoria; eles não acessam a rede, não modificam configurações permanentes de segurança e não pedem elevação automática. Se o Windows bloquear scripts baixados da internet, revise o código e, somente se confiar na origem, abra as propriedades do ZIP e escolha **Desbloquear**, caso a opção exista, antes de extrair novamente. Não desative o antivírus nem reduza a segurança global do PowerShell. Se houver uma política organizacional, respeite-a.

### Atualização e desinstalação

- **Atualizar:** obtenha a versão mais recente do repositório e execute `Install-PTBR.cmd` novamente. A V7 reconhece as versões anteriores deste projeto e usa o backup original para reconstruir a tradução. Se a V7 já estiver instalada, encerra sem alterar arquivos.
- **Desinstalar:** feche o jogo e execute `Uninstall-PTBR.cmd`. Confirme a pasta e pressione **S**. O arquivo original é restaurado e o backup permanece disponível.
- **Alternativa:** a opção da Steam **Propriedades → Arquivos instalados → Verificar integridade dos arquivos** pode restaurar os arquivos distribuídos pelo jogo. Após uma atualização da Steam, talvez seja necessário aguardar uma nova versão da tradução; não force o patch sobre uma compilação desconhecida.

### Compatibilidade e segurança

A V7 identifica a versão Windows/Steam pelo SHA-256 do `TheEscapists2_Data/resources.assets` original, não por uma suposição sobre o número da versão. O instalador rejeita versões desconhecidas e backups inválidos. Ele altera exclusivamente esse arquivo e conserva um backup `resources.assets.ptbr-prototipo.bak`; não altera DLLs, saves, executáveis, conteúdo desbloqueado ou outros idiomas.

**Multiplayer:** os textos da interface estão incluídos, mas a compatibilidade em partidas online ainda não foi confirmada. Recomendamos testar offline primeiro. Não há garantia de aceitação de mods por serviços online.

### Relatar problemas

Em caso de erro, abra uma issue neste repositório com a versão da tradução, o sistema, o texto da mensagem de erro, a prisão ou menu afetado e, se possível, uma captura. Não envie arquivos originais do jogo nem dados pessoais. Para ajudar a revisar, informe o texto exibido, contexto e sugestão em PT-BR.

### Estrutura do projeto

```text
TE2-PTBR/
├── Install-PTBR.cmd
├── Uninstall-PTBR.cmd
├── README.md
├── CHANGELOG.md
├── .gitignore
├── scripts/
│   ├── Build-PTBR.ps1
│   └── Manage-PTBR.ps1
└── translations/
    └── PTBR-v7.tsv
```

O arquivo TSV contém chaves de localização e traduções, sem a coluna original em inglês. A compilação modifica somente a coluna English das tabelas para PC, verifica variáveis e marcadores de formato e confere os demais objetos do arquivo Unity. Para versões futuras, revise o dicionário em UTF-8, preserve chaves e marcadores e teste a compilação antes de gerar novos hashes.

### Validação técnica

Hashes SHA-256 da versão compatível:

| Arquivo | SHA-256 |
|---|---|
| Original Steam | `B28F9D5C8BED671236A0BAE751C5188A2FB9389408F62D82E391B4E3D16F7354` |
| Gerado pela V7 | `52241F38430F1246705457A40255A4EFD6B34B1C7BF6B18215D343474786CF0B` |

Foram verificados os 23.568 objetos Unity, as 31 tabelas localizadas, o resultado da compilação pelo Windows PowerShell e a recuperação do original em uma cópia isolada. O jogo em execução e o multiplayer ainda precisam de testes de qualidade.

---

## English

An unofficial Brazilian Portuguese fan translation for *The Escapists 2*, covering base-game text and the localization tables for DLCs. The patch is built locally from your own legitimate copy; this repository does not distribute the game's original assets.

### Translation status

| Metric | V7 |
|---|---:|
| Text fields actually changed | 7,477 |
| PC localization tables | 31 |
| Coverage of populated text fields | 7,628 / 7,632 (99.95%) |

Includes UI, settings, items, crafting, tutorials, quests, dialogue, cutscenes, prison editor and DLC text. Proper names, key names and selected terms were preserved. Four internal or malformed lines were left untouched. Text coverage is not the same as complete in-game quality assurance; contextual, font and layout issues may remain.

### Requirements

- Windows with Windows PowerShell 5.1 (normally included in Windows 10/11).
- A legitimate Steam copy of The Escapists 2 with the compatible build identified by the original SHA-256 hash above. DLCs are optional and are not unlocked by the patch.
- Enough free storage for a roughly 100 MB backup and a roughly 100 MB temporary copy.

### Quick installation

1. Select **Code → Download ZIP** on GitHub (or clone the repository).
2. Extract the entire archive into a normal folder; do not run the installer from inside the ZIP.
3. Close The Escapists 2.
4. Double-click `Install-PTBR.cmd`. It detects Steam libraries automatically. If detection fails, paste the game directory (Steam Library → The Escapists 2 → Manage → Browse local files).
5. Check the displayed path and press **Y** to confirm. Wait for the local build and success message. It may take a few minutes.
6. Launch the game via Steam and select **English** in the language options. The patch replaces that language column with Brazilian Portuguese.

No third-party executable is required. The `.cmd` and `.ps1` scripts are available to inspect; they do not access the network, permanently change security settings or automatically elevate privileges. If Windows blocks internet-downloaded scripts, inspect the source first and, only if you trust the archive, use the ZIP's Properties → **Unblock** option if available, before extracting it again. Do not disable antivirus protection or lower global PowerShell security settings. Respect any organizational security policies.

### Updating and uninstalling

- **Update:** download the latest repository version and run `Install-PTBR.cmd` again. V7 recognizes prior versions of this project and rebuilds from the original backup; it exits without changing files if V7 is already installed.
- **Uninstall:** close the game, run `Uninstall-PTBR.cmd`, verify the directory and press **Y**. The original is restored and the backup is retained.
- **Alternative:** Steam's **Properties → Installed Files → Verify integrity of game files** may restore the official files. A Steam update may require a new translation build; do not force a patch on an unknown game build.

### Compatibility and troubleshooting

The patch checks the original game's SHA-256 and refuses unknown assets and invalid backups. Only `TheEscapists2_Data/resources.assets` is changed. The backup is `resources.assets.ptbr-prototipo.bak`. No DLLs, saves, executables, unlocks or other language columns are changed. Multiplayer compatibility has not been confirmed; test offline first.

Report issues with the translation version, operating system, affected prison/menu, error message, a screenshot if possible and the suggested correction. Do not upload original game files or personal information. The technical validation, source and repository layout are described in the Portuguese section above. The portable compiler, installation and restoration were tested using local copies; in-game QA is still pending.

### Credits / Direitos e créditos

This is an independent, unofficial fan project. The Escapists 2 and its original content belong to their respective rights holders, including Team17 and the game's developers. The project is not affiliated with or endorsed by them. The translation was created from the legitimate local game copy, without using a third-party translation. This beta is available for community testing; please respect the rights of the original content holders. No license for the original game or third-party content is granted here.

Este é um projeto independente, sem vínculo com os desenvolvedores ou a publicadora. Os direitos do jogo e de seu conteúdo original permanecem com seus titulares. A tradução beta está disponível para testes da comunidade. Não redistribua arquivos originais do jogo e respeite os direitos dos titulares.
