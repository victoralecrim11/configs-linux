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

Premium instala Plank, Papirus e dconf-cli, fontes e Flatpak com mintinstall. Aplica cinnamon-macos: dock inferior centralizada, 48 px, zoom 150%, ocultação inteligente, efeitos Cinnamon e painel único movido para cima se originalmente inferior. Layouts complexos são preservados. Full acrescenta Dev Fullstack. Dev não altera o visual. Mint 22.3 usa Ubuntu 24.04; não recebe feed Debian. Extras dependem da disponibilidade APT.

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
```

| Perfil | Comportamento |
|---|---|
| cinnamon-macos | Plank animado e painel superior |
| cinnamon-sweet | Mesmo layout, tema Cinnamon/GTK Sweet instalado automaticamente |
| cinnamon-catppuccin | Mesmo layout, tema Cinnamon/GTK Catppuccin Mocha Mauve instalado automaticamente |
| cinnamon-minimalist | Desliga Plank e efeitos Cinnamon |
| cinnamon-classic | Restaura primeiro snapshot do usuário, não redefine configurações de fábrica |

### Instalação automática de Sweet e Catppuccin

```bash
bash scripts/perfis-cinnamon.sh aplicar cinnamon-sweet --dry-run
bash scripts/perfis-cinnamon.sh aplicar cinnamon-sweet
bash scripts/perfis-cinnamon.sh aplicar cinnamon-catppuccin
```

O Sweet vem de [EliverLara/Sweet](https://github.com/EliverLara/Sweet/tree/c405a6a73878ce3beb4323d26bc6fa674a485f36) em revisão fixa. O Catppuccin GTK vem da [release v1.0.3](https://github.com/catppuccin/gtk/releases/tag/v1.0.3) (Mocha Mauve, nome `catppuccin-mocha-mauve-standard+default`). Esse upstream GTK está arquivado; a compatibilidade visual com futuras versões do Cinnamon/GTK não é garantida.

Os arquivos ficam em `${XDG_DATA_HOME:-$HOME/.local/share}/themes`. O script valida CSS Cinnamon e GTK3 antes de mover os arquivos baixados e aplica o tema do desktop, dos aplicativos GTK3 e das bordas quando disponíveis. Não executa instaladores externos, não usa sudo e não sobrescreve temas existentes. Se a pasta existente estiver incompleta, informa o problema. Variáveis CINNAMON_SWEET_THEME e CINNAMON_CATPPUCCIN_THEME continuam aceitas para temas personalizados já instalados, inclusive o nome legado Catppuccin-Mocha.

Requisitos: internet, git (Sweet), curl e Python 3 (Catppuccin). O perfil Premium instala a dock; se necessário instale as ferramentas de download com `sudo apt install git curl python3`. O dry-run não baixa nada. Ícones, wallpapers, GTK4/libadwaita e Flatpak não são alterados. A validação automatizada usa arquivos simulados; teste a aparência em VM.

Magic Lamp: abra Configurações → Extensões → Baixar → Magic Lamp Effect (https://cinnamon-spices.linuxmint.com/extensions/view/102). Instale e habilite manualmente; confirme compatibilidade. Burn My Windows (https://cinnamon-spices.linuxmint.com/extensions/view/103) e Flipper são opcionais via Spices. Não habilite efeitos de minimizar concorrentes.

Backups em ~/.local/state/linux-hybrid-v2/cinnamon (ou XDG_STATE_HOME); restaurar recupera último snapshot, incluindo dconf Cinnamon, Plank e autostart gerenciado. Logout/login pode ser necessário. A restauração sobrescreve alterações Cinnamon feitas depois do snapshot. Não use sudo nos comandos de perfil. Os testes de simulação não validam a animação real na VM.
