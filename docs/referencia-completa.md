# Referência completa do instalador

Esta página conserva os procedimentos detalhados antes apresentados no README. Para começar, consulte o [README principal](../README.md); para código e testes, veja o [guia de manutenção](manutencao.md).

Scripts para preparar ambientes Linux de desenvolvimento e personalizar KDE Plasma 6 e Cinnamon, com barra de tarefas só com ícones e Magic Lamp opcional para XFCE. O instalador v4 seleciona automaticamente **APT, Pacman, DNF ou Zypper** pela distribuição/família, sem bloquear lançamentos novos por número de versão. Os perfis e os backups existentes são preservados.

| Família | Exemplos | Backend |
| --- | --- | --- |
| APT | Linux Mint (inclusive 27), LMDE, Debian, Ubuntu/Kubuntu e derivadas | APT |
| Pacman | CachyOS, Arch, EndeavourOS, Manjaro e derivadas | Pacman |
| DNF | Fedora e derivadas RHEL | DNF |
| Zypper | openSUSE e derivadas SUSE | Zypper |

**Compatibilidade adaptativa não significa homologação de todos os pacotes em todas as versões.** Os novos backends têm cobertura de testes simulados; valide a instalação real em VM. O instalador consulta os repositórios já configurados, escolhe nomes equivalentes e informa recursos indisponíveis no log e no status. Feeds externos específicos (.NET/Krema) continuam limitados a releases compatíveis; não são adicionados feeds de outra versão.

- KDE Plasma 6 + Wayland: perfis KDE; dock Krema somente quando disponível.
- Cinnamon + X11: perfis Cinnamon/Plank, independentemente da distro.
- GNOME, XFCE, MATE, demais desktops e terminais sem sessão gráfica: ferramentas compatíveis e recursos comuns; a parte visual exclusiva fica parcial, sem aplicar configurações de outro desktop. No XFCE, todos os perfis ocultam os rótulos dos botões de janelas na barra nativa; no Mint XFCE X11, o Magic Lamp é um extra isolado e opcional.

## Navegadores opcionais

Instale somente Chrome e Edge, sem repetir todo o perfil de desenvolvimento:

```bash
bash install.sh --browsers-only --with-chrome --with-edge --dry-run
bash install.sh --browsers-only --with-chrome --with-edge
```

Ou inclua as opções no perfil `dev-fullstack` ou `full`. O APT tenta primeiro os repositórios configurados; no amd64 pode obter o DEB oficial por índice APT assinado com chave de fingerprint fixado. Pacman usa o pacote disponível ou AUR mediante confirmação; DNF/Zypper usam somente repositórios já configurados. Não altera o navegador padrão, o Firefox ou perfis de navegação. `--browsers-only` não registra um perfil Dev/Full como concluído.

## Linux Mint / LMDE (Cinnamon)

Os três perfis de instalação são selecionáveis: `dev-fullstack`, `premium` e `full`. Premium/Full usam Plank animado e Magic Lamp via Cinnamon Spices em Cinnamon X11, não Krema. Dev preserva o layout e aplica o modo escuro por padrao. A loja é mintinstall.

```bash
sudo apt update && sudo apt install -y git
git clone https://github.com/victoralecrim11/configs-linux.git
cd configs-linux
bash install.sh --detect
bash install.sh --profile premium --dry-run
bash install.sh --profile premium
bash scripts/perfis-cinnamon.sh listar
```

Para reparar os efeitos e a dock no Cinnamon X11 sem reinstalar ferramentas:

```bash
CINNAMON_PLANK_HIDE_MODE=none bash scripts/perfis-cinnamon.sh dock on
bash scripts/perfis-cinnamon.sh status
```

Veja [guia LMDE na VM](lmde7.md) e [perfis Cinnamon, dock, extensões e restauração](perfis-cinnamon.md). Os comandos KDE abaixo são exclusivos do Plasma.

## Restaurar as configurações visuais

No terminal da sessão gráfica, sem sudo:

```bash
bash install.sh --restore-desktop --dry-run
bash install.sh --restore-desktop
```

O modo identifica o desktop ativo. Cinnamon: restaura o primeiro snapshot visual existente (dconf Cinnamon/Plank e autostart gerenciado), sem reaplicar tema ou atalhos; guarda o estado atual para desfazer. XFCE: restaura os valores originais registrados da barra de tarefas (incluindo propriedades que não existiam) e, se houver backup, a seleção de gerenciador de janelas e animação do Magic Lamp. Se uma etapa não tiver backup, o comando informa que a restauração não foi completa. Saia e entre na sessão depois de salvar seu trabalho.

**Limitação:** não é um rollback integral de pacotes, serviços, arquivos pessoais, repositórios ou outras alterações do instalador. Backups de versões anteriores não contêm dados que nunca foram registrados. Para uma instalação antiga do XFCE sem backup da barra, `bash install.sh --xfce-taskbar labels` volta a mostrar os rótulos, mas não reconstrói a configuração histórica. Não use `dconf reset` global ou remova indiscriminadamente pacotes. Para KDE, use `bash scripts/perfis-kde.sh restaurar-ultimo` para o último snapshot visual; para reverter todo o sistema, use um snapshot anterior do sistema/VM, se existir.

## XFCE — barra de tarefas só com ícones

Premium, Dev Fullstack e Full ocultam os nomes das janelas abertas no painel nativo XFCE, preservando os ícones, agrupamento configurado, atalhos fixados e posição do painel. A mudança não depende de Compiz e não instala outra dock. Para aplicar sem reinstalar o perfil, abra um terminal na sessão gráfica XFCE:

```bash
bash install.sh --xfce-taskbar icons --dry-run
bash install.sh --xfce-taskbar icons
bash install.sh --xfce-taskbar status
bash install.sh --xfce-taskbar restore
```

O modo `icons` guarda os valores originais em `~/.local/state/linux-hybrid-v2/xfce-taskbar/original.tsv` (ou XDG_STATE_HOME), preservando-os nas próximas execuções. Use `restore` para recuperar os valores registrados. Para voltar a mostrar os textos: `bash install.sh --xfce-taskbar labels`. O modo identifica todos os plugins nativos `tasklist` pelo ID real, não altera outros plugins nem reinicia a sessão. Se o painel usar uma extensão de terceiros em vez de *Botões de janelas*, nenhuma alteração será feita. Aplique novamente depois de restaurar ou recriar o painel, se necessário.

## Linux Mint XFCE — Magic Lamp (opcional)

O XFCE usa Xfwm4 por padrão; o efeito de lâmpada mágica é oferecido pelo Compiz. O instalador não troca o gerenciador de janelas automaticamente em Premium, Dev ou Full. Para habilitar explicitamente em uma sessão Mint XFCE **X11**, sem reinstalar ferramentas:

