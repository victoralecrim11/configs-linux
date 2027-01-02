# Instalação isolada de ferramentas

Sem especificar um modo isolado, `install.sh` aplica o perfil Dev Fullstack. Para instalar **uma ou várias ferramentas e suas dependências necessárias**, use `--install-only NOME` ou o atalho `--NOME-only`.

```bash
cd ~/configs-linux
git pull --ff-only
bash install.sh --list-tools
bash install.sh --vscode-only --dry-run
bash install.sh --vscode-only --yes
# Equivalente:
bash install.sh --install-only vscode --yes

# Lote (simule antes de instalar):
bash install.sh --obsidian-only --ai-only --dotnet-only --rider-only --dry-run
bash install.sh --obsidian-only --ai-only --dotnet-only --rider-only --yes
# A opção genérica pode ser repetida ou misturada com atalhos:
bash install.sh --install-only obsidian --install-only ai --dotnet-only --rider-only --yes
```

Os atalhos e a lista são gerados a partir do catálogo fechado em `lib/only-tools.sh`. Não é possível passar um pacote ou URL arbitrário. Você pode repetir `--install-only NOME`, combinar atalhos `--NOME-only` e misturar ambas as formas. Não combine o lote com `--profile`, consultas ou comandos de manutenção, nem com extras `--with-*` do perfil. As exceções legadas continuam funcionando sozinhas ou no lote: `--browsers-only --with-chrome --with-edge --with-firefox` e `--docker-only --with-docker-desktop`. O último instala Engine + Desktop; `--docker-desktop-only` solicita apenas o Desktop (e dependências do fornecedor).

## Comportamento do lote

- Valida todos os nomes e combinações antes de iniciar a instalação; `--dry-run` mostra a fila inteira sem modificar o sistema.
- Executa sequencialmente na ordem informada. Seletores legados de navegadores expandem Chrome, Edge e Firefox nessa ordem; Docker Desktop é acrescentado após Engine quando solicitado por `--with-docker-desktop`.
- Elimina duplicatas explícitas, inclusive aliases. Grupos como `--ai-only` ainda verificam suas dependências e membros; aplicativos já instalados, como Obsidian via Flatpak, são reaproveitados.
- Se uma ferramenta falhar, interrompe o lote com seu código de saída. As anteriores não sofrem rollback; corrija a falha e repita o comando ou instale as restantes. `--yes` confirma a instalação do lote, mas senha sudo e prompts externos podem ser necessários.
- A barra invertida só é necessária para quebrar o comando em linhas: use `\` no fim da linha, sem espaços depois dela, ou escreva tudo em uma linha.

## Principais ferramentas

Use cada nome com `--NOME-only` ou `--install-only NOME`. Consulte `--list-tools` para a lista completa, incluindo utilitários menores e fontes.

| Categoria | Nomes |
| --- | --- |
| Navegadores (Flatpak) | chrome, edge, firefox |
| IDEs | vscode, vscode-flatpak, rider, theia, eclipse, antigravity |
| Linguagens e runtimes | git, gh, python, pip, pipx, node (nativo), nvm (NVM + Node LTS no HOME), mise, nix, java, maven, php (PHP + Composer/extensões), composer, dotnet (.NET 10 nativo), dotnet10 (HOME), dotnet11 (HOME) |
| IA e MCP | claude-code, claude-desktop, chatgpt-desktop, codex, openclaude, opencode, gemini, desktop-commander, agy, google-sdks, lm-studio |
| Banco de dados | dbeaver (DBeaver Community via Flathub, sem servidor) |
| Produtividade | onlyoffice (ONLYOFFICE Desktop Editors via Flathub) |
| Apps | downloader-studio, obsidian, whatsie |
| Contêineres, VMs e rede | docker, docker-desktop, virtualbox, warp |
| Windows / jogos | wine, winetricks, bottles, lutris, heroic |
| Diagnóstico | cpu-x, plocate, ripgrep, inxi, lshw, smartmontools, nvme-cli, lm-sensors, htop, btop, smem, powertop, fio, gsmartcontrol, gnome-disk-utility |
| Integração e fontes | flatpak, copyq, touchegg, xdotool, gnome-system-monitor, dconf-cli, fira-code, jetbrains-mono, inter, fonts |

```bash
bash install.sh --chrome-only --yes
bash install.sh --obsidian-only --yes
bash install.sh --dbeaver-only --yes
bash install.sh --onlyoffice-only --yes
bash install.sh --codex-only --yes
bash install.sh --docker-desktop-only --yes
bash install.sh --downloader-studio-only --yes
```

O DBeaver Community usa o ID `io.dbeaver.DBeaverCommunity` no [Flathub](https://flathub.org/apps/io.dbeaver.DBeaverCommunity), pacote comunitário não verificado. O [site do DBeaver](https://dbeaver.io/download/) documenta essa opção. É apenas um cliente gráfico: nenhum servidor SQL, JDK nativo, credencial ou conexão é configurado pelo script. Execute `flatpak run io.dbeaver.DBeaverCommunity` ou abra pelo menu.

O ONLYOFFICE Desktop Editors usa o ID verificado `org.onlyoffice.desktopeditors` no [Flathub](https://flathub.org/apps/org.onlyoffice.desktopeditors). Edita documentos, planilhas, apresentações e PDFs. O script não remove suítes existentes, não altera associações e não configura nuvem, servidor ou autostart. Abra pelo menu ou execute `flatpak run org.onlyoffice.desktopeditors`.

## Grupos opcionais

Os grupos `--ai-only`, `--native-stack-only`, `--system-tools-only` (alias legado `--tools-only`), `--windows-apps-only`, `--windows-games-only` e `--fonts-only` instalam o conjunto da categoria, não o perfil inteiro. Para uma única ferramenta membro, selecione o nome individual. `--with-all-tools` continua sendo opção do perfil e não é ferramenta isolada.

## O que muda e o que fica intacto

- Nenhuma aplicação do perfil, temas, ícones, papel de parede, atalhos, dock ou política global de inicialização; nenhum registro Dev Fullstack é criado/alterado. Os modos legados Docker e VirtualBox também não chamam mais a política global de startup.
- Apps Flatpak usam Flathub no escopo existente, sem fallback nativo e sem instalar a loja. As CLIs npm individuais usam NVM/Node quando necessário e instalam apenas o pacote solicitado (não o grupo de IA). O módulo NVM não edita o bashrc/zshrc no modo isolado. Caso necessário, carregue manualmente `~/.nvm/nvm.sh` ou use `nvm use default` na sessão.
- O instalador pode instalar dependências obrigatórias, criar lançadores específicos, preparar repositórios e serviços do aplicativo solicitado. Instaladores oficiais podem alterar a configuração própria, inclusive shell no caso de Nix; o pacote nativo pode iniciar seu serviço durante postinst. Em Arch/CachyOS, Pacman exige upgrade completo. A instalação não é um sandbox nem promete zero mudanças do sistema.
- Antes de usar `--yes`, revise `--dry-run`. A simulação não baixa pacotes nem confirma disponibilidade em tempo real. A execução reutiliza as validações de arquitetura, distribuição, assinatura e hardware de cada módulo. Falhas são propagadas; apps parcialmente instalados podem exigir reparo manual. Não execute `sudo bash install.sh`.
- Consulte o app pelo menu, pelo comando ou por `flatpak list --app`. `--verify-profile` continua verificando os extras registrados pelo perfil, não a instalação isolada.
