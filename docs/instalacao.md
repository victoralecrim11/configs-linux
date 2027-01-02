# Guia de instalação e manutenção

**Instalação sem perfil:** execute `bash install.sh --list-tools` e escolha uma ou várias ferramentas com `--NOME-only` ou repita `--install-only NOME`, com `--dry-run`/`--yes`. Consulte [instalação isolada](instalacao-isolada.md) para o catálogo e as dependências.

Documentação ampliada dos perfis de instalação. Consulte também [Status de instalação](status-instalacao.md), [Problemas comuns](solucao-de-problemas.md) e o [README principal](../README.md).

## LMDE / Mint — Cinnamon

Dev Fullstack é o único perfil de instalação. A personalização Plank em Cinnamon X11 permanece independente. Veja [guia LMDE](lmde7.md) e [perfis Cinnamon](perfis-cinnamon.md). A loja é mintinstall. Os procedimentos KDE abaixo não se aplicam ao Cinnamon.

## Comece aqui: instalador multidistro v4

O instalador `install.sh` detecta distribuição, família e versão em `/etc/os-release` sem executar seu conteúdo. Na versão 4, APT, Pacman, DNF e Zypper possuem adaptadores de instalação. A versão não bloqueia uma família conhecida; controla somente feeds externos específicos. Um gerenciador ausente ou não reconhecido continua bloqueado.

A interface ativa (KDE, Cinnamon, GNOME, XFCE, MATE ou outra) é detectada separadamente. Somente Plasma 6/Wayland e Cinnamon/X11 têm presets próprios. Todos recebem a base Dev Fullstack e os recursos comuns compatíveis; não há etapa visual obrigatória. Os backends novos e versões futuras têm testes com fixtures e comandos simulados, não homologação de toda combinação em uma VM.

Para Mint 27, atualize o clone e use `bash install.sh --detect` e `bash install.sh --profile dev-fullstack --dry-run`. Verifique `Backend: mint` e `Desktop: cinnamon` (se estiver no Cinnamon). Em seguida, instale como usuário comum.


### Instalação do zero

Após instalar a distro e fazer login, abra um terminal. Use o gerenciador nativo (exemplo APT abaixo):

```bash
sudo apt update
sudo apt install -y git
# Arch/CachyOS: sudo pacman -Syu --needed git
# Fedora: sudo dnf install git
# openSUSE: sudo zypper install git
cd "$HOME"
git clone https://github.com/victoralecrim11/configs-linux.git
cd configs-linux
```

Se você já clonou o projeto, **não clone novamente**: use `cd ~/configs-linux`. Se seu clone antigo ainda está em `~/configs-linux-kubunutu`, pode continuar usando essa pasta; o nome local não precisa mudar.


### Diagnóstico, simulação e backup inicial

```bash
bash install.sh --detect
bash install.sh --check-session
bash install.sh --profile dev-fullstack --dry-run
bash scripts/alternar-barra-kde.sh salvar-original
```

O último comando deve ser executado **antes de personalizar**, quando o painel padrão já existir. Isso preserva seu layout KDE original para alternância posterior. O `--dry-run` não modifica arquivos, não utiliza `sudo` e não adiciona repositórios.


### Instalar Dev Fullstack

`bash install.sh` executa o perfil único Dev Fullstack; `--profile dev-fullstack` continua aceito. Premium, Full e o alias visual foram aposentados. A execução confirma automaticamente as etapas e extras solicitados. Use `--interactive` para revisar cada etapa ou `--dry-run` para simular. Nunca execute com sudo bash. O wallpaper padrão local é aplicado em Cinnamon X11, KDE Plasma Wayland ou XFCE compatíveis. Temas, ícones, dock e centralização de barra são gerenciados separadamente.

### Alias de compatibilidade do Dev Fullstack

O nome oficial para o usuário é `dev-fullstack`. O comando antigo `--profile dev` continua funcionando como alias para os mesmos pacotes, e `bash install.sh --verify-profile dev` também é aceito. O rastreador preserva o arquivo `dev.state` existente (não renomeia nem exclui histórico). `bash install.sh --status` apresenta o perfil como `dev-fullstack`.

```bash
bash install.sh --profile dev-fullstack --dry-run
bash install.sh --profile dev-fullstack
bash install.sh --verify-profile dev-fullstack
```

O nome "Fullstack" identifica o perfil clean. Mise, NVM e SDK .NET 10 ficam no HOME (ou reutilizam SDK compatível); Nix é opcional (`--with-nix`). Docker, VirtualBox, VS Code, stacks nativas e IA são módulos opt-in. Consulte [o guia clean](clean-dev.md). `--with-all-tools` recupera o conjunto anterior sem remover nada.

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

