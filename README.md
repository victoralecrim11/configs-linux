# Configs Linux

Instalador modular para preparar um ambiente Linux de desenvolvimento, personalizar o desktop e manter o sistema enxuto. Detecta automaticamente APT, Pacman, DNF ou Zypper.

## Começar

**1.** Instale o Git pelo gerenciador da sua distribuição (execute somente o comando correspondente):

| Distribuição | Comando |
| --- | --- |
| Mint, LMDE, Debian, Ubuntu/Kubuntu | `sudo apt update && sudo apt install -y git` |
| CachyOS, Arch e derivados | `sudo pacman -Syu --needed git` |
| Fedora | `sudo dnf install git` |
| openSUSE | `sudo zypper install git` |

**2.** Clone o projeto e confira o sistema:

```bash
cd ~
git clone https://github.com/victoralecrim11/configs-linux.git
cd configs-linux
bash install.sh --detect
```

Se já possui o clone, confira alterações locais antes de atualizar: `git status --short --branch` e `git pull --ff-only`. Não descarte alterações pessoais.

**3.** Simule e instale o único perfil, Dev Fullstack, como usuário normal:

```bash
bash install.sh --dry-run
bash install.sh
```

O perfil padrão instala Git/gh, Python 3, Zsh com PATH de desenvolvimento, NVM/Node LTS, Mise e .NET 10 no HOME, fontes e Flatpak. `--profile dev-fullstack` e o alias histórico `--profile dev` continuam aceitos. Os antigos Premium e Full foram retirados; temas e docks são independentes e os backups existentes continuam intactos.

Faça backup/snapshot antes da instalação. **Não use `sudo bash install.sh`.** A execução do perfil confirma as etapas automaticamente; `--interactive` permite revisar cada etapa. Senha sudo, revisão AUR e diálogos externos continuam independentes.

## Extras opcionais

A base clean evita instalar SDKs pesados, apps e serviços sem solicitação.

