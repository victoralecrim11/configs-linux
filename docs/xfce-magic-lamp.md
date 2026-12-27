# Magic Lamp no Linux Mint XFCE

O recurso é um extra isolado para Linux Mint de base Ubuntu, XFCE X11, com a integração mintdesktop e perfil Compiz GSettings `mint` fornecidos pela distribuição. Não se aplica ao XFCE Wayland, Cinnamon, KDE, LMDE ou outras distros. A disponibilidade de pacotes depende dos repositórios APT já configurados; nenhum PPA é acrescentado. O gerenciador Xfwm4 continua a opção padrão nos perfis de instalação, sem novos processos de inicialização automática.

## Barra de tarefas com apenas ícones (independente do Compiz)

Todos os perfis de instalação aplicam `show-labels=false` ao plugin nativo XFCE *Botões de janelas* (`tasklist`). Para usar sem reinstalar, execute `bash install.sh --xfce-taskbar icons` no terminal gráfico; consulte com `status` ou volte a exibir títulos com `labels` (mesmo prefixo). A opção aceita `--dry-run`, não altera agrupamento, atalhos, altura, posição ou WM, e não instala componentes. O efeito deve ser imediato, sem reiniciar o painel.

## Ativar e consultar

Abra o terminal dentro da sessão gráfica, como usuário normal:

```bash
cd ~/configs-linux
bash install.sh --xfce-magic-lamp on --dry-run
bash install.sh --xfce-magic-lamp on
bash install.sh --xfce-magic-lamp status
```

A opção `on` instala Compiz, plugins, decorador GTK, CCSM e bindings Gio necessários, usando a simulação APT que bloqueia remoção de pacotes. Verifica o perfil padrão Mint, preserva os plugins ativos e exige os componentes básicos de decoração, movimentação e redimensionamento. Ajusta apenas minimizar/restaurar (Magic Lamp, 350 ms), habilita Animation se necessário e seleciona Compiz na configuração nativa do Mint para o próximo login. Não reinicia processos do desktop.

Faça logout/login após salvar os documentos. Teste minimizar e restaurar janelas comuns, bordas, atalhos Alt+F4 e Alt+Tab, posicionamento de janelas, múltiplos monitores e consumo de RAM. O efeito depende da aceleração OpenGL; em VM, teste com snapshot e 3D se disponível. `status` confirma a configuração selecionada, não a renderização. Para verificar o gerenciador em execução, use `wm-detect` (quando disponível).

Pode ajustar outros efeitos manualmente no CCSM (`ccsm`), mas alterações manuais nas mesmas chaves podem impedir a reversão automática com segurança.

## Desativar e recuperar

```bash
bash install.sh --xfce-magic-lamp off --dry-run
bash install.sh --xfce-magic-lamp off
```

O backup fica em `${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2/xfce-magic-lamp.json`; restaura a seleção anterior do WM e as chaves tocadas, inclusive quando eram valores padrão não definidos explicitamente. Nenhum pacote é removido. Faça logout/login novamente. Se estava usando Compiz antes, o comando restaura a configuração anterior do Compiz, não força Xfwm4. Se houver edição externa depois da aplicação, o comando interrompe e mantém o backup.

Se Compiz deixar a sessão sem decoração ou instável, use o menu **Configurações da área de trabalho** (Desktop Settings) do Mint para escolher Xfwm4 + Compositing. Se necessário, em um terminal da sessão gráfica, execute `xfwm4 --replace` e depois escolha Xfwm4 nas configurações do Mint para persistir. Caso a interface não responda, use um terminal virtual (Ctrl+Alt+F3), entre na mesma conta e execute:

```bash
DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u)/bus" \
  gsettings set com.linuxmint.desktop xfce-window-manager xfwm4-composite
```

Depois reinicie a sessão gráfica com segurança. A recuperação manual pode mudar a seleção do gerenciador fora do backup; não apague o backup sem conferir as configurações anteriores.

## Validação

```bash
bash tests/xfce-magic-lamp-smoke.sh
```

O smoke usa schemas Gio isolados em memória, sem alterar DConf, e testa os modos de simulação/desfazer, rejeição de Wayland e outros desktops, preservação de plugins e valores anteriores. Não substitui a homologação gráfica em VM ou hardware.

Referências: [integração mintdesktop](https://github.com/linuxmint/mintdesktop), [Compiz Animation](https://www.compiz-fusion.org/wiki_subdomain/plugins/animation.html).