```bash
bash install.sh --xfce-magic-lamp on --dry-run
bash install.sh --xfce-magic-lamp on
bash install.sh --xfce-magic-lamp status
```

O modo instala os pacotes disponíveis nos repositórios configurados, preserva os ajustes anteriores e seleciona Compiz para o próximo login. Faça logout/login depois de salvar seus arquivos. A animação de minimizar/restaurar usa 350 ms. Para desfazer, execute `bash install.sh --xfce-magic-lamp off` e faça logout/login. Pacotes continuam instalados. Consulte [compatibilidade, recuperação e testes](xfce-magic-lamp.md).

## Instalação rápida

O projeto **não é instalado pela loja de aplicativos**: você clona o repositório com Git e executa `install.sh` no terminal **como usuário normal**. Use o procedimento da sua distribuição, sempre após concluir a instalação do Linux. Para perfis visuais, entre no desktop compatível.

### Debian / Ubuntu / Kubuntu / Mint (APT)

```bash
sudo apt update
sudo apt install -y git

cd "$HOME"
git clone https://github.com/victoralecrim11/configs-linux.git
cd configs-linux
```

### CachyOS / Arch e derivadas (Pacman)

```bash
# Atualiza o sistema e instala o Git
sudo pacman -Syu --needed git

# Baixa o instalador da branch principal
cd "$HOME"
git clone https://github.com/victoralecrim11/configs-linux.git
cd configs-linux
```

### Fedora (DNF) ou openSUSE (Zypper)

```bash
# Fedora:
sudo dnf install git
# openSUSE (use somente o comando da sua distro):
# sudo zypper install git
cd "$HOME"
git clone https://github.com/victoralecrim11/configs-linux.git
cd configs-linux
```

**Já clonou o projeto?** Não faça outro clone. Atualize os arquivos no diretório existente:

```bash
cd "$HOME/configs-linux"
git pull --ff-only
```

Em qualquer uma das distribuições suportadas, confira a detecção e faça uma simulação **sem instalar nada**:

```bash
bash install.sh --detect
bash install.sh --check-session
bash install.sh --profile full --dry-run
```

Escolha **apenas o perfil que deseja instalar**:

| Perfil | O que instala | Comando |
| --- | --- | --- |
| **Premium** | Visual KDE, Papirus, Breeze Dark e dock Krema | `bash install.sh --profile premium` |
| **Dev Fullstack** | Git, NVM/Node LTS, Mise, SDK .NET 10 no HOME, Python 3, Distrobox e Podman; demais módulos opcionais | `bash install.sh --profile dev-fullstack` |
| **Full** | Premium + Dev Fullstack | `bash install.sh --profile full` |

**Instalação automática por perfil (padrão):** ao selecionar Premium, Dev Fullstack ou Full (por comando ou menu), o instalador confirma as etapas do perfil e os extras solicitados automaticamente, inclusive os repositórios de terceiros documentados. Não é necessário repetir S/N nem acrescentar `--yes`. Para revisar cada etapa, use `bash install.sh --profile full --interactive`; para visualizar o plano sem alterar nada, use `--dry-run`. No APT, diálogos debconf/dpkg usam padrões e preservam arquivos de configuração locais; o needrestart apenas lista serviços que precisam ser reiniciados. A senha do sudo, a revisão de transações Pacman/PKGBUILD no AUR, conflitos e diálogos de segurança de instaladores externos continuam independentes. Modos isolados não mudam (inclusive otimização de RAM).

O instalador solicita `sudo` quando necessário. **Nunca execute `sudo bash install.sh`**. Premium/Full exigem KDE Plasma 6/Wayland ou Cinnamon/X11 para aplicar a parte visual; outras sessões mantêm os recursos comuns e registram o visual como parcial.

**Política clean (padrão):** o perfil visual não instala linguagens, SDKs nem utilitários pesados. Dev/Full instalam Git, GitHub CLI, Python 3, NVM/Node LTS, Mise e SDK .NET 10 no HOME e Distrobox/Podman. Nix é opt-in por criar /nix, usuários de build e daemon. Não instalamos automaticamente runtimes de projeto via Mise ou pacotes Nix. As ferramentas anteriores continuam disponíveis por módulos. Nada já instalado é removido; o início manual de opcionais é mantido (dock gerenciada do Cinnamon, CopyQ, Touchégg e serviços essenciais preservados).

```bash
# Base clean + Nix + VS Code, exemplo recomendado
bash install.sh --profile full --with-nix --with-vscode --dry-run
bash install.sh --profile full --with-nix --with-vscode
# Conjunto amplo anterior (todos os módulos legados, Nix explicitamente)
bash install.sh --profile full --with-all-tools --with-nix --dry-run
```

| Opção | Módulo |
| --- | --- |
| `--with-nix` | Nix oficial multiusuário, flakes e daemon em início manual após reboot |
| `--with-native-stack` | PHP/Composer + .NET; Dev/Full também Java/Maven e compiladores/pip |
| `--with-dotnet11` | SDK .NET 11 STS e runtimes no HOME, adicional ao 10 LTS |
| `--with-dotnet` | Alternativa nativa ao SDK no HOME, inclusive Premium |
| `--with-docker` / `--with-docker-desktop` | Docker Engine/Compose/Buildx e, na segunda opção, Desktop |
| `--with-virtualbox` | VirtualBox e drivers |
| `--with-ai` | CLIs IA, SDKs Google, Desktop Commander e apps Dev/IA |
| `--with-vscode` | VS Code |
| `--with-system-tools` | Hardware, busca, RAM, Wine e diagnóstico |
| `--with-whatsie` | Whatsie |
| `--with-all-tools` | Conjunto amplo anterior; Nix, Docker Desktop, Node da distro e navegadores continuam opt-in |
| `--with-node`, `--with-chrome`, `--with-edge` | Node/npm nativos ou navegadores opcionais |

Consulte [o guia clean e ambientes isolados](clean-dev.md) e [o guia de instalação](instalacao.md).

### Instalação passo a passo no CachyOS

Se você acabou de instalar o CachyOS (inclusive numa VM), conclua primeiro o instalador gráfico, reinicie, remova a ISO virtual se necessário e **entre na sua conta do sistema instalado**, não em `liveuser`. Abra o **Konsole**.

**1. Instale o Git e clone o projeto.** Execute o bloco `CachyOS KDE (Pacman)` acima. Como o suporte já está na `main`, não é necessário selecionar uma branch de desenvolvimento.

**2. Confirme a detecção.**

```bash
cd "$HOME/configs-linux"
bash install.sh --detect
```

A saída deve mostrar `Familia: pacman` e `Backend: cachyos`. Se aparecer `indisponivel`, o gerenciador não foi reconhecido; **não prossiga**.

