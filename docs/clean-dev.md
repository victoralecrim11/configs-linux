# Linux clean: desenvolvimento isolado por projeto

A partir desta revisão, **Premium** é visual; **Dev Fullstack** instala Git/gh, Python 3, curl, ferramentas básicas, NVM/Node LTS, Mise, SDK .NET 10 no HOME, Distrobox no HOME (sem Podman; Docker opcional); **Full** combina os dois. Fontes, integração Flatpak, atalhos/gestos e a dock visual escolhida continuam. A dock gerenciada Cinnamon inicia no login X11; outros opcionais continuam manuais. Os SDKs e apps pesados saem da base. NVM continua para os projetos e CLIs que dependem dele; não instalamos mais uma versão nativa de Node sem solicitação. Runtimes Mise são instalados apenas quando você os pede.

## Instalação

```bash
bash install.sh --profile full --with-nix --with-vscode --dry-run
bash install.sh --profile full --with-nix --with-vscode
bash install.sh --verify-profile full
```

`--with-native-stack` instala PHP/Composer e .NET nativos; em Dev/Full também compiladores, Java 21, Maven e ferramentas Python. `--with-dotnet` seleciona o SDK/runtime .NET nativo (em vez de instalar uma cópia no HOME). `--with-ai` inclui as CLIs, apps de IA/notas, SDKs Google em venvs e IDEs Antigravity/Eclipse. `--with-docker`, `--with-virtualbox`, `--with-system-tools`, `--with-whatsie` e `--with-vscode` são independentes. `--with-rider` instala JetBrains Rider nativo no HOME, sem Toolbox, daemon ou autostart; `--with-theia` instala Eclipse Theia IDE via AppImage oficial x86_64 e acrescenta JDK 21/Maven, sem ativar toda a stack nativa; consulte [uso e extensões Java](instalacao.md#eclipse-theia-para-java). `--with-windows-apps` instala Wine, Winetricks e Bottles em desktop x86_64; `--with-windows-games` adiciona Lutris e Heroic separadamente. [Detalhes](instalacao.md#aplicativos-e-jogos-windows). `--with-all-tools` inclui Rider, Theia e o módulo de aplicativos Windows em desktop conforme arquitetura e recupera o conjunto amplo anterior (sem jogos, Nix, Node da distro, navegadores ou Docker Desktop não solicitados). `--with-warp` instala a VPN Cloudflare WARP apenas quando solicitado; `--warp-only` instala somente o cliente. Não integra `--with-all-tools` nem registra/conecta automaticamente. Todos os demais comandos isolados continuam disponíveis.

## Mise (sem daemon nem sudo)

Instalador oficial via HTTPS, no HOME, preservando cópias existentes. Não ativa hooks globais nem modifica Bash/Zsh/Fish para evitar conflito com NVM. Use o executável já disponível ou `~/.local/bin/mise` se não estiver no PATH.

```bash
mise exec python@3.12 -- python --version
mise exec java@21 -- java -version
# Dentro de um projeto Node, escolha Mise OU NVM para o runtime:
mise exec node@22 -- node --version
```

Para projetos reproduzíveis, grave versões no `mise.toml` do projeto e revise/trust apenas configurações conhecidas. Não instale as mesmas versões em NVM e Mise sem necessidade. Ativação automática é uma escolha pessoal; veja [documentação oficial](https://mise.jdx.dev/shell-setup.html).

## SDK .NET 10 (C# / ASP.NET, sem repositório adicional)

Dev/Full reutilizam SDK 10 funcional com os runtimes .NET/ASP.NET Core se já existir. Caso contrário, baixam o SDK LTS oficial para `~/.dotnet` sem sudo; o SDK inclui os dois runtimes. Não instalamos SDKs sem suporte ou versões duplicadas por padrão. Com `--with-dotnet11`, também instalamos o SDK .NET 11 STS e seus runtimes lado a lado no HOME; 10 LTS continua a base. .NET 8 e 9 estão fora do suporte oficial desde novembro de 2026. O instalador não sobrescreve links do usuário; se preciso, adicione o diretório apenas à sessão:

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
- No Distrobox, instale dependências dentro do container quando necessário; ele integra o HOME e não é uma fronteira de segurança para código não confiável.

Sem promessa de consumo de RAM fixo: hardware, sessão, drivers, cache e apps influenciam o resultado.
