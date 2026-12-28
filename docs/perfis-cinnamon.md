# Perfis visuais Cinnamon — LMDE 7 e Mint 22.3

Suporte experimental a Cinnamon **X11** (Plank não funciona no Wayland). KDE continua usando seus próprios scripts. Faça snapshot da VM.

## Instalação

```bash
bash install.sh --detect
bash install.sh --check-session
bash install.sh --profile premium --dry-run
bash install.sh --profile premium
# Alternativa: desenvolvimento + visual
bash install.sh --profile full --dry-run
bash install.sh --profile full
```

Premium instala Plank (ou Plank Reloaded dos repositórios já configurados), Papirus, dconf-cli, curl, certificados, fontes e Flatpak com mintinstall. Aplica cinnamon-macos: dock inferior centralizada, 48 px, zoom 150%, ocultação inteligente, efeitos Cinnamon e painel único movido para a borda superior, sempre visível. Layouts complexos são preservados. Full acrescenta Dev Fullstack. Dev preserva o layout e ativa o tema escuro. Todos os presets ativam a preferência escura. Mint 22.3 usa Ubuntu 24.04; não recebe feed Debian. Extras dependem da disponibilidade APT.

## Gerenciamento

Copie **uma linha completa por vez** em um terminal vazio. Nao repita `bash scripts/perfis-cinnamon.sh aplicar` antes de colar o comando. O gerenciador reconhece a duplicacao exata por copiar/colar, informa o aviso e valida o perfil; outros argumentos indevidos mostram a sintaxe correta. Use `bash scripts/perfis-cinnamon.sh --help` para consultar os nomes. Para atualizar um clone na main: `git pull --ff-only`.

Se Plank estiver ausente, instale `premium` antes dos perfis com dock. Sweet e Catppuccin são baixados automaticamente se estiverem ausentes, sem sudo. O script não aplica silenciosamente um tema diferente. `cinnamon-classic` salva o visual atual se ainda nao houver backup.

```bash
bash scripts/perfis-cinnamon.sh listar
bash scripts/perfis-cinnamon.sh atual
bash scripts/perfis-cinnamon.sh aplicar cinnamon-macos --dry-run
bash scripts/perfis-cinnamon.sh aplicar cinnamon-macos
bash scripts/perfis-cinnamon.sh dock off
bash scripts/perfis-cinnamon.sh dock on
bash scripts/perfis-cinnamon.sh restaurar
bash scripts/perfis-cinnamon.sh restaurar-original
```

| Perfil | Comportamento |
|---|---|
| cinnamon-macos | Plank animado e painel superior sempre visível |
| cinnamon-sweet | Mesmo layout, tema Cinnamon/GTK Sweet instalado automaticamente |
| cinnamon-catppuccin | Mocha Mauve, dock central compacta translúcida, painel superior de 28 px sempre visível, relógio central quando existente e wallpaper urbano inspirado na referência |
| cinnamon-minimalist | Desliga Plank e efeitos Cinnamon |
| cinnamon-windows11 | Mint-Y-Dark-Blue, barra inferior 48 px, menu e tarefas centralizados, bandeja à direita e wallpaper azul; Plank desligado |
| cinnamon-classic | Restaura primeiro snapshot do usuário, não redefine configurações de fábrica |

### Instalação automática de Sweet e Catppuccin

```bash
bash scripts/perfis-cinnamon.sh aplicar cinnamon-sweet --dry-run
bash scripts/perfis-cinnamon.sh aplicar cinnamon-sweet
bash scripts/perfis-cinnamon.sh aplicar cinnamon-catppuccin
```