**3. Confira a sessão KDE e simule o perfil desejado.**

```bash
bash install.sh --check-session
bash install.sh --profile dev-fullstack --dry-run
# Para conferir os dois perfis juntos:
bash install.sh --profile full --dry-run
```

O `--dry-run` apenas exibe o plano: não instala pacotes e não modifica o KDE. Os perfis Premium/Full requerem **Wayland**; o Dev Fullstack pode ser instalado sem esses ajustes visuais.

**4. Instale um perfil (escolha uma opção).**

```bash
# Somente ferramentas de desenvolvimento (recomendado como primeiro teste na VM)
bash install.sh --profile dev-fullstack

# OU somente personalização KDE + Krema
# bash install.sh --profile premium

# OU os dois conjuntos de recursos
# bash install.sh --profile full
```

As duas alternativas comentadas são comandos opcionais: **remova o `#` apenas da opção escolhida**. O backend usa Pacman, com atualização completa na primeira transação necessária. Leia e confirme as operações do gerenciador de pacotes.

**Oracle VirtualBox.**

Opcional em Dev Fullstack e Full via `--with-virtualbox` ou `--with-all-tools`. No LMDE 7 usa o repositorio Oracle assinado para Debian 13 (`trixie`, amd64); Mint convencional usa a base Ubuntu, e Arch/CachyOS usam VirtualBox com DKMS e headers do kernel. Fedora/openSUSE usam os pacotes RPM dos repositorios ja configurados, quando disponiveis.

```bash
bash install.sh --virtualbox-only --dry-run
bash install.sh --virtualbox-only
```

O instalador preserva instalacoes existentes e VMs, verifica o modulo `vboxdrv` do kernel ativo e nao instala Extension Pack nem desativa Secure Boot/KVM. Se houver conflito com Docker Desktop/KVM ou assinatura do modulo, verifique antes de alterar o boot. Consulte `--verify-profile dev-fullstack`.

**Docker Engine e Docker Desktop.**

Docker Engine, CLI, Compose e Buildx são módulos opcionais de Dev Fullstack e Full (`--with-docker` ou `--with-all-tools`). Para instalar também o aplicativo gráfico, use `--with-docker-desktop`; para instalar apenas Docker sem reaplicar o perfil:

```bash
bash install.sh --docker-only --with-docker-desktop --dry-run
bash install.sh --docker-only --with-docker-desktop
```