### Cloudflare WARP

`--with-warp` no perfil ou `--warp-only` instala o cliente oficial `cloudflare-warp` (GUI, CLI e daemon), sem registrar ou conectar automaticamente. Usa GA APT com chave dedicada Signed-By ou o repo DNF oficial com GPG; preserva fontes, instalações e inscrições existentes. Debian 12/13, Ubuntu 22.04/24.04/26.04, Mint/LMDE com base correspondente (derivados sem homologação independente), Fedora 43/44 e RHEL 9/10 (EPEL deve estar previamente configurado), x86_64/ARM64. Outras distros/versões recebem aviso; não instala AUR nem substitui Cloudflare Mesh. Em uma instalação nova sem estado anterior, o daemon fica em início manual e entradas de login do warp-taskbar fornecidas pelo sistema são ocultadas para este usuário. Se houver inscrição anterior, preserva seu serviço e autostart. A instalação requer systemd e pode iniciar temporariamente o daemon no postinst do fornecedor.

```bash
bash install.sh --warp-only --dry-run
bash install.sh --warp-only
sudo systemctl start warp-svc.service
warp-cli registration new  # somente se ainda não cadastrado; uso pessoal
warp-cli connect
warp-cli status
warp-cli disconnect
sudo systemctl stop warp-svc.service
```

