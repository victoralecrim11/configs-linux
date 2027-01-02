# Linux clean: desenvolvimento isolado por projeto

**Instalação sem perfil:** execute `bash install.sh --list-tools` e escolha uma ou várias ferramentas com `--NOME-only` ou repita `--install-only NOME`, com `--dry-run`/`--yes`. Consulte [instalação isolada](instalacao-isolada.md) para o catálogo e as dependências.

**Dev Fullstack** é o único perfil e instala Git/gh, Python 3, ferramentas básicas, Zsh com PATH gerenciado, NVM/Node LTS, Mise, SDK .NET 10 no HOME, fontes e Flatpak. Os SDKs e apps pesados são extras. O wallpaper Dev Fullstack é aplicado por padrão em Cinnamon X11, KDE Plasma Wayland e XFCE compatíveis; temas, ícones, docks e centralização do painel permanecem independentes. Consulte o [README](../README.md#wallpaper-e-centralização-da-barra). A dock Cinnamon existente, CopyQ, Touchégg e essenciais são preservados; outros opcionais ficam manuais.

## Instalação

```bash
bash install.sh --profile dev-fullstack --with-nix --with-vscode --dry-run
bash install.sh --profile dev-fullstack --with-nix --with-vscode
bash install.sh --verify-profile dev-fullstack
```

`--with-native-stack` instala PHP/Composer e .NET nativos; em Dev Fullstack também compiladores, Java 21, Maven e ferramentas Python. `--with-dotnet` seleciona o SDK/runtime .NET nativo (em vez de instalar uma cópia no HOME). `--with-ai` inclui as CLIs, apps de IA/notas, SDKs Google em venvs e IDEs Antigravity/Eclipse. `--with-docker`, `--with-virtualbox`, `--with-system-tools`, `--with-whatsie` e `--with-vscode` são independentes. `--with-rider` instala JetBrains Rider nativo no HOME, sem Toolbox, daemon ou autostart; `--with-theia` instala Eclipse Theia IDE via AppImage oficial x86_64 e acrescenta JDK 21/Maven, sem ativar toda a stack nativa; consulte [uso e extensões Java](instalacao.md#eclipse-theia-para-java). `--with-windows-apps` instala Wine, Winetricks e Bottles em desktop x86_64; `--with-windows-games` adiciona Lutris e Heroic separadamente. [Detalhes](instalacao.md#aplicativos-e-jogos-windows). `--with-dbeaver` inclui o DBeaver Community via Flatpak, cliente SQL sem instalar servidor. `--with-onlyoffice` inclui ONLYOFFICE Desktop Editors via Flatpak, sem instalar servidor ou configurar a nuvem. `--with-all-tools` inclui Rider, Theia, DBeaver, ONLYOFFICE e o módulo de aplicativos Windows em desktop conforme arquitetura e recupera o conjunto amplo anterior (sem jogos, Nix, Node da distro, navegadores ou Docker Desktop não solicitados). `--with-warp` instala a VPN Cloudflare WARP apenas quando solicitado; `--warp-only` instala somente o cliente. Não integra `--with-all-tools` nem registra/conecta automaticamente. Todos os demais comandos isolados continuam disponíveis.

## Aplicativos isolados (Flatpak-first)

A meta é reduzir dependências APT/Pacman/DNF/Zypper específicas de aplicativos, sem quebrar o ambiente de desenvolvimento. Flatpak ainda precisa do motor, dos portais e dos runtimes; usa espaço em disco e não garante menor RAM.

| Aplicativos | Canal no instalador |
| --- | --- |
| Chrome, Edge, Firefox | Flathub (`com.google.Chrome`, `com.microsoft.Edge`, `org.mozilla.firefox`) |
| CPU-X | Flathub (`io.github.thetumultuousunicornofdarkness.cpu-x`) com `--with-system-tools` ou `--tools-only`; recursos privilegiados podem ser limitados |
| VS Code | `--with-vscode-flatpak` (`com.visualstudio.code`), alternativa ao `--with-vscode` nativo |
| DBeaver Community | `--with-dbeaver` ou `--dbeaver-only` (`io.dbeaver.DBeaverCommunity`), novo `--with-all-tools` em desktop |
| ONLYOFFICE Desktop Editors | `--with-onlyoffice` ou `--onlyoffice-only` (`org.onlyoffice.desktopeditors`), novo `--with-all-tools` em desktop |
| Obsidian, Eclipse Java, Whatsie, Bottles, Lutris, Heroic | Já usam Flatpak; extras existentes |
| Rider, Theia, LM Studio, NVM, Mise e SDK .NET da base | Distribuições próprias no HOME, sem adicionar feeds APT |
| CopyQ, Touchégg, Wine/Winetricks, Docker, VirtualBox, WARP, GSmartControl, Discos GNOME e CLIs de hardware | Nativos: integração com sessão, dispositivos, kernel, rede, privilégios ou CLI |
| Claude Desktop, ChatGPT Desktop e Video Downloader Studio | Distribuições nativas previstas pelos projetos; sem trocar por clientes comunitários não equivalentes |

```bash
# Somente navegadores, sem aplicar perfil ou modificar a inicializacao:
bash install.sh --browsers-only --with-chrome --with-edge --with-firefox --dry-run
bash install.sh --browsers-only --with-chrome --with-edge --with-firefox
# Perfil clean com os extras escolhidos:
bash install.sh --with-chrome --with-edge --with-firefox --with-whatsie --with-vscode-flatpak
flatpak list --app
flatpak update
```

O instalador reutiliza Flathub no escopo de usuário ou sistema, dando preferência ao usuário quando ambos existem. Se Flatpak estiver ausente, instala apenas o motor no modo de navegadores; não instala loja gráfica nesse modo. Não há fallback APT/AUR/RPM para esses apps, não há remoção de versões nativas, importação automática de perfis, mudança de navegador padrão ou overrides de sandbox. Chrome, Edge, DBeaver Community e VS Code são empacotamentos comunitários não verificados pelos fornecedores; Firefox é verificado pela Mozilla e ONLYOFFICE pelo fornecedor. Revise os detalhes nos links oficiais do Flathub antes de usar.

**VS Code:** a alternativa comunitária pode exigir SDKs/extensões de runtime e configuração do terminal para acessar ferramentas do host. Não substitui automaticamente as configurações, extensões, integração MCP ou backup do VS Code nativo. As flags das duas variantes são mutuamente exclusivas; `--with-all-tools --with-vscode-flatpak` escolhe a variante Flatpak sem instalar o Code nativo. Para o menor acoplamento, evite `--with-all-tools` e selecione apenas extras necessários.

**Video Downloader Studio:** os navegadores Flatpak mantêm os perfis em `~/.var/app/<ID>/` e têm restrições de sandbox. A integração de captura/perfis do Studio não foi validada com essas variantes; mantenha seu navegador nativo para automação, se necessário. Não desabilitamos sandbox nem copiamos cookies/perfis.

Referências: [Chrome](https://flathub.org/apps/com.google.Chrome), [Edge](https://flathub.org/apps/com.microsoft.Edge), [Firefox](https://flathub.org/apps/org.mozilla.firefox), [VS Code e limitações](https://github.com/flathub/com.visualstudio.code#usage), [CPU-X](https://flathub.org/apps/io.github.thetumultuousunicornofdarkness.cpu-x), [DBeaver Community](https://flathub.org/apps/io.dbeaver.DBeaverCommunity), [ONLYOFFICE](https://flathub.org/apps/org.onlyoffice.desktopeditors).

### Video Downloader Studio

O módulo `--with-downloader-studio` instala o pacote nativo do [Video Downloader Studio](https://github.com/victoralecrim11/video-downloader-studio) pelo repositório assinado do projeto (fingerprint `A082E68B63055EDF5AAA062957FFA837E15AB2FA`). É incluído em novas execuções de `--with-all-tools` em desktop x86_64 compatível. Não faz parte da base clean. A opção `--with-downloader-studio` executa o perfil Dev Fullstack junto com o Studio; `--downloader-studio-only` instala apenas o aplicativo e as dependências necessárias, sem aplicar perfil, ajustes visuais, inicialização ou registro Dev.

```bash
# Somente Studio (sem aplicar Dev Fullstack):
bash install.sh --downloader-studio-only --dry-run
bash install.sh --downloader-studio-only
# Perfil Dev Fullstack com Studio:
bash install.sh --with-downloader-studio
bash install.sh --verify-profile dev-fullstack
```

Suporte inicial: Debian 13/LMDE 7, Mint 22/27, Ubuntu 24.04/26.04, Arch/CachyOS, Fedora 44 (somente x86_64, sessão gráfica detectada). Outras combinações recebem aviso (no modo isolado, retorna erro sem instalar); nenhum pacote de outra distro é forçado. O modo isolado aceita `--yes` para confirmar a instalação e `--dry-run` para simular, sem combinar com extras de perfil; outros seletores isolados podem entrar no mesmo lote. Em Arch/CachyOS, a atualização completa obrigatória do Pacman pode atualizar outros pacotes já instalados. APT usa Signed-By, Pacman exige assinatura e atualização completa, DNF usa gpgcheck e repo_gpgcheck. O instalador preserva instalações e fontes existentes; se já houver uma fonte mas o app estiver ausente, revise-a e instale pelo gerenciador nativo. Não abre o programa, instala extensão, autentica contas nem configura autostart. Os motores externos podem ser instalados pela aba Configurações do Studio. Use somente conteúdo autorizado. [Documentação do repositório assinado](https://github.com/victoralecrim11/video-downloader-studio/blob/main/docs/LINUX-REPOSITORIES.md).

## Mise (sem daemon nem sudo)

Instalador oficial via HTTPS, no HOME, preservando cópias existentes. O módulo Mise isolado não ativa hooks nem modifica Bash/Zsh/Fish. No Dev Fullstack e em `--zsh-only`, o bloco do Zsh ativa Mise existente e depois NVM, preservando configurações anteriores. Use o executável já disponível ou `~/.local/bin/mise` se não estiver no PATH.

```bash
mise exec python@3.12 -- python --version
mise exec java@21 -- java -version
# Dentro de um projeto Node, escolha Mise OU NVM para o runtime:
mise exec node@22 -- node --version
```

Para projetos reproduzíveis, grave versões no `mise.toml` do projeto e revise/trust apenas configurações conhecidas. Não instale as mesmas versões em NVM e Mise sem necessidade. Para configurar uma sessão de Zsh sem aplicar o perfil, use `--zsh-only`; veja [documentação oficial](https://mise.jdx.dev/shell-setup.html).

## SDK .NET 10 (C# / ASP.NET, sem repositório adicional)

Dev Fullstack reutiliza SDK 10 funcional com os runtimes .NET/ASP.NET Core se já existir. Caso contrário, baixam o SDK LTS oficial para `~/.dotnet` sem sudo; o SDK inclui os dois runtimes. Não instalamos SDKs sem suporte ou versões duplicadas por padrão. Com `--with-dotnet11`, também instalamos o SDK .NET 11 STS e seus runtimes lado a lado no HOME; 10 LTS continua a base. .NET 8 e 9 estão fora do suporte oficial desde novembro de 2026. O instalador não sobrescreve links do usuário; se preciso, adicione o diretório apenas à sessão:

```bash
export DOTNET_ROOT="$HOME/.dotnet"
export PATH="$DOTNET_ROOT:$PATH"
dotnet --list-sdks
dotnet --list-runtimes
dotnet --info
```

Se optar pela instalação nativa `--with-dotnet` ou `--with-native-stack`, não é criada outra cópia no HOME. Bibliotecas nativas como ICU/OpenSSL podem ser exigidas pela plataforma; não trocamos bibliotecas nem repositórios automaticamente para forçar compatibilidade. Para outros SDKs, use `global.json` no projeto e instale a versão exata sob demanda. Consulte [instalação .NET oficial](https://learn.microsoft.com/pt-br/dotnet/core/install/linux-scripted-manual).

## Nix (opt-in)

`--with-nix` usa o instalador oficial multiusuário para Linux x86_64/aarch64 com systemd. Ele pode solicitar sudo, cria /nix, usuários de build, arquivos de perfil e unidades systemd; usa flakes. Não instala pacotes globais Nix, não desativa SELinux/AppArmor nem sandbox e não tenta reparar /nix automaticamente. Se falhar, verifique a documentação e o log. A política lean-startup desabilita a inicialização automática das unidades conhecidas nix-daemon.service/socket (sem parar processos existentes), com backup restaurável. Para usar Nix após reboot, abra um terminal novo e inicie o socket:

```bash
sudo systemctl start nix-daemon.socket
nix --version
nix shell nixpkgs#ripgrep -c rg --version
nix develop
```

`nix develop` requer flake do projeto; use lockfile para fixar as dependências. Nix também usa disco para a store e caches; confira antes de limpar (`nix store gc` remove caminhos sem referências). Não apague /nix à mão nem use `autoremove` indiscriminadamente. Veja [instalação oficial](https://nix.dev/install-nix).

## Migração sem quebrar o sistema

- Rode `--dry-run` e faça snapshot/backup antes de instalar em uma máquina real.
- O novo perfil não desinstala dependências de execuções antigas, não troca o desktop, não força remoção de pacotes, não modifica a política de assinatura e não desativa serviços essenciais.
- Novas instalações não puxam grandes conjuntos desnecessários; sistemas existentes precisam de inventário e revisão individual antes de remover qualquer item. Use `--diagnose-ram` para avaliar processos/boot e `--lean-startup --dry-run` para revisar opcionais.
- O status registra somente módulos solicitados; registros v1 preservam as regras antigas até uma nova execução. A presença do gerenciador não prova execução de runtimes ou containers.
- Para containers, use o Docker opcional. Nenhum motor é instalado na base clean; instalações e dados anteriores são preservados.

Sem promessa de consumo de RAM fixo: hardware, sessão, drivers, cache e apps influenciam o resultado.