O Sweet vem de [EliverLara/Sweet](https://github.com/EliverLara/Sweet/tree/c405a6a73878ce3beb4323d26bc6fa674a485f36) em revisão fixa. O Catppuccin GTK vem da [release v1.0.3](https://github.com/catppuccin/gtk/releases/tag/v1.0.3) (Mocha Mauve, nome `catppuccin-mocha-mauve-standard+default`). Esse upstream GTK está arquivado; a compatibilidade visual com futuras versões do Cinnamon/GTK não é garantida.

O ZIP do Catppuccin pode conter pastas com sufixos `-dark` e `-light`. O instalador identifica a variante escura com CSS Cinnamon/GTK3, normaliza o nome local e rejeita caminhos inseguros. Se uma versão antiga reportou `Caminho inesperado no ZIP`, atualize com `git pull --ff-only` e reaplique o perfil; não é necessário apagar temas existentes.

Os arquivos ficam em `${XDG_DATA_HOME:-$HOME/.local/share}/themes`. O script valida CSS Cinnamon e GTK3 antes de mover os arquivos baixados e aplica o tema do desktop, dos aplicativos GTK3 e das bordas quando disponíveis. Não executa instaladores externos, não usa sudo e não sobrescreve temas existentes. Se a pasta existente estiver incompleta, informa o problema. Variáveis CINNAMON_SWEET_THEME e CINNAMON_CATPPUCCIN_THEME continuam aceitas para temas personalizados já instalados, inclusive o nome legado Catppuccin-Mocha.

Requisitos: internet, git (Sweet), curl e Python 3 (Catppuccin). O perfil Premium instala a dock; se necessário instale as ferramentas de download com `sudo apt install git curl python3`. O dry-run não baixa nada. O Catppuccin seleciona ícones roxos Mint-Y ou Papirus-Dark quando disponíveis, configura botões à direita e aplica um SVG urbano original. GTK4/libadwaita recebe preferência escura e, em LMDE 7, ajuste restrito de contraste do botão fechar; não se substituem temas completos. A validação automatizada usa arquivos simulados; teste a aparência em VM.

Magic Lamp: Premium/Full e os perfis macOS, Sweet e Catppuccin instalam e habilitam automaticamente [Magic Lamp Effect](https://cinnamon-spices.linuxmint.com/extensions/view/102) (Cinnamon >= 5.6.8), via ZIP HTTPS oficial do Cinnamon Spices, no diretório de extensões do usuário. A instalação valida o UUID e o conteúdo do arquivo ZIP, preserva outras extensões e cópias existentes, habilita os efeitos Cinnamon e verifica o carregamento pelo D-Bus. Se houver falha, o script informa o erro em vez de declarar sucesso; saia e entre na sessão caso o Cinnamon ainda não tenha carregado a extensão. Burn My Windows e Flipper são opcionais; não configure efeitos concorrentes de minimizar. O Magic Lamp usa a geometria da lista de janelas do Cinnamon; o destino da animação pode ser o painel superior, não o ícone do Plank.

Backups em ~/.local/state/linux-hybrid-v2/cinnamon (ou XDG_STATE_HOME); restaurar recupera último snapshot; restaurar-original (ou bash install.sh --restore-desktop) recupera o primeiro snapshot existente, incluindo dconf Cinnamon, Plank e autostart gerenciado. Ambos guardam o estado atual antes de restaurar e tentam recuperá-lo em caso de falha. Não reaplicam atalhos e temas, mas não revertem alterações de pacotes e outras configurações que não fazem parte do snapshot. Logout/login pode ser necessário. A restauração sobrescreve alterações Cinnamon feitas depois do snapshot. Não use sudo nos comandos de perfil. Os testes de simulação não validam a animação real na VM.

## Dock, painel e atalhos Windows

Nos perfis com Plank, o painel único vai para o topo e fica sempre visível; ao desligar a dock, o painel retorna à borda inferior e fica visível. Layouts com múltiplos painéis são preservados. No Catppuccin, a dock tem alinhamento central, deslocamento zero, ícones de 36 px (48 px em monitor primário de largura >= 1920 detectado pelo xrandr), zoom 150%, fundo Mocha translúcido e ocultação automática por deslizamento (sem fade global) em hardware físico; em VMs, a dock permanece visível por padrão para evitar falhas de reexibição pela borda. A largura depende dos aplicativos fixados e abertos; estes são preservados. O wallpaper SVG original é inspirado na imagem LinuxScoop, não é o wallpaper fotográfico nem inclui Conky ou recursos pagos. Para usar seu wallpaper local, defina CINNAMON_CATPPUCCIN_WALLPAPER antes de aplicar.

```bash
bash scripts/atalhos-windows-cinnamon.sh --dry-run
bash scripts/atalhos-windows-cinnamon.sh --apply
```

Os perfis de instalação e aplicação visual normal acionam o mapa de atalhos, com backup dconf. Super (Win)+E, D, L, R, Tab, setas, Ctrl+Super+setas, Super+Shift+S, Alt+Tab, Alt+F4, Ctrl+Alt+T e, se os aplicativos existirem, Super+I e Ctrl+Shift+Esc. O mapa substitui apenas os conflitos conhecidos de Super+L (Looking Glass) e Super+Up/Down (tile vertical), preserva demais atalhos ocupados e informa incompatibilidades. Win+V e menu de contexto Win+X não são emulados. Valide no Cinnamon e na VM.


### Reparar dock e Magic Lamp (sem reinstalar o ambiente)

Em um terminal da sessão Cinnamon **X11**:

```bash
bash install.sh --check-session
CINNAMON_PLANK_HIDE_MODE=none bash scripts/perfis-cinnamon.sh dock on
bash scripts/perfis-cinnamon.sh status
```

`dock on` reaplica o zoom 150%, inicia/reinicia a dock após mover o painel e configurar o tema, salva autostart habilitado para os próximos logins Cinnamon X11 e log em todos os perfis, e instala/habilita o Magic Lamp. Não troca o wallpaper nem reinstala ferramentas dev. O modo `none` deixa a dock visível para diagnosticar ocultação; `intelligent` e `auto` também são aceitos. Por padrão em hardware físico, macOS/Sweet usam ocultação inteligente e Catppuccin usa auto-hide; em VMs, a dock fica visível. Plank não funciona no Wayland; use Cinnamon X11 na tela de login. Não adicione repositórios externos de outra versão da distro para corrigir a dock.

**Correção de reinicialização:** versões anteriores gravavam `Hidden=true` na entrada gerenciada e a política de início manual podia desabilitá-la. Para reparar somente o autostart existente (incluindo entradas antigas ocultas), sem alterar dconf, tema, painel, wallpaper ou reinstalar ferramentas:

```bash
bash scripts/perfis-cinnamon.sh dock repair --dry-run
bash scripts/perfis-cinnamon.sh dock repair
bash scripts/perfis-cinnamon.sh status
```

Se a dock estiver ausente, o reparo a inicia; se já estiver em execução, não reinicia. Depois do próximo login Cinnamon X11, o launcher do usuário inicia somente a dock e grava `~/.local/state/linux-hybrid-v2/cinnamon/plank-login.log` (ou XDG_STATE_HOME). Não há serviço root, watchdog ou reinício automático de toda a sessão. `dock off` mantém a dock desativada; se a entrada gerenciada foi removida, use `dock on` conscientemente. A política `--lean-startup` preserva a entrada gerenciada; outros autostarts Plank continuam sujeitos à política manual.

O status verifica processo Plank, configuração do zoom, autostart habilitado e extensão em execução; não comprova visualmente a animação do hover. Algumas distribuições empacotam Plank sem suporte real ao zoom: o [Plank Reloaded](https://plankreloaded.org/) pode ser instalado quando oferecido pelos repositórios já configurados (sem substituir uma instalação existente automaticamente). Se o zoom não aparecer mesmo com status positivo, informe a versão de Plank, sessão e log para diagnosticar a compilação/composição gráfica.

### Reparar a animação do Plank no Catppuccin

Com cinnamon-catppuccin ativo, execute:

```bash
cd ~/configs-linux
git pull --ff-only
bash scripts/perfis-cinnamon.sh atual
bash scripts/perfis-cinnamon.sh dock on
```

O script preserva os lançadores, guarda backup dconf e seleciona uma versão do tema identificada pelo hash do arquivo, sem substituir a cópia antiga. Usa FadeOpacity=1 (deslizamento), zoom 150%, auto-hide independente das janelas em hardware físico e modo sempre visível em VMs; desativa pressure-reveal quando disponível. Reinicia Plank após as alterações de painel e tema. O fundo Mocha mantém a própria transparência. Para investigar se o erro persistir, execute:

```bash
plank --version
gsettings list-recursively net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/
pgrep -a -u "$UID" -x plank
tail -n 60 "${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2/cinnamon/plank.log"
```

Para forçar a ocultação automática na VM, use `CINNAMON_CATPPUCCIN_HIDE_MODE=auto bash scripts/perfis-cinnamon.sh dock on`. Para forçar a dock sempre visível, use `CINNAMON_CATPPUCCIN_HIDE_MODE=none bash scripts/perfis-cinnamon.sh dock on`. A variável vale para a execução; sem ela, o script detecta a VM automaticamente. Se o problema persistir mesmo com ocultação desligada, investigue composição X11/Muffin e aceleração gráfica (especialmente em VM). Os testes isolados verificam as configurações e a sequência de reinício, mas não reproduzem o hover real.


### Dock Catppuccin visível sem faixa reservada (X11)

No modo `none`, o Plank normalmente reserva uma faixa na área de trabalho. O perfil Catppuccin aplica uma sobreposição X11 após iniciar a dock e no login, usando `wmctrl` e `xprop` para remover exclusivamente os struts da janela identificada como Plank. Se essas ferramentas estiverem ausentes, instale `wmctrl` e `x11-utils` pelo gerenciador de pacotes. A dock fica visível sobre as janelas, com zoom mantido, e pode cobrir parte do conteúdo inferior. Não há processo de monitoramento permanente. Se a resolução mudar ou o Plank recriar a janela, a reserva pode retornar; reaplique `bash scripts/perfis-cinnamon.sh dock on`. Os modos com ocultação automática não recebem essa intervenção.


## Wallpapers por perfil

O módulo `lib/cinnamon-wallpaper.sh` resolve e aplica o papel de parede em todas as trocas de perfil. Sweet usa um SVG abstrato roxo/rosa, macOS um abstrato azul, Minimalist um fundo grafite e Catppuccin mantém o SVG urbano Mocha. São artes originais do script, não os wallpapers exatos dos vídeos. Classic restaura o snapshot inicial (inclusive a configuração de wallpaper e slideshow); Restaurar recupera o backup anterior. Os SVGs gerados ficam em `${XDG_DATA_HOME:-$HOME/.local/share}/backgrounds/linux-hybrid`, sem substituir arquivos existentes. O Catppuccin usa o SVG já versionado em assets.

Para reaplicar e corrigir um fundo herdado:

```bash
cd ~/configs-linux
git pull --ff-only
bash scripts/perfis-cinnamon.sh aplicar cinnamon-sweet
```

Os perfis não clássicos desativam a apresentação de slides, definem zoom e opacidade de 100%, e conferem o URI gravado. Se o arquivo informado estiver ausente ou ilegível, o perfil é interrompido com erro. Para personalizar, use `CINNAMON_SWEET_WALLPAPER`, `CINNAMON_MACOS_WALLPAPER`, `CINNAMON_MINIMALIST_WALLPAPER` ou `CINNAMON_CATPPUCCIN_WALLPAPER` com um caminho local de imagem. Exemplo:

```bash
CINNAMON_SWEET_WALLPAPER="$HOME/Imagens/meu-fundo.jpg" bash scripts/perfis-cinnamon.sh aplicar cinnamon-sweet
```

O comando `dock on` não modifica o wallpaper. Os testes verificam a troca repetida entre quatro fundos, desativação do slideshow e caminhos personalizados. Não há configuração independente de imagem de bloqueio no esquema screensaver verificado no LMDE 7.


## Windows 11 (Cinnamon)

```bash
bash scripts/perfis-cinnamon.sh aplicar cinnamon-windows11 --dry-run
bash scripts/perfis-cinnamon.sh aplicar cinnamon-windows11
```

Inspirado em [mint-win11](https://github.com/YasasPasinduFernando/mint-win11) e [mint-win11-desktop](https://github.com/NurMohammadDuari/mint-win11-desktop), sem executar instaladores externos. Usa tema e ícones nativos Mint-Y, barra inferior de 48 px, menu e lista de tarefas existentes centralizados, relógio e bandeja à direita. Preserva IDs dos applets e favoritos, exige painel único com menu e lista de janelas nativos. Plank fica desligado e os atalhos Windows são reaplicados. O wallpaper azul original pode ser substituído via CINNAMON_WINDOWS11_WALLPAPER. O menu é o Cinnamon nativo, não uma cópia do menu Microsoft. Retorne ao visual anterior com `bash scripts/perfis-cinnamon.sh restaurar`.

### Botões e modo escuro

Para reparar a janela do Monitor do Sistema e ativar o modo escuro sem reinstalar, execute `bash install.sh --fix-window-buttons` na sessão Cinnamon X11. Verifique com `bash scripts/botoes-cinnamon.sh --verify` e reabra o aplicativo. O script preserva outras configurações e cria backup quando necessário.