Para uso corporativo, siga o cadastro Zero Trust da organização, não o cadastro pessoal. Para iniciar o daemon no boot por escolha explícita: `sudo systemctl enable warp-svc.service`. [Documentação oficial](https://developers.cloudflare.com/cloudflare-one/team-and-resources/devices/cloudflare-one-client/download/linux-package-repository/).

### Docker Engine e Docker Desktop

- Dev Fullstack: Engine nativo, CLI, Compose moderno (`docker compose`) e Buildx com `--with-docker` ou `--with-all-tools`.
- Ubuntu/Kubuntu e Debian: CE do repositório oficial assinado quando a base é reconhecida; Mint usa `UBUNTU_CODENAME` (não o codinome Mint); LMDE 6/7 usa Debian bookworm/trixie. Base desconhecida ou fonte recusada: tenta repositórios nativos, sem misturar versões.
- Fedora: CE oficial com chave verificada; outros RPM (incluindo openSUSE) usam candidatos nativos. Arch/CachyOS: `docker`, `docker-compose`, `docker-buildx` via Pacman. Não substitui Podman ou Docker existente nem remove dados; conflitos ficam parciais. Disponibilidade depende do repositório/versão.
- Desktop: opt-in, pacote oficial x86_64 DEB/RPM/Arch de build fixado 247973 (SHA-256 publicado nas [notas de versão](https://docs.docker.com/desktop/release-notes/)). Mint/LMDE, Cinnamon e versões não listadas pelo fabricante não têm garantia oficial; Arch/CachyOS é experimental. openSUSE e demais backends não contemplados: somente Engine. Requer KVM, systemd, 4 GB RAM e sessão gráfica; não funciona em toda VM. O instalador preserva a versão já instalada e não desativa verificações de assinatura do Pacman.

```bash
# Ambos, sem reinstalar o resto do perfil:
bash install.sh --docker-only --with-docker-desktop --dry-run
bash install.sh --docker-only --with-docker-desktop
# Ambos junto do perfil:
bash install.sh --profile dev-fullstack --with-docker-desktop
# Validar Engine, Compose e Buildx
docker --version
docker compose version
docker buildx version
sudo systemctl start docker
sudo docker --context default run hello-world
docker context ls
```

`--docker-only` não registra um perfil completo. O inventário do perfil Dev Fullstack verifica os três comandos/motor quando selecionados; o Desktop entra no inventário se solicitado na instalação do perfil. A verificação não confirma daemon ativo, KVM acessível nem execução de containers. O instalador não habilita o grupo `docker` automaticamente (privilégios equivalentes a root) nem inicia explicitamente serviços; pacotes da distro podem iniciar o serviço durante seu postinst. Se necessário, configure acesso KVM com `sudo usermod -aG kvm "$USER"` e encerre/reabra a sessão. O aplicativo aparece no menu; aceite os termos e configure `pass` pessoalmente. Engine e Desktop têm imagens/containers/contextos separados; use `docker context use default` ou `docker context use desktop-linux`. Evite executar ambos ao mesmo tempo para poupar RAM e portas; pare o Engine apenas depois de terminar seus containers.

Fontes: [Docker Engine](https://docs.docker.com/engine/install/) e [Docker Desktop Linux](https://docs.docker.com/desktop/setup/install/linux/).

### Extras do perfil Dev Fullstack (opcionais)

```bash
bash install.sh --profile dev-fullstack --with-node --with-docker --with-vscode
```

- `--with-node`: instala Node.js e npm da distribuição.
- `--with-docker`: inclui Docker Engine, Compose e Buildx (opcional).
- `--with-docker-desktop`: instala também o aplicativo gráfico quando compatível.
- `--with-dotnet11`: inclui também o SDK .NET 11 STS no HOME em Dev Fullstack.
- `--with-dotnet`: seleciona .NET 10 nativo no perfil, como alternativa à instalação no HOME.
- `--with-rider`: instala a versão estável do JetBrains Rider pelo tarball oficial (x86_64/ARM64), valida SHA-256 e extrai em `~/.local/opt/configs-linux-rider`. Cria atalhos de menu/CLI no usuário, preserva instalações existentes e não inicia a IDE. Também incluído em `--with-all-tools` em desktop; não altera registros legados. Gratuito para uso não comercial; use a licença apropriada no trabalho. Se o SDK .NET isolado não for detectado, selecione o executável .NET nas configurações de Toolset do Rider. [Requisitos oficiais](https://www.jetbrains.com/help/rider/Installation_guide.html).
- `--with-vscode`: instala VS Code nativo em Dev Fullstack (inclusive headless). No APT, usa feed Microsoft após confirmação; no CachyOS, usa pacote nativo ou AUR com consentimento.
- `--with-dbeaver`: DBeaver Community via [Flathub](https://flathub.org/apps/io.dbeaver.DBeaverCommunity), também incluído em novas execuções de `--with-all-tools` em desktop. Para instalar sem perfil: `bash install.sh --dbeaver-only --yes`; não configura servidores nem conexões. Veja [instalação isolada](instalacao-isolada.md).
- `--with-onlyoffice`: ONLYOFFICE Desktop Editors via [Flathub](https://flathub.org/apps/org.onlyoffice.desktopeditors), incluído em novas execuções de `--with-all-tools` em desktop. Use `bash install.sh --onlyoffice-only --yes` para instalar sem perfil. Não remove outras suítes, troca associações de arquivos ou configura contas, servidor ou autostart.
- `--with-vscode-flatpak`: alternativa comunitária, sem instalar VS Code nativo, inclusive com `--with-all-tools`. Não use junto de `--with-vscode`.
- `--with-chrome`, `--with-edge`, `--with-firefox`: navegadores somente via Flathub, sem remover cópias nativas. Veja [Flatpak-first](clean-dev.md#aplicativos-isolados-flatpak-first).

Os extras **não** são instalados implicitamente no perfil Dev Fullstack. Isso evita adicionar serviços e repositórios que você talvez não queira. Pacotes indisponíveis são informados e instalações APT com remoção de dependências são bloqueadas.

### Flatpak/Flathub integrado à loja da distribuição (padrão)

Dev Fullstack instala Flatpak e a loja da distribuição. No Debian/Kubuntu: `flatpak`, `plasma-discover`, `plasma-discover-backend-flatpak`, `kde-config-flatpak`. No CachyOS: `flatpak` e `cachyos-packageinstaller`. Nenhuma loja existente é removida. Depois, o script detecta se o remoto `flathub` já existe no escopo do usuário ou do sistema. Se não existir em nenhum deles, adiciona-o **somente ao usuário atual** com:

```bash
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
```

A configuração é idempotente e instala apps Flatpak somente quando os extras correspondentes são selecionados. Reabra a loja. No CachyOS, use Package Installer 2.0 ou posterior e habilite o suporte Flatpak nas configurações, se necessário; para atualizar, execute `sudo pacman -Syu`. faça logout/login para atualizar integrações de sessão.

```bash
flatpak remotes --show-details
# Debian/Kubuntu: dpkg-query -W flatpak plasma-discover plasma-discover-backend-flatpak kde-config-flatpak
# CachyOS: pacman -Q flatpak cachyos-packageinstaller
```

O rastreador de perfis valida a **presença dos pacotes**, não se a fonte Flathub aparece visualmente na loja gráfica. Se a rede falhar durante a configuração do remoto, a instalação retorna erro e a falha é registrada.

### CachyOS: primeira execução e cuidados com AUR

No CachyOS, inicie com `sudo pacman -Syu --needed git`, clone o repositório e rode `bash install.sh --detect` seguido de `bash install.sh --profile dev-fullstack --dry-run`. A primeira transação real do instalador realiza **upgrade completo com Pacman** antes de instalar os pacotes solicitados. Não há `pacman -Sy` isolado nem instalação automática de AUR para o perfil de desenvolvimento básico.

Os nomes dos pacotes são traduzidos internamente (ex.: `build-essential` → `base-devel`, `openjdk-21-jdk` → `jdk21-openjdk`, `fonts-inter` → `inter-font`, `plasma-discover` → `discover`). Verificação de status usa `pacman -Q`, não `dpkg-query`.

VS Code pode depender do AUR; revise PKGBUILDs e aceite a confirmação nativa. O Dev Fullstack não instala Krema automaticamente. O status verifica presença de pacotes, não a aparência.

### Presets visuais independentes

```bash
bash scripts/perfis-kde.sh instalar-presets --dry-run
bash scripts/perfis-kde.sh instalar-presets
bash scripts/perfis-kde.sh listar
```

Para ativar use `bash scripts/perfis-kde.sh aplicar NOME`. Para Cinnamon, use `bash scripts/perfis-cinnamon.sh listar`. [Guia de aparência](perfis-visuais.md).

### Alternar KDE original ↔ Premium

```bash
bash scripts/alternar-barra-kde.sh status
bash scripts/alternar-barra-kde.sh original
bash scripts/alternar-barra-kde.sh personalizada
bash scripts/alternar-barra-kde.sh backup
```

A alternância controla o painel e a dock Krema, mas **não desinstala ferramentas Dev Fullstack**. A reinstalação do Krema usa PPA no Ubuntu 26.04, OBS assinado no Debian 13 e AUR (paru/yay, com confirmação) no CachyOS. Em uma instalação nova, faça logout/login caso os efeitos ainda não estejam visíveis.


### Atualizar os scripts

```bash
cd "$HOME/configs-linux"
git pull --ff-only
```

Se aparecerem conflitos, verifique `git status` antes de atualizar. Os backups pessoais são armazenados no seu computador, fora do repositório público.


### Testes e segurança

```bash
bash tests/smoke.sh
bash install.sh --profile dev-fullstack --dry-run
```

Os testes verificam sintaxe e seleção de distro/perfil **sem instalar pacotes**. A primeira instalação real em cada sistema, especialmente CachyOS com AUR/Krema, deve ser validada em VM ou ambiente descartável antes de usar na máquina principal. A lógica de pacotes é baseada em listas revisadas e fontes oficiais do projeto; o instalador **não pesquisa e executa comandos arbitrários da internet**.


### Resolução adaptativa e limites

O catálogo em `lib/pacman.sh` traduz nomes lógicos para candidatos nativos, procura o pacote instalado e verifica candidatos disponíveis. APT simula e usa `--no-remove`; Pacman mantém upgrade completo na primeira transação; DNF e Zypper fazem uma prévia e mantêm a transação interativa, sem `--allowerasing`. Itens indisponíveis em grupos adaptativos são informados; falhas reais de transação são interrompidas. Consulte `--status` e o log de cada execução para conferir dependências faltantes.

Repositórios específicos de terceiros continuam restritos: OBS Krema Debian 13, PPA Krema Ubuntu 26.04, e feed Microsoft Debian 13 (incluindo LMDE 7 mediante consentimento). Não reutilize esses feeds em releases diferentes. Em RPM, ChatGPT Desktop e VS Code são buscados nos repositórios configurados; não se instala um DEB. Outras aplicações mantêm seus caminhos existentes (Flatpak, AppImage e instaladores próprios).

---

## Estrutura

```text
install.sh                       # Entrada unica v4; detecta a distro e o perfil
lib/
├── platform.sh                 # Deteccao de distro/versao/familia
├── core.sh                     # Backups, confirmacoes e instalacao APT
├── pacman.sh                   # Catalogo e adaptadores APT/Pacman/DNF/Zypper
├── krema.sh                    # Krema: PPA Ubuntu 26.04 / OBS Debian 13
├── common-desktop.sh           # Fontes, Flatpak e preferências comuns
└── dev.sh                      # Pacotes Developer e extras opt-in
scripts/
├── kubuntu-hybrid-setup-v1.0.2.sh  # Instalador anterior para Kubuntu
├── perfil-barra-atual-kde.sh       # Configura painel + dock (KDE)
├── alternar-barra-kde.sh           # KDE original ↔ personalizado (legado)
├── perfis-kde.sh                  # Gestao de multiplos perfis visuais KDE
└── corrigir-sweet-barra.sh        # Sweet inferior sem sobreposicao e com dock Krema
tests/
├── fixtures/                   # Exemplos de /etc/os-release
├── smoke.sh                    # Testes do instalador universal
└── perfis-kde-smoke.sh          # Testes isolados de perfis KDE
.github/workflows/smoke.yml     # Testes automaticos no GitHub
```

## Requisitos

- Distribuição com APT, Pacman, DNF ou Zypper e repositórios funcionais.
- Sessão KDE Plasma 6 Wayland para Krema ou Cinnamon X11 para Plank; não é requisito do Dev.
- Bash, systemd e acesso administrativo **apenas quando solicitado pelo instalador**.
- Revise os scripts e seus repositórios externos antes da execução.

## Observações

- Mudanças visuais podem exigir sair da sessão e entrar novamente.
- Recursos extras, incluindo o Krema e repositórios externos, dependem de disponibilidade e compatibilidade.
- Guarde backups fora do Git antes de experimentar novas alterações.


### Zsh e PATH de desenvolvimento

O Dev Fullstack instala Zsh nativo e configura o bloco de PATH no `~/.zshrc`, preservando configurações existentes com backup, sem trocar o shell de login. Para instalar/configurar isoladamente: `bash install.sh --zsh-only --yes`. Combine com `--ai-only` para disponibilizar OpenClaude, Codex e outras CLIs NVM ao abrir Zsh. Veja [detalhes, caminhos e restauração](instalacao-isolada.md#zsh-e-path-de-desenvolvimento).

### NVM e Node.js

O perfil `dev-fullstack` instala o NVM oficial v0.40.3 e Node.js LTS no usuário, sem sudo. Instalações existentes e aliases padrão válidos são preservados. A opção `--with-node` continua instalando adicionalmente os pacotes da distribuição, mas não é necessária para usar Node.js.

Abra um novo terminal Bash ou Zsh e confira:

```bash
nvm --version
node -v
npm -v
nvm ls
```

No Fish, execute `bash` antes de usar NVM (não há suporte nativo ao Fish). O modo dry-run não baixa nem instala NVM. A verificação do perfil inclui NVM, Node e npm.


## .NET 10 nativo opcional em todos os perfis

Por padrão Dev Fullstack usa o SDK 10 no HOME (ou reutiliza o SDK existente). Dev Fullstack instala SDK 10 nativo, .NET Runtime 10 e ASP.NET Core Runtime 10 apenas com `--with-dotnet`, `--with-native-stack` ou `--with-all-tools`. Ubuntu/Kubuntu 26.04 e Mint 22.3 usam APT nativo; Debian 13 e LMDE 7 adicionam o feed Microsoft Debian 13 somente se necessário e mediante confirmação. LMDE não é homologado separadamente pela Microsoft. CachyOS usa Pacman, com `aspnet-runtime-10.0` como nome equivalente. O instalador não remove versões antigas nem inclui .NET Framework para Windows. Recusar um feed ou não encontrar o pacote deixa .NET incompleto; a instalação continua com o status parcial.

Verifique com `dotnet --list-sdks`, `dotnet --list-runtimes` e `bash install.sh --status`.


## Ferramentas de IA e notas

Com `--with-ai`, o perfil inclui

| Ferramenta | Origem e instalacao | Comando |
| --- | --- | --- |
| Obsidian | Flathub, via Flatpak no escopo existente | `flatpak run md.obsidian.Obsidian` |
| Claude Code | Instalador nativo oficial da Anthropic, no usuario | `claude` |
| Claude Desktop | APT oficial em beta ou pacote comunitario autorizado | `claude-desktop` (ou `claude-desktop-unofficial`) |
| ChatGPT Desktop | Pacote oficial OpenAI para Debian/Ubuntu ou instalador oficial Arch | `chatgpt` |
| Codex CLI | npm `@openai/codex` no Node LTS do NVM | `codex` |
| OpenClaude CLI | npm `@twigpine/openclaude@latest` (Node >=24.22.1, 26 recomendado) | `openclaude` |
| Desktop Commander | npm oficial `@wonderwhy-er/desktop-commander`, Node >=22.12; local e remoto | `~/.local/bin/desktop-commander-local` / `~/.local/bin/desktop-commander-remote` |
| LM Studio | AppImage oficial com SHA-512, no usuario | `~/.local/opt/lm-studio/LM-Studio.AppImage` |

O ChatGPT Desktop para Linux esta em previa. A OpenAI homologa Ubuntu 24.04/26.04, Debian 13, Fedora 43/44 e Arch atualizado. No CachyOS, o instalador oficial Arch e uma tentativa de compatibilidade com a derivada, mediante confirmacao. Ele configura o repositorio assinado OpenAI e executa uma atualizacao completa do Pacman. Em Mint/LMDE, o pacote Debian e uma tentativa sem homologacao oficial, mediante confirmacao e simulacao APT sem remocoes. No backend RPM, o script consulta apenas repositórios configurados; na ausência de pacote, informa a pendência.

O Claude Code usa o instalador nativo oficial. Claude Desktop e distinto de Claude Code. O OpenClaude de terceiros migrou do escopo npm `@gitlawb` para `@twigpine`. O instalador verifica o Node ativo no NVM, migra apenas o pacote global antigo, preserva `~/.openclaude` / `~/.openclaude.json`, sem `--force` e sem trocar a versão padrão do Node automaticamente. Se o Node for incompatível, use `nvm install 26` e `nvm alias default 26` antes de repetir `--with-ai`. Nenhuma chave ou conta e configurada automaticamente. Se necessario, adicione `~/.local/bin` ao PATH e reabra o terminal. O NVM precisa estar ativo para acessar os CLIs npm.

Execute `bash install.sh --profile dev-fullstack --dry-run` para revisar o plano e `bash install.sh --profile dev-fullstack` para instalar. Use `bash install.sh --verify-profile dev-fullstack` para conferir a presenca das ferramentas. O instalador preserva comandos existentes e nao atualiza automaticamente CLIs ja encontrados.

Fontes oficiais e projeto escolhido

- [Obsidian](https://obsidian.md/help/install)
- [Claude Code](https://code.claude.com/docs/en/overview)
- [Claude Desktop oficial](https://support.claude.com/pt/articles/10065433-instalar-claude-desktop)
- [Desktop Commander Remote](https://desktopcommander.app/help/devices/connect-computer)
- [Desktop Commander local](https://desktopcommander.app/help/local-mcp/install-claude-desktop-cowork-claude-code)
- [ChatGPT Linux](https://learn.chatgpt.com/docs/linux/linux-app)
- [Codex CLI](https://github.com/openai/codex)
- [OpenClaude](https://github.com/Gitlawb/openclaude)


### Claude Desktop (beta para Linux)

- Debian 12+ e Ubuntu 22.04+ (amd64/arm64): feed APT estável da Anthropic, somente mediante confirmação. A chave baixada por HTTPS precisa corresponder à fingerprint publicada pela Anthropic; fontes e chaves existentes não são sobrescritas. APT simula a transação e bloqueia remoções. Atualizações chegam pelo APT.
- Mint/LMDE: tentativa por meio do mesmo feed oficial, com aviso de derivada não homologada separadamente. Compatibilidade efetiva depende das dependências da versão instalada.
- Arch/CachyOS: procura pacote nativo já configurado; na ausência, permite AUR comunitário `claude-desktop` mediante confirmação e revisão do PKGBUILD. Não é distribuição oficial da Anthropic para Arch.
- Fedora/openSUSE e demais backends RPM: procura `claude-desktop` ou `claude-desktop-unofficial` nos repositórios já configurados; caso indisponível, avisa e registra o perfil parcial. Não adiciona feeds comunitários automaticamente. A [reempacotagem comunitária](https://github.com/celso-alexandre/claude-desktop) pode ser avaliada separadamente para Fedora.
- Instalações existentes são preservadas. O aplicativo não é aberto, autenticado nem configurado automaticamente. Cowork depende de plano e requisitos de virtualização específicos; o script não altera KVM nem desativa o sandbox.

### Desktop Commander

Com `--with-ai`, Dev Fullstack instala o pacote oficial npm no Node padrão do NVM (>=22.12), preservando uma instalação existente e criando dois launchers no usuário. A inicialização gráfica usa um terminal, mesmo quando o NVM não está carregado no menu. Nenhuma conexão, serviço em segundo plano, autostart, mudança de permissões ou configuração MCP é ativada sem ação do usuário.

**Remote (ChatGPT e Claude web):** abra **Desktop Commander Remote** pelo menu de aplicativos ou execute:

```bash
~/.local/bin/desktop-commander-remote
```

Verifique o código de pareamento no navegador, vincule a conta desejada e mantenha o terminal aberto para o computador permanecer acessível. Se já estiver pareado no mesmo usuário, a configuração anterior é preservada. Não compartilhe códigos ou credenciais.

**MCP local (Claude Desktop, Claude Code e outros clientes):** use o comando absoluto `~/.local/bin/desktop-commander-local` expandido para seu HOME. Para o Claude Code, se desejar conceder acesso ao MCP local:

```bash
claude mcp add --scope user desktop-commander -- "$HOME/.local/bin/desktop-commander-local"
```

Para Claude Desktop, adicione o servidor nas configurações de MCP ou em `~/.config/Claude/claude_desktop_config.json`, preservando os servidores existentes; o comando deve ser o caminho absoluto de `desktop-commander-local`. Reinicie o aplicativo. Limite os diretórios e revise os comandos bloqueados conforme a [orientação de segurança do projeto](https://desktopcommander.app/help/security-privacy/use-safely-limit-access).

`bash install.sh --verify-profile dev-fullstack` verifica presença do Claude Desktop nos desktops reconhecidos, e versão Node/comando/launchers do Desktop Commander. Não confirma login, pareamento, disponibilidade online nem permissões do MCP.

### LM Studio

Com `--with-ai`, Dev Fullstack instala o aplicativo grafico AppImage x64 ou ARM64 no usuario e criam uma entrada no menu. O checksum SHA-512 vem da pagina oficial de downloads e e conferido antes da instalacao. FUSE 2 e instalado pelo gerenciador da distribuicao quando necessario. O instalador preserva uma instalacao existente. Se a pagina ou o checksum mudar durante o download, a etapa falha e pode ser repetida.

O CLI `lms` acompanha o aplicativo e pode ser habilitado nas configuracoes do LM Studio. O script nao baixa modelos, nao inicia servidor e nao altera configuracoes de API. Modelos locais podem consumir bastante RAM e disco. A compatibilidade grafica depende da distribuicao e dos drivers.

Fonte [LM Studio](https://lmstudio.ai/download?os=linux). Consulte `bash install.sh --verify-profile dev-fullstack` para verificar o aplicativo.


## Kit de desenvolvimento e menu de aplicativos

Dev Fullstack inclui GitHub CLI; com `--with-ai` incluem também (`gh`), OpenCode estável (`opencode-ai`), Gemini CLI (`@google/gemini-cli`), Antigravity CLI (`agy`) e SDKs Google em venvs isolados (`google-antigravity`, `google-adk`, `google-genai`). Antigravity IDE 2.10.0 (tarball oficial Google x64/arm64) e Eclipse Java (Flatpak comunitário `org.eclipse.Java`) são instalados quando há desktop e consentimento. VS Code e Docker são módulos independentes opcionais. Não são feitos login, ativação explícita de serviços ou configuração automática de credenciais.

Os aplicativos gráficos devem aparecer no menu; Obsidian recebe uma entrada de Desenvolvimento a partir do próprio atalho Flatpak, preservando overrides existentes. CLIs são executadas no terminal, não são aplicativos gráficos. O Desktop Commander precisa ser instalado globalmente no Node padrão, e não apenas encontrado no cache temporário de npx.

```bash
bash install.sh --verify-profile dev-fullstack
code --version
gh --version
opencode --version
gemini --version
agy --version
flatpak info org.eclipse.Java
```

Fontes: [VS Code](https://code.visualstudio.com/docs/setup/linux), [OpenCode](https://opencode.ai/docs), [Gemini CLI](https://github.com/google-gemini/gemini-cli), [Antigravity](https://antigravity.google/docs/getting-started/), [Eclipse Flatpak](https://flathub.org/apps/org.eclipse.Java). Os SDKs usam `~/.local/opt/configs-linux-google/{adk,antigravity-sdk}`; versões de Python ou pacotes incompatíveis deixam o perfil parcial. Atualizações do tarball Antigravity são manuais.

## Oracle VirtualBox

O VirtualBox e opcional em Dev Fullstack (`--with-virtualbox`) e pode ser instalado separadamente:

```bash
bash install.sh --virtualbox-only --dry-run
bash install.sh --virtualbox-only
```

LMDE 7 usa Debian 13 (trixie), LMDE 6 usa Debian 12 (bookworm); Linux Mint convencional usa o codename Ubuntu. O APT verifica a chave Oracle e a disponibilidade da suite antes de registrar o repositorio; escolhe a serie mais recente com candidato. Arch/CachyOS usam DKMS e headers do kernel ativo. Fedora/openSUSE dependem dos repositorios RPM existentes. O instalador nao remove VMs, nao inicia maquinas, nao desativa KVM/Secure Boot nem instala Extension Pack. Se `vboxdrv` faltar, revise headers e reinicie quando houver atualizacao do kernel; Secure Boot pode exigir assinatura. KVM e VirtualBox podem disputar a virtualizacao de hardware: nao descarregue modulos enquanto Docker Desktop ou outras VMs estiverem em uso.


### Eclipse Theia para Java

Em Dev Fullstack, use `--with-theia` (também incluído nas novas instalações `--with-all-tools` em desktop x86_64). Eclipse clássico não é substituído. O módulo baixa a AppImage estável da Eclipse Foundation, valida SHA-512 pelo manifesto oficial e instala no HOME com atalho de menu e CLI. Não inicia a IDE, não cria serviço, não adiciona Snap e não desativa o sandbox. Se FUSE 2 não estiver disponível, o launcher usa a extração temporária da AppImage, que pode tornar a abertura mais lenta. A verificação inclui Theia, JDK 21 e Maven; se algum pacote estiver indisponível na distro, o perfil fica parcial. Atualizações da AppImage gerenciada são manuais.

```bash
bash install.sh --profile dev-fullstack --with-theia --dry-run
bash install.sh --profile dev-fullstack --with-theia
bash install.sh --verify-profile dev-fullstack
java -version
mvn -version
~/.local/bin/theia
```

Na IDE, abra **View → Extensions** e confirme **Language Support for Java by Red Hat** (`redhat.java`); instale a versão compatível sugerida pelo Open VSX se necessário. Para depuração e Maven/Gradle, procure extensões compatíveis. O JDK 21 é para os projetos; a extensão pode trazer seu próprio runtime ou exigir um JDK mais novo, conforme a versão. Não são instaladas extensões à força nem alteradas configurações pessoais. Em versões restritivas de Ubuntu/Mint, se o Electron reclamar do sandbox, consulte a documentação oficial em vez de usar `--no-sandbox`.

Fontes: [Theia IDE](https://theia-ide.org/), [extensões no Theia](https://theia-ide.org/docs/user_install_vscode_extensions/), [Java no Open VSX](https://open-vsx.org/extension/redhat/java).


### Aplicativos e jogos Windows

Extras para desktops reconhecidos x86_64 (Mint/LMDE, Debian, Ubuntu, Fedora, Arch/CachyOS e openSUSE, conforme disponibilidade local):

- `--with-windows-apps`: Wine e Winetricks dos repositórios nativos configurados, mais [Bottles](https://usebottles.com/) via Flathub. Crie uma garrafa e selecione um executável confiável; escolha runners/dependências dentro do Bottles.
- `--with-windows-games`: [Lutris](https://lutris.net/downloads/) e [Heroic Games Launcher](https://heroicgameslauncher.com/) via Flathub. Cada launcher gerencia seus runners, incluindo variantes Wine/Proton conforme suporte; não instala Steam nem jogos automaticamente.
- Novas instalações `--with-all-tools` incluem o módulo de aplicativos em desktop x86_64; jogos continuam opt-in. Perfis clean, registros antigos e o Wine de `--with-system-tools` permanecem inalterados.

```bash
bash install.sh --profile dev-fullstack --with-windows-apps --dry-run
bash install.sh --profile dev-fullstack --with-windows-apps
# Acrescente --with-windows-games se também quiser os launchers de jogos.
bash install.sh --verify-profile dev-fullstack
```

A instalação reutiliza Flathub no escopo existente, não inicia aplicativos, não cria prefixos, não baixa DLLs/runners extras, não altera permissões Flatpak e não habilita i386/multilib nem repositórios adicionais. A disponibilidade do Wine/Winetricks e o suporte a programas 32-bit variam; se um pacote ou Flatpak não estiver disponível, o inventário acusa o componente ausente. Para ambientes isolados, o Bottles fornece suas próprias dependências; não é uma garantia de compatibilidade. Somente execute instaladores confiáveis; Wine não é uma máquina virtual nem um isolamento de segurança. Aplicativos dependentes de drivers Windows, .NET Framework, DRM ou anti-cheat podem não funcionar; considere uma VM Windows com licença quando necessário. Fontes: [Winetricks](https://github.com/Winetricks/winetricks), [Bottles no Flathub](https://flathub.org/apps/com.usebottles.bottles), [Heroic Linux Quick Start](https://github.com/Heroic-Games-Launcher/HeroicGamesLauncher/wiki/Linux-Quick-Start-Guide).