| Opção | Inclui |
| --- | --- |
| `--with-nix` | Nix multiusuário (daemon e store) |
| `--with-native-stack` / `--with-dotnet` | Ferramentas nativas ou .NET 10 nativo |
| `--with-dotnet11` | SDK .NET 11 adicional no HOME |
| `--with-ai` / `--with-vscode` | CLIs IA, SDKs, apps Dev/IA ou VS Code nativo |
| `--with-vscode-flatpak` | VS Code via Flathub comunitário (alternativa ao nativo) |
| `--with-docker` / `--with-docker-desktop` | Engine, Compose, Buildx ou também Desktop |
| `--with-rider` | JetBrains Rider (.NET/C#), instalação nativa no HOME |
| `--with-theia` | Eclipse Theia IDE (x86_64), JDK 21 e Maven |
| `--with-dbeaver` / `--dbeaver-only` | DBeaver Community (cliente SQL) via Flathub, junto ao perfil ou isoladamente |
| `--with-onlyoffice` / `--onlyoffice-only` | ONLYOFFICE Desktop Editors via Flathub, junto ao perfil ou isoladamente |
| `--with-downloader-studio` / `--downloader-studio-only` | Video Downloader Studio via repo assinado, junto ao perfil ou isoladamente (desktop x86_64 compatível) |
| `--with-warp` / `--warp-only` | Cloudflare WARP oficial (VPN opt-in, início manual) |
| `--with-virtualbox` | VirtualBox |
| `--with-system-tools` / `--with-whatsie` | Diagnóstico, CPU-X via Flatpak, Wine ou Whatsie |
| `--with-windows-apps` | Wine, Winetricks e Bottles |
| `--with-windows-games` | Lutris e Heroic (jogos Windows, opcional) |
| `--with-chrome` / `--with-edge` / `--with-firefox` | Navegadores via Flatpak |
| `--with-node` | Node/npm nativos (NVM já incluído na base) |
| `--with-all-tools` | Módulos do conjunto amplo anterior + Rider, Theia, DBeaver, ONLYOFFICE, Studio e compatibilidade Windows em desktop (conforme arquitetura); jogos, WARP, Nix, Docker Desktop, navegadores e Node nativo continuam opt-in |

Exemplo: `bash install.sh --profile dev-fullstack --with-ai --with-vscode --dry-run`. Veja o [guia clean](docs/clean-dev.md) e [compatibilidade Windows](docs/instalacao.md#aplicativos-e-jogos-windows) e `bash install.sh --help` para a lista completa, regras e requisitos.

## Instalar uma ou várias ferramentas sem aplicar o perfil

```bash
bash install.sh --list-tools
bash install.sh --vscode-only --dry-run
bash install.sh --vscode-only --yes
bash install.sh --dbeaver-only --yes
bash install.sh --onlyoffice-only --yes
bash install.sh --zsh-only --yes
# Várias ferramentas (simule antes):
bash install.sh --obsidian-only --ai-only --dotnet-only --rider-only --dry-run
bash install.sh --obsidian-only --ai-only --dotnet-only --rider-only --yes
# Alternativa: bash install.sh --install-only vscode --install-only obsidian --yes
```

Os modos isolados instalam apenas as ferramentas escolhidas e suas dependências necessárias, em sequência. Duplicatas explícitas são ignoradas; na primeira falha, o lote para e preserva as instalações já concluídas. Ex.: `--chrome-only`, `--codex-only`, `--docker-desktop-only`, `--obsidian-only`, `--wine-only`. Consulte o [catálogo e limites](docs/instalacao-isolada.md). O perfil, visual, política global de startup e registro Dev permanecem intactos.

## Zsh e PATH de desenvolvimento

O Dev Fullstack instala o Zsh pelo gerenciador nativo e configura um bloco em `~/.zshrc` (ou `$ZDOTDIR/.zshrc`). Para aplicar somente essa configuração, sem mexer no desktop:

```bash
bash install.sh --zsh-only --dry-run
bash install.sh --zsh-only --yes
# Pode combinar com outras ferramentas:
bash install.sh --zsh-only --ai-only --yes
zsh
```

O PATH inclui binários locais, .NET e suas ferramentas, perfis Nix, exportações Flatpak, shims Mise e diretórios do sistema. Carrega NVM/Node padrão e ativa Mise quando existentes, sem fixar versões nem duplicar caminhos. O .NET do HOME precede o nativo quando existe. O bloco preserva o restante do arquivo (backup `.zshrc.bak-configs-linux.*`); não instala NVM/Mise ou outros runtimes no modo `--zsh-only`, não troca o shell de login e não instala frameworks/temas de terminal. Para abrir Zsh por padrão, altere o shell de login manualmente, se desejar. [Detalhes e restauração](docs/instalacao-isolada.md#zsh-e-path-de-desenvolvimento).

## Instalar somente o Video Downloader Studio

```bash
bash install.sh --downloader-studio-only --dry-run
bash install.sh --downloader-studio-only
```

Não aplica o perfil Dev Fullstack nem instala os demais extras. Veja [requisitos e canais do Studio](docs/clean-dev.md#video-downloader-studio).

## Aplicativos isolados (Flatpak)

```bash
bash install.sh --browsers-only --with-chrome --with-edge --with-firefox --dry-run
bash install.sh --browsers-only --with-chrome --with-edge --with-firefox
```

Navegadores, DBeaver Community, ONLYOFFICE, CPU-X e demais apps compatíveis usam Flathub, sem adicionar feeds APT dos navegadores. VS Code Flatpak é opt-in; o nativo continua recomendado para integração com SDKs e MCP. Nenhum navegador ou perfil existente é removido. Veja a [política Flatpak-first](docs/clean-dev.md#aplicativos-isolados-flatpak-first).

## Compatibilidade visual

| Desktop | Recursos |
| --- | --- |
| KDE Plasma 6 (Wayland) | Krema, painel, temas, presets e Magic Lamp |
| Cinnamon (X11) | Plank, painel, temas, gestos, CopyQ e Magic Lamp |
| XFCE | Barra de tarefas só com ícones; Magic Lamp Compiz opcional no Mint X11 |
| Outros / sem sessão gráfica | Recursos comuns e desenvolvimento; visual parcial |

Os backends e desktops têm disponibilidade variável de pacotes. Teste em VM; suporte adaptativo não garante homologação de todas as combinações.

### Wallpaper e centralização da barra

O perfil Dev Fullstack aplica por padrão a imagem escura com faixas vermelha e azul, incluída em `assets/dev-fullstack-wallpaper.png` (extraída do print do Victor, sem a barra). A imagem é copiada para o diretório de dados do usuário; não depende do clone, download, pacote ou daemon. O ajuste tenta Cinnamon X11, KDE Plasma Wayland e XFCE, somente com sessão gráfica e comandos nativos disponíveis. Os modos de instalação isolada não alteram o wallpaper.

Para aplicar somente o wallpaper ou centralizar o painel nativo do Cinnamon (sem instalar dock), execute no terminal gráfico, sem sudo:

```bash
bash scripts/wallpaper-dev.sh --dry-run
bash scripts/wallpaper-dev.sh --apply
bash scripts/wallpaper-dev.sh --restore # Cinnamon: fundo anterior
bash scripts/centralizar-barra-cinnamon.sh --dry-run
bash scripts/centralizar-barra-cinnamon.sh --apply
bash scripts/centralizar-barra-cinnamon.sh --restore
```

A centralização é opcional: move menu, lançadores e lista de janelas para o centro, preserva os demais applets, tamanho, posição e IDs. Requer painel horizontal único, menu e lista de janelas nativos. O backup específico permite desfazer a centralização sem restaurar temas; layouts multipainel são preservados. Use `--status` para ver applets. Não altera a dock nem instala serviços. No KDE Plasma, o script existente `bash scripts/centralizar-barra-kde.sh --aplicar` continua disponível.

## Comandos úteis

```bash
bash install.sh --help
bash install.sh --status
bash install.sh --verify-profile dev-fullstack
bash install.sh --check-session
bash install.sh --diagnose-ram
bash install.sh --lean-startup --dry-run
```

Para listar/aplicar estilos, use `scripts/perfis-kde.sh` ou `scripts/perfis-cinnamon.sh` de acordo com o desktop (consulte os guias abaixo).

### Restaurar o visual

```bash
bash install.sh --restore-desktop --dry-run
bash install.sh --restore-desktop
```

Para reparar o início automático da dock Cinnamon X11 sem reinstalar o perfil: `bash scripts/perfis-cinnamon.sh dock repair`.

Cinnamon recupera o primeiro snapshot visual registrado; XFCE recupera rótulos da barra e Magic Lamp quando existirem backups. Instalações antigas do XFCE sem backup: `bash install.sh --xfce-taskbar labels` apenas volta a exibir rótulos. KDE: `bash scripts/perfis-kde.sh restaurar-ultimo`.

**A restauração visual não desinstala pacotes nem reverte o sistema inteiro.** Para rollback integral, é necessário um snapshot anterior do sistema/VM; sem ele, audite o histórico de instalação antes de remover componentes.

## Documentação

| Guia | Conteúdo |
| --- | --- |
| [Instalação e módulos](docs/instalacao.md) | Perfis, distribuições, opções e pacotes |
| [Desenvolvimento clean](docs/clean-dev.md) | Mise, NVM, SDKs .NET, Nix e isolamento |
| [KDE](docs/perfis-visuais.md) · [Cinnamon](docs/perfis-cinnamon.md) · [XFCE](docs/xfce-magic-lamp.md) | Perfis, dock, efeitos, barra e recuperação |
| [Recursos visuais](docs/recursos-visuais.md) | Temas, fontes e atalhos |
| [Solução de problemas](docs/solucao-de-problemas.md) · [LMDE em VM](docs/lmde7.md) | Diagnóstico e recuperação |
| [Status](docs/status-instalacao.md) · [Manutenção e testes](docs/manutencao.md) | Inventário e arquitetura para contribuir |
| [Referência completa](docs/referencia-completa.md) | Todos os procedimentos detalhados |

Consulte as licenças dos programas e recursos de terceiros disponibilizados.