Docker Desktop exige x86_64, systemd, KVM e pelo menos 4 GB de RAM; Mint/LMDE e Arch/CachyOS não têm homologação independente. O Desktop não é iniciado pelo instalador. Consulte [compatibilidade e uso](instalacao.md#docker-engine-e-docker-desktop).

**5. Extras opcionais (somente Dev Fullstack/Full).**

```bash
# Simulação com Node da distro e Docker Desktop
bash install.sh --profile dev-fullstack --with-node --with-docker-desktop --dry-run

# Instalação real, se você quiser os três extras
bash install.sh --profile dev-fullstack --with-node --with-docker-desktop
```

O VS Code da Microsoft utiliza `visual-studio-code-bin` no **AUR**. A dock Krema, necessária para Premium/Full, também depende do AUR. Se `paru`/`yay` não estiver disponível, o instalador oferece instalar `paru` pelo repositório configurado; o uso do AUR exige **autorização adicional** e revisão do PKGBUILD. Não aceite instruções ou pacotes de terceiros sem conferir a origem.

**6. Verifique o resultado e explore os perfis visuais.**

```bash
bash install.sh --status
bash install.sh --verify-profile dev-fullstack
bash scripts/perfis-kde.sh listar
bash scripts/catalogo-visual-kde.sh listar
```

Para conferir outro perfil, substitua `dev-fullstack` por `premium` ou `full` em `--verify-profile`. Os sete presets visuais são **opcionais** e não são ativados automaticamente:

```bash
# Somente Premium/Full: simule e registre os presets sem aplicá-los
bash install.sh --profile premium --with-visual-presets --dry-run
bash install.sh --profile premium --with-visual-presets

# Depois, escolha um visual explicitamente
bash scripts/perfis-kde.sh aplicar layan-minimalist-modern --dry-run
bash scripts/perfis-kde.sh aplicar layan-minimalist-modern
```

**Dica para VirtualBox:** crie um snapshot da VM antes dos perfis Premium/Full. A instalação real pode alterar painéis, decoração, efeitos e wallpaper. Os testes automatizados não substituem a validação visual na sua versão do Plasma.

### Flatpak, Flathub e loja da distribuição

**Todos os perfis de instalação** tentam instalar Flatpak e a loja compatível com o desktop e a distro, quando disponível. No Debian/Kubuntu, os pacotes são `flatpak`, `plasma-discover`, `plasma-discover-backend-flatpak`, `kde-config-flatpak`; no CachyOS, `flatpak` e `cachyos-packageinstaller`. O Discover existente não é removido. O instalador adiciona **Flathub para o usuário atual**, se ainda não existir como remoto de usuário ou sistema, sem sobrescrever nem duplicar configurações. No CachyOS, use uma versão do Package Installer com suporte Flatpak (2.0 ou posterior) e habilite a opção nas configurações, se necessário. Caso a versão instalada seja antiga, atualize com `sudo pacman -Syu`. Em desktops, os três perfis podem instalar opcionalmente (`--with-whatsie` ou `--with-all-tools`) o [Whatsie](https://flathub.org/apps/com.ktechpit.whatsie), cliente não oficial do WhatsApp Web (`com.ktechpit.whatsie`); Dev/Full podem incluir outros aplicativos do Flathub com `--with-ai`. Whatsie não é iniciado nem configurado para iniciar com o sistema. O vínculo da conta por QR Code é manual. Para instalar apenas o Whatsie em um sistema com Flathub configurado: `flatpak install flathub com.ktechpit.whatsie`.

```bash
# Conferir os pacotes e a fonte Flathub depois de instalar
bash install.sh --verify-profile full
flatpak remotes --show-details
```

Feche e reabra a loja gráfica; faça logout/login (ou reinicie) se os apps Flatpak ainda não aparecerem. A verificação `--verify-profile` confere pacotes, não o remoto Flathub nem a interface gráfica. Consulte [o guia de instalação](instalacao.md).

### Notas sobre pacotes no CachyOS

O backend CachyOS instala pacotes oficiais via **Pacman** e evita o uso isolado de `pacman -Sy` (atualizações parciais). `--yes` não ignora as confirmações do Pacman nem as autorizações exigidas para o AUR. Arch genérico e derivadas usam o mesmo adaptador Pacman, sem instalar automaticamente o helper exclusivo do CachyOS.

No CachyOS, o script mapeia nomes de pacotes APT para equivalentes Pacman, integra Flatpak/Package Installer, utiliza `dotnet-sdk-10.0` para .NET 10 e mantém a revisão do helper AUR com Krema ou VS Code. Os perfis visuais KDE são separados dos perfis de instalação, e os snapshots pessoais permanecem locais.

## Perfis de instalação e status

Perfis de **instalação** e de **aparência** são coisas diferentes.

```bash
# Instalação: lista premium, dev-fullstack e full; mostra registro e pacotes atuais
bash install.sh --status

# Verifica dependências presentes sem instalar
bash install.sh --verify-profile dev-fullstack
bash install.sh --verify-profile full
```

O nome oficial é `dev-fullstack`; `--profile dev` e `--verify-profile dev` continuam aceitos por compatibilidade. O histórico local permanece no arquivo `dev.state`, sem necessidade de migração.

A execução real registra cada etapa como `concluido`, `parcial` ou `falhou`. Caso um pacote seja removido depois, o perfil pode aparecer como `desatualizado`. Instalações feitas antes da implementação aparecem como `sem registro`, mesmo que todos os pacotes estejam presentes — não se inventa histórico de execução.

Os registros são locais e não são enviados ao GitHub: `~/.local/state/linux-hybrid-v2/perfis-instalacao/`. Consulte [como funciona o rastreador](status-instalacao.md).

## Perfis visuais KDE

### Qual perfil visual está ativo agora?

No terminal do Debian/Kubuntu/CachyOS, execute:

```bash
cd ~/configs-linux
bash scripts/perfis-kde.sh atual
```

**`atual`** mostra o último perfil visual ativado e informa se a Krema está ligada ou desligada. Para consultar os perfis disponíveis use `bash scripts/perfis-kde.sh listar`; para trocar use `bash scripts/perfis-kde.sh aplicar NOME`. O comando `atual` não verifica todas as mudanças manuais feitas depois da última ativação.

Os estilos de aparência são snapshots locais, **separados da instalação dos pacotes**.

```bash
# Mostrar o ultimo perfil visual ativado
bash scripts/perfis-kde.sh atual

# Listar estilos visuais salvos
bash scripts/perfis-kde.sh listar

# Salvar aparência atual em um novo perfil
bash scripts/perfis-kde.sh criar meu-estilo --recursos --dock off

# Atualizar um perfil preservando a versão anterior
bash scripts/perfis-kde.sh editar meu-estilo --recursos --dock off

# Pré-visualizar e aplicar um perfil existente
bash scripts/perfis-kde.sh aplicar meu-estilo --dry-run
bash scripts/perfis-kde.sh aplicar meu-estilo

# Dock Krema + painel superior sempre visível ou painel inferior sem dock
bash scripts/perfis-kde.sh dock on
bash scripts/perfis-kde.sh dock off
```

Os snapshots ficam em `~/.local/share/linux-hybrid/profiles/`, sem serem enviados ao repositório. Veja o [guia de perfis KDE](perfis-visuais.md) para duplicar, renomear, excluir, recuperar versões e configurar Sweet, ícones e efeitos.

### Catálogo de perfis visuais

**Listagem automática por padrão:** o comando `bash scripts/perfis-kde.sh listar` mostra os snapshots locais `[SALVO]` e os presets do catálogo ainda não registrados `[DISPONIVEL]`, sem baixar recursos nem alterar a aparência. Para registrar um preset, use `bash scripts/perfis-kde.sh instalar-preset NOME`; para registrar todos, use `bash scripts/perfis-kde.sh instalar-presets`. Ambos aceitam `--dry-run`. Consulte o [guia de perfis visuais](perfis-visuais.md#listagem-automática-dos-perfis-visuais) para a tabela completa e os comandos de aplicação.

O catálogo oferece sete presets: `sweet-kde-videoyt`, `layan-minimalist-modern`, `catppuccin-mocha-videoyt`, `garuda-dr460nized`, `breeze-escuro-dock`, `breeze-classico` e `windows11-modern`. Instalar um preset registra sua configuração sem alterar o visual ativo. Para aplicar, use o gerenciador:

```bash
bash scripts/catalogo-visual-kde.sh listar
bash scripts/catalogo-visual-kde.sh instalar layan-minimalist-modern
bash scripts/catalogo-visual-kde.sh instalar catppuccin-mocha-videoyt
bash scripts/perfis-kde.sh aplicar catppuccin-mocha-videoyt
bash scripts/perfis-kde.sh atual
```

**Os sete presets não são registrados automaticamente por padrão**. Para incluí-los na execução de Premium ou Full, use o opt-in:

```bash
bash install.sh --profile full --with-visual-presets --dry-run
bash install.sh --profile full --with-visual-presets
```

O instalador confirma automaticamente (ou pede confirmação com `--interactive`): registra os sete perfis **sem aplicar nenhum**, preserva perfis existentes e instala recursos dos temas Sweet/Layan a partir de projetos de terceiros (inclusive executando o instalador do Layan como usuário comum). Também é possível registrar os perfis separadamente pelo catálogo. O perfil `dev` não instala presets visuais, mesmo com Flatpak e a loja gráfica disponíveis.

O perfil `catppuccin-mocha-videoyt` segue o vídeo [COMO DEIXAR SEU LINUX LINDO!](https://youtu.be/usXZBNjo8gI): Catppuccin Mocha Mauve, painel KDE superior sempre visível e dock Krema inferior em ocultação automática. O wallpaper japonês do trem e os widgets/calendário do vídeo não são distribuídos pelo preset, pois sua origem e licença ainda não foram confirmadas. O perfil novo é registrado sem aplicar a sessão.\n\nA instalação dos temas de terceiros exige Git e internet; a dock Krema precisa estar instalada separadamente. O catálogo não publica snapshots pessoais e não garante reprodução pixel a pixel. Consulte [perfis KDE](perfis-visuais.md) e [recursos visuais](recursos-visuais.md) para detalhes e limitações.

## Atalhos do Windows no KDE

Os perfis de instalação `premium`, `dev` e `full` aplicam o mapa comum de atalhos **quando executados em sessão KDE**. A troca dos perfis visuais também tenta reaplicá-lo. Faça uma simulação antes:

```bash
bash scripts/atalhos-windows-kde.sh --dry-run
bash scripts/atalhos-windows-kde.sh --apply
```

Atalhos nativos: `Win+D`, `Win+L`, `Win+Tab`, `Win+V`, `Win+setas`, `Alt+Tab` e `Alt+F4`. Lançadores .desktop para `Win+E`, `Win+R`, `Win+I`, `Win+Shift+S`, `Ctrl+Alt+T`, `Ctrl+Shift+Esc` e `Ctrl+Alt+C` são preparados, mas **precisam ser validados em Configurações → Atalhos**, pois o KGlobalAccel do Plasma 6 pode não registrar entradas `.desktop` automaticamente. Veja os detalhes em [recursos visuais](recursos-visuais.md).

## Documentação

| Guia | Assunto |
| --- | --- |
| [Instalação Developer](instalacao.md) | Pacotes de desenvolvimento e opções |
| [Recursos Sweet](recursos-visuais.md) | Origem e limites da instalação automática |
| [Atalhos KDE](recursos-visuais.md#fontes-e-atalhos) | Teclas Windows e notas de compatibilidade |
| [Instalação](instalacao.md) | Perfis, distribuições e opções |
| [LMDE 7 no VirtualBox](lmde7.md) | Tutorial de VM, compatibilidade Cinnamon e perfil Dev Fullstack |
| [Status de instalação](status-instalacao.md) | Registro automático e verificação dos pacotes |
| [Perfis visuais KDE](perfis-visuais.md) | Criar, editar e alternar configurações |
| [Solução de problemas](solucao-de-problemas.md) | Sudo, Wayland, Krema, APT e restauração |
| [Histórico e testes](historico-e-testes.md) | Experimentos com painéis, temas e dock |
| [Scripts legados](legado.md) | Instruções das versões anteriores |

## Testes

```bash
bash tests/smoke.sh
bash tests/perfis-kde-smoke.sh
bash tests/sweet-barra-smoke.sh
```

Esses testes não precisam de `sudo` e não devem modificar o KDE em execução. Uma instalação real pode alterar tema, painel e wallpaper; faça backup e use `--dry-run` primeiro.

**Licenciamento:** consulte as licenças e condições dos programas, temas, ícones e componentes de terceiros instalados.


### Visual do perfil Full (KDE Plasma)

O instalador `bash install.sh --profile full` configura a decoração **Plastik**,
localiza o wallpaper original **Nuvole** pelo metadata.json (inclusive no diretório padrão **/usr/share/wallpapers/Next/**) e ativa a ocultação
automática do painel KDE. Se Nuvole não estiver disponível, preserva o
papel de parede atual e avisa (não substitui por uma imagem diferente).
A Krema e os demais perfis de instalação não são alterados.

Para reaplicar **somente** esses ajustes, sem reinstalar os programas:

```bash
cd ~/configs-linux
bash scripts/aplicar-visual-full.sh
```

O painel aparece ao tocar a borda em que está posicionado. Caso Nuvole não seja encontrado, instale-o pelo gerenciador de papéis de parede do KDE e execute novamente.

### Fontes comuns a todos os perfis

Todos os perfis de instalação instalam **Fira Code**, **JetBrains Mono** e
**Inter** pelo gerenciador da distribuição (APT no Debian/Kubuntu; Pacman no CachyOS). No KDE Plasma, a interface usa Inter e a fonte
monoespaçada padrão usa JetBrains Mono. Fira Code fica instalada para os
editores/IDEs (configurar a preferência de cada editor separadamente).
Os atalhos comuns ficam em `scripts/atalhos-windows-kde.sh`, com backups
em `~/.local/state/linux-hybrid-v2/shortcuts/`. O Plasma 6 Wayland pode
precisar de logout/login para registrar os atalhos dos lançadores.


Para reaplicar as preferências KDE sem reinstalar ferramentas:

```bash
bash scripts/aplicar-comum-kde.sh
```

**Nota:** as fontes Inter e JetBrains Mono podem estar instaladas somente
no diretório do usuário se não houve acesso administrativo; ao executar
qualquer perfil de instalação, o gerenciador da distribuição instala os pacotes de fontes globalmente, conforme sua disponibilidade.
Os atalhos de lançadores no Plasma 6 Wayland exigem confirmação visual
em Configurações do Sistema → Atalhos, possivelmente após novo login.

### Efeito Lâmpada Mágica no Premium / Full

O perfil `premium` (incluído também no `full`) ativa o efeito **Magic Lamp**
nativo do KWin ao minimizar janelas. O instalador grava
`[Plugins] magiclampEnabled=true` em `~/.config/kwinrc`, desativa o efeito
concorrente `squash`, cria backup e solicita carregamento ao KWin sem
reiniciá-lo no Wayland.

Para aplicar **apenas** o efeito, sem reinstalar o perfil:

```bash
cd ~/configs-linux
bash scripts/efeito-lampada-magica.sh --apply
bash scripts/efeito-lampada-magica.sh --status
```

Se o efeito não aparecer, confira **Configurações do Sistema → Efeitos da área
de trabalho → Lâmpada Mágica** e faça logout/login. A disponibilidade do
plugin depende da versão e dos pacotes do KWin; salvar a opção não garante
que o efeito foi carregado na sessão.


### Minimizar/restaurar pela dock Krema (todos os perfis)

Ao clicar com o botão esquerdo no ícone de uma janela **ativa**, a Krema
minimiza essa janela. Ao clicar novamente, ela restaura ou coloca em foco.
Isso também funciona para aplicativos com várias janelas abertas: apenas a
janela ativa do grupo é minimizada.

O instalador aplica a opção em **premium**, **dev** e **full** quando executado
em uma sessão KDE. O gerenciador `scripts/perfis-kde.sh` também reaplica
o comportamento após restaurar qualquer perfil visual, evitando que snapshots
antigos reponham o clique padrão. O script altera somente as chaves
`SingleWindowClickAction=1` e `GroupedWindowClickAction=2` no grupo
`[General]` de `~/.config/kremarc`, com backup da configuração anterior.

Para aplicar imediatamente, **sem reinstalar os programas**:

```bash
cd ~/configs-linux
bash scripts/configurar-clique-krema.sh --apply
bash scripts/configurar-clique-krema.sh --status
```

Se a Krema estiver aberta, ela será reiniciada para adotar os novos
valores; se estiver desligada, permanece desligada. **Não use sudo**.
Para o efeito Lâmpada Mágica, a ativação do plugin KWin é independente
da ação de clique da dock.

### Preset Layan Minimalist Modern

```bash
bash scripts/catalogo-visual-kde.sh instalar layan-minimalist-modern
bash scripts/perfis-kde.sh aplicar layan-minimalist-modern
```

Detalhes em [docs/perfis-visuais.md](perfis-visuais.md).

### Preset Garuda Dr460nized

Ao aplicar o preset, o wallpaper Maldrakor instalado localmente é configurado na área de trabalho (todos os desktops retornados pelo Plasma) e na tela de bloqueio KDE. Para um preset antigo ou com imagem ausente, execute novamente `instalar-preset garuda-dr460nized` e depois `aplicar garuda-dr460nized` usando `scripts/perfis-kde.sh`. A reinstalação preserva o snapshot. Todos os presets do catálogo usam a política centralizada de wallpapers; snapshots pessoais novos incluem `kscreenlockerrc`.

Visual inspirado no Garuda para KDE Plasma 6, sem instalar repositorios ou configuracoes de sistema do Garuda. Usa Sweet, BeautyLine, wallpaper Maldrakor, efeitos KWin e o layout Krema existente. Requer Git, curl, internet e Krema instalada. O menu global e a fidelidade visual dependem do painel existente; nao e uma copia integral do tema oficial.

```bash
bash scripts/catalogo-visual-kde.sh instalar garuda-dr460nized --dry-run
bash scripts/catalogo-visual-kde.sh instalar garuda-dr460nized
bash scripts/perfis-kde.sh aplicar garuda-dr460nized --dry-run
bash scripts/perfis-kde.sh aplicar garuda-dr460nized
```

Recursos obtidos dos projetos upstream Sweet e [BeautyLine](https://gitlab.com/garuda-linux/themes-and-settings/artwork/beautyline), [Garuda Wallpapers](https://gitlab.com/garuda-linux/themes-and-settings/artwork/garuda-wallpapers). A instalacao registra o preset sem ativar a sessao. Valide em uma VM antes do uso definitivo.


### Distrobox e Podman

Os perfis `dev-fullstack` e `full` instalam `distrobox` e `podman` dos repositórios nativos configurados da distribuição (APT, Pacman, DNF ou Zypper). Pacotes indisponíveis são informados no inventário, sem habilitar repositórios extras. Não instala `podman-docker`, não altera Docker existente, não cria containers nem habilita serviços explicitamente.

```bash
bash install.sh --verify-profile dev-fullstack
distrobox --version
podman --version
```

Para usar o Podman explicitamente, execute `DBX_CONTAINER_MANAGER=podman distrobox create --name dev-fedora --image registry.fedoraproject.org/fedora:latest` e depois `DBX_CONTAINER_MANAGER=podman distrobox enter dev-fedora`. A criação baixa uma imagem e acontece somente quando você solicitar. Se o Podman rootless exigir configuração de IDs subordinados, consulte a documentação da sua distro.

### NVM e Node.js

Os perfis `dev-fullstack` e `full` instalam o NVM oficial v0.40.3 e Node.js LTS no usuário, sem sudo. Instalações existentes e aliases padrão válidos são preservados. A opção `--with-node` continua instalando adicionalmente os pacotes da distribuição, mas não é necessária para usar Node.js.

Abra um novo terminal Bash ou Zsh e confira:

```bash
nvm --version
node -v
npm -v
nvm ls
```

No Fish, execute `bash` antes de usar NVM (não há suporte nativo ao Fish). O modo dry-run não baixa nem instala NVM. A verificação do perfil inclui NVM, Node e npm.


### Política compartilhada de wallpapers KDE

O módulo `lib/kde-wallpaper.sh` resolve a imagem ao aplicar cada preset e configura os desktops retornados pelo Plasma e a tela de bloqueio. Garuda usa Maldrakor; Layan usa uma imagem instalada do pacote Layan; Breeze usa Nuvole/Next (variante escura quando disponível); Sweet e Catppuccin usam SVGs originais gerados localmente, não as imagens dos vídeos. Se um recurso obrigatório estiver ausente, o script avisa e não força outra imagem. A política é aplicada a snapshots com metadado `catalog_recipe`, inclusive antigos, sem sobrescrevê-los. Snapshots pessoais sem esse metadado e backups de recuperação mantêm as configurações capturadas; snapshots pessoais antigos sem `kscreenlockerrc` precisam ser atualizados após configurar a tela de bloqueio desejada. A verificação de recursos testa existência e tamanho não zero, não valida a decodificação completa. O dry-run não cria imagens nem altera a sessão.

```bash
bash scripts/perfis-kde.sh aplicar garuda-dr460nized --dry-run
bash scripts/perfis-kde.sh aplicar garuda-dr460nized
bash tests/smoke.sh
```

Os testes usam arquivos temporários e chamadas KDE simuladas; valide desktop, monitores e tela de bloqueio em uma sessão Plasma real.

### Dock automática e atalhos Windows (KDE e Cinnamon)

Perfis com dock animada usam o painel principal superior sempre visível, mantendo a dock animada centralizada embaixo; desligar a dock recupera o painel inferior visível (no KDE, quando há gerenciador de tarefas). Layouts Cinnamon com múltiplos painéis são preservados. Catppuccin no KDE/Cinnamon usa dock compacta e central, com zoom; dimensões são aproximadas e dependem da resolução e dos lançadores. Veja [Cinnamon](perfis-cinnamon.md) para detalhes, limitações e comandos.

```bash
# Execute apenas o comando do ambiente em uso.
bash scripts/atalhos-windows-kde.sh --dry-run
bash scripts/atalhos-windows-kde.sh --apply
bash scripts/atalhos-windows-cinnamon.sh --dry-run
bash scripts/atalhos-windows-cinnamon.sh --apply
bash scripts/atalhos-windows-cinnamon.sh --verify
```

Atalhos são registrados com backup; conflitos pessoais são preservados. No Cinnamon, Win+Shift+S abre o seletor nativo de captura para a área de transferência (o acelerador personalizado usa `S` maiúsculo, necessário no Mint 27), e Ctrl+Shift+Esc abre o gerenciador de tarefas gráfico (GNOME System Monitor por padrão, ou MATE/Xfce já instalado). Todos os perfis de instalação tentam instalar o gerenciador e a ferramenta de backup `dconf` quando necessário; --verify faz uma auditoria sem alterar configurações. Em notebooks, Alt+F4 pode exigir Fn se F4 estiver no modo multimídia. No KDE a ativação dos lançadores pode exigir novo login.

### Histórico da área de transferência (Win+V)

No Cinnamon X11, os três perfis instalam o CopyQ pelo gerenciador de pacotes da distro, se necessário. O atalho `Win+V` abre o menu do histórico (`copyq menu`). O CopyQ inicia automaticamente na sessão Cinnamon e permite selecionar um item copiado anteriormente. O `Ctrl+V` tradicional continua funcionando. No KDE, mantém-se o Klipper nativo; não se força CopyQ em Wayland.

Para aplicar somente os atalhos em um Mint já instalado:

```bash
sudo apt install copyq
bash scripts/atalhos-windows-cinnamon.sh --apply
bash scripts/atalhos-windows-cinnamon.sh --verify
```

A aplicação preserva associações pessoais e arquivos de autostart existentes; se houver conflito de Win+V ou um gerenciador de clipboard concorrente em execução, avisa em vez de substituir. A auditoria valida o autostart, o monitoramento e o atalho sem ler conteúdos copiados. **Privacidade:** o CopyQ mantém histórico local de itens copiados; não copie segredos desnecessários, revise o histórico e desative o monitoramento nas preferências quando desejar.

### Gestos do touchpad (Cinnamon X11)

Nos três perfis de instalação, a etapa comum configura os gestos nativos em sessões Cinnamon X11 com formato de bindings reconhecido. Reutiliza Touchégg e instala `xdotool` pelo gerenciador de pacotes se necessário; não adiciona um segundo cliente de gestos.

| Gesto | Ação |
| --- | --- |
| 3 dedos ← / → | Alternar janelas (seletor nativo quando disponível) |
| 3 dedos ↑ / ↓ | Visão geral das janelas / mostrar a área de trabalho |
| 4 dedos ← / → | Aba anterior / próxima (Ctrl+Shift+Tab / Ctrl+Tab) |
| 4 dedos ↑ | Visão geral das áreas de trabalho |

Os atalhos de abas dependem do aplicativo em foco (por exemplo, navegadores ou editores); não alteram clique, rolagem de dois dedos, pinça ou gestos não listados. O touchpad precisa detectar três/quatro dedos. O instalador não altera gestos no KDE/Wayland ou em versões do Cinnamon com formato não reconhecido; use os recursos nativos do desktop nessas sessões.

```bash
bash scripts/gestos-touchpad-cinnamon.sh --dry-run
# Após instalar touchegg e xdotool e iniciar o serviço touchegg:
bash scripts/gestos-touchpad-cinnamon.sh --apply
bash scripts/gestos-touchpad-cinnamon.sh --verify
```

O script não deve ser executado como root. Ao aplicar, grava somente as chaves listadas e habilita os gestos, com backup e comando de restauração no caminho informado (`bash <caminho-do-backup>/restore.sh`). A opção `--verify` não altera configurações e valida os bindings, não a resposta física do hardware. Ajustes manuais estão em Configurações do Sistema → Gestos.


### Controles de janela

Os perfis visuais Cinnamon e KDE aplicam minimizar, maximizar e fechar à direita, preservando o tema. A restauração de backup mantém a configuração original.


## Visual Windows 11

Cinnamon (LMDE/Mint): `bash scripts/perfis-cinnamon.sh aplicar cinnamon-windows11`.

KDE Plasma: `bash scripts/perfis-kde.sh instalar-preset windows11-modern` e depois `bash scripts/perfis-kde.sh aplicar windows11-modern`.

Tema escuro nativo, barra inferior com menu e tarefas centrais, bandeja à direita e wallpaper azul original. Sem Plank/Krema no preset. Veja os guias [Cinnamon](perfis-cinnamon.md) e [KDE](perfis-visuais.md).


## Ferramentas de IA e notas

Com `--with-ai` ou `--with-all-tools`, os perfis `dev-fullstack` e `full` instalam Obsidian (Flatpak), Claude Code, Claude Desktop (beta), ChatGPT Desktop, Codex CLI, OpenClaude CLI, OpenCode, Gemini CLI, GitHub CLI, VS Code, Antigravity CLI/IDE, SDKs Google, Eclipse Java (Flatpak) e Desktop Commander (MCP local e Remote) e LM Studio, conforme compatibilidade da distribuição. O perfil `premium` permanece visual e nao inclui essas ferramentas. O Desktop Commander Remote precisa de pareamento manual; execute `~/.local/bin/desktop-commander-remote` ou abra o atalho no menu. Consulte [instalacao](instalacao.md#ferramentas-de-ia-e-notas) para fontes, compatibilidade e verificacao.


## Desenvolvimento PHP (módulo opcional em todos os perfis)

Com `--with-native-stack` ou `--with-all-tools`, PHP CLI e Composer usam a versão empacotada pela distribuição, sem PPA adicional. Inclui extensões para Laravel, APIs, MySQL/MariaDB, PostgreSQL, SQLite, GD, Intl, BCMath, XML, Mbstring, cURL e ZIP. No CachyOS, as extensões ausentes podem ser habilitadas em `/etc/php/conf.d/90-configs-linux-dev.ini`, mediante confirmação e sem sobrescrever php.ini ou arquivo existente. O catálogo Fedora alimenta o backend DNF; o openSUSE possui catálogo próprio de PHP. A disponibilidade das extensões é conferida no inventário.

```bash
php -v
php -m
composer --version
composer create-project laravel/laravel meu-projeto
cd meu-projeto
php artisan serve
```

Não instala servidores de banco, Apache ou Nginx, nem inicia serviços. Use bancos existentes ou containers. `--status` e `--verify-profile` verificam pacotes e extensões PHP ausentes. A versão de PHP depende da distro; confira os requisitos do projeto com `composer check-platform-reqs`.

## Busca, hardware e memória (LMDE 7 e demais distros)

Os três perfis incluem ferramentas nativas de busca e diagnóstico, usando os
repositórios já configurados. Em desktop, também incluem Wine e utilitários gráficos.
O instalador informa os pacotes indisponíveis no backend e a verificação do perfil
os identifica como ausentes. Não habilita AUR, multilib ou i386 automaticamente.

| Ferramenta | Uso |
|---|---|
| plocate (`locate`) | Busca rápida por nomes de arquivos; o índice é atualizado periodicamente pelo pacote. |
| ripgrep (`rg`) | Busca de texto em projetos, respeitando .gitignore. |
| Wine | Executar aplicações Windows compatíveis; em Debian/LMDE, aplicativos 32-bit podem exigir Wine com WoW64 ou arquitetura i386, conforme a versão. |
| CPU-X, inxi, lshw | CPU, RAM, placa-mãe, GPU e inventário de hardware. |
| GSmartControl, smartmontools, nvme-cli | Saúde SMART de SSDs/HDDs e NVMe (alternativas ao CrystalDiskInfo). |
| Discos GNOME, fio | Informações e benchmarks de discos sob demanda; não execute testes de escrita em discos com dados. |
| lm-sensors, PowerTOP | Temperatura e consumo energético (sem aplicar ajustes de energia automaticamente). |
| htop, btop, smem | Processos, RAM e PSS (memória proporcional ao compartilhamento). |

Para acrescentar apenas essas ferramentas, sem reinstalar o ambiente de desenvolvimento
ou modificar o visual:

```bash
bash install.sh --tools-only --dry-run
bash install.sh --tools-only
```

Alguns pacotes, como smartmontools e plocate, podem habilitar seus próprios serviços
de monitoramento/timers conforme a distribuição. Nenhum monitor adicional é iniciado
pelo script; não execute `fio`, SMART de escrita, Wine ou PowerTOP autotune automaticamente.

### Investigar RAM utilizada após o login

Abra o terminal na sessão Cinnamon ou KDE, após reiniciar, espere alguns minutos e
não abra aplicativos pesados antes de medir:

```bash
bash install.sh --diagnose-ram | tee ~/diagnostico-ram-antes.txt
```

O relatório é somente leitura, sem sudo, e contém MemAvailable, cache, swap,
processos RSS/PSS (PSS limitado aos processos acessíveis), consumo por cgroup,
serviços systemd de sistema e usuário, timers, arquivos XDG de autostart e tempo
do boot. Tempo de boot não mede RAM; RSS pode contabilizar memória compartilhada
várias vezes. O autostart é inventário, não prova de execução. Não há valor universal
de RAM ociosa para Cinnamon: versão, drivers, aplicativos e serviços alteram o resultado.

O modo de otimização é separado da instalação e exige **escolha consciente**:

```bash
bash install.sh --optimize-ram --dry-run
bash install.sh --optimize-ram
```

Revise o consumo e selecione apenas um grupo cuja função você realmente não usa:
`docker` (Engine e socket; containerd é preservado), `impressao` (CUPS e ativadores),
`descoberta` (Avahi/mDNS) ou `bluetooth`. O script mostra o impacto, pede que
digite DESATIVAR e salva as unidades originalmente habilitadas. Desabilita apenas
a inicialização persistente, **sem parar unidades em uso**, sem mascarar/uninstall
e sem desabilitar serviços essenciais. Dependências/DBus podem reativar unidades.
Não desabilite Bluetooth se usar periféricos, nem Docker se containers precisarem
iniciar automaticamente. Docker Desktop e outros aplicativos de login são apenas
diagnosticados; não são encerrados.

Após reiniciar nas mesmas condições, compare `bash install.sh --diagnose-ram`
com o arquivo anterior. Para retornar ao estado de boot anterior, utilize o caminho
de backup informado na tela (em `~/.local/state/linux-hybrid-v2/ram/`):

```bash
bash scripts/diagnostico-ram.sh restaurar CAMINHO_DO_BACKUP
```

O rollback reabilita as unidades previamente habilitadas, sem iniciá-las na hora.
Não existe limpeza forçada de cache, desativação de swap, atualizações, rede,
segurança, áudio, gestos, sessão gráfica ou serviços essenciais.


### Inicialização enxuta (manual por padrão)

Premium, Dev Fullstack e Full mantêm os aplicativos instalados, mas configuram os
opcionais conhecidos para início manual após a instalação. CopyQ (Win+V), Touchégg,
desktop, serviços de rede, segurança, atualizações, hardware e timers são preservados.
A dock gerenciada Plank é uma exceção: em perfis Cinnamon com dock, inicia automaticamente a cada login X11.
Não restaura a sessão inteira e não abre aplicativos pesados. Se a entrada foi desativada por uma versão anterior, execute `bash scripts/perfis-cinnamon.sh dock repair` no terminal da sessão Cinnamon (sem reinstalar). `dock off` continua removendo a entrada gerenciada.

Para aplicar a política numa instalação existente sem reinstalar pacotes:

```bash
cd ~/configs-linux
bash install.sh --lean-startup --dry-run
bash install.sh --lean-startup
```

O modo real pede confirmação e cria um backup de autostarts XDG e unidades habilitadas.
Não termina processos, não remove aplicativos e não mascara unidades systemd.
A lista é deliberadamente fechada: Docker Engine/socket, containerd, Nix daemon/socket, Docker Desktop
(user service), Ollama, LM Studio (user service), autostart de VMs VirtualBox e entradas
XDG reconhecidas de Plank não gerenciado, IDEs, navegadores, aplicativos IA/chat e Desktop Commander.
Entradas desconhecidas, sessões restauradas pelo desktop, preferências internas dos
aplicativos e unidades ativadas por dependências podem exigir revisão manual.
Containers/VMs que dependem do boot automático não iniciarão necessariamente sozinhos.
CUPS, Bluetooth, Avahi e suporte a periféricos não são desativados por padrão;
use a revisão explícita de grupos em `--optimize-ram` quando não precisar deles.

Iniciar quando necessário:

```bash
sudo systemctl start docker
plank
# ou, para restaurar apenas a inicialização da dock já configurada:
bash scripts/perfis-cinnamon.sh dock repair
# para aplicar o estilo/overlay e ligar a dock nesta sessão:
bash scripts/perfis-cinnamon.sh dock on
```

Reverter (substitua pelo caminho exato informado pelo script):

```bash
python3 scripts/lean-startup.py restore CAMINHO_DO_BACKUP/backup.json
```

O backup é criado em `~/.local/state/linux-hybrid-v2/startup/` (ou XDG_STATE_HOME).
Reinicie depois de salvar seu trabalho e compare `--diagnose-ram` antes/depois sem
abrir apps pesados. Não existe garantia de atingir 700 MB em qualquer máquina.



### Botões de janela e tema escuro por padrão

Nos desktops suportados (Cinnamon X11 e KDE Plasma 6), Premium, Dev Fullstack,
Full e a ativação normal dos presets visuais adotam cores escuras. No Cinnamon,
mantemos Sweet/Mocha ou uma variante escura instalada (Mint-Y-Dark, preservando a
cor de destaque quando possível) e sincronizamos a preferência de cor com GTK e
o portal XApp/GNOME quando as chaves existem. No KDE, um esquema escuro instalado
é preservado; esquemas claros migram para Breeze Dark, inclusive o preset clássico.
Restaurar um backup continua sendo restauração exata, não nova aplicação de perfil.
Aplicativos que impõem tema próprio podem precisar de ajuste interno.

Para corrigir uma instalação Cinnamon já existente, sem reinstalar:

```bash
cd ~/configs-linux
git pull --ff-only origin main
bash install.sh --fix-window-buttons --dry-run
bash install.sh --fix-window-buttons
bash scripts/botoes-cinnamon.sh --verify
```

A correção alinha minimizar/maximizar/fechar à direita no Cinnamon e GTK,
remove apenas o override conflitante de `Gtk/DecorationLayout` do XSettings e
ajusta chaves GTK existentes sem apagar outras preferências. No LMDE 7, inclui
uma regra CSS de contraste restrita ao botão fechar GTK4/libadwaita. Não altera
a CSS de temas do sistema, nem inicia processos em segundo plano. Arquivos
simbolicamente ligados são preservados e sinalizados. Feche e reabra o Monitor
do Sistema para testar; configurações corretas não comprovam a renderização real.
Os backups ficam em `~/.local/state/linux-hybrid-v2/window-buttons/`.
Para desfazer a correção (use o caminho exibido):

```bash
bash scripts/botoes-cinnamon.sh --restore CAMINHO_DO_BACKUP/backup.json
```
