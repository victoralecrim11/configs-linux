# Manutenção do configs-linux

O ponto de entrada é `install.sh`. Os arquivos em `lib/` são módulos carregados pelo Bash; os arquivos em `scripts/` são utilitários delegados ou executáveis separadamente. Cada módulo tem uma descrição em português e comentários de contratos, condições, operações, validações e pontos de recuperação. O instalador histórico em `scripts/kubuntu-hybrid-setup-v1.0.2.sh` é preservado para referência.

## Fluxo da instalação

1. Carregar módulos, inicializar flags e interpretar os argumentos.
2. Tratar modos isolados (restauração, diagnóstico, ferramentas, navegadores, etc.) sem misturá-los com os perfis.
3. Detectar família de pacotes e sessão gráfica separadamente.
4. Normalizar perfil e extras; aplicar a mesma política ao plano, à instalação e à verificação.
5. Se `--dry-run`, exibir o plano e retornar sem usar sudo ou alterar a máquina.
6. Validar pré-requisitos, solicitar sudo somente para operações privilegiadas, gravar log e backup.
7. Executar Dev Fullstack, recursos comuns e extras selecionados.
8. Aplicar a política de início manual dos opcionais (preservar dock gerenciada Cinnamon, CopyQ, Touchégg e essenciais) e conferir componentes instalados. Registrar falhas, resultados parciais ou sucesso.

## Onde alterar cada funcionalidade

| Responsabilidade | Arquivos |
| --- | --- |
| Interface e execução | `install.sh`, `lib/core.sh` |
| Detecção e gerenciadores | `lib/platform.sh`, `lib/pacman.sh` |
| Política clean, extras e auditoria | `lib/profile-policy.sh`, `lib/install-status.sh`, `lib/isolated-dev.sh` |
| Desenvolvimento e SDKs | `lib/dev.sh`, `lib/php-dev.sh`, `lib/google-dev.sh`, `lib/dev-ai-tools.sh` |
| Instalações isoladas | `lib/only-tools.sh` (catálogo, plano e despacho); `tests/only-tools-smoke.sh` |
| Apps e contêineres | `lib/browsers.sh`, `lib/docker.sh`, `lib/virtualbox.sh`, `lib/lm-studio.sh`, `lib/flatpak-discover.sh` |
| Desktop comum e visual | `lib/common-desktop.sh`, `lib/full-visual.sh`, `lib/kde-*.sh`, `lib/cinnamon-*.sh` |
| Perfis, dock e restauração | `scripts/perfis-kde.sh`, `scripts/perfis-cinnamon.sh`, `scripts/xfce-taskbar.sh`, `scripts/catalogo-visual-kde.sh` |
| Gestos, botões e efeitos | `scripts/atalhos-windows-*.sh`, `scripts/gestos-touchpad-cinnamon.sh`, `scripts/botoes-cinnamon.py`, `scripts/*magic-lamp.py` |
| Recursos do sistema e RAM | `lib/system-tools.sh`, `scripts/diagnostico-ram.sh`, `scripts/lean-startup.py` |

## Convenções

- Comentários em português devem explicar a intenção e efeitos da instrução lógica, seus parâmetros, pré-condições e proteção de dados. Não repita apenas a sintaxe de `fi`, `done`, chaves ou linhas de continuação.
- Mantenha `--help`, parser de opções, política de extras, plano de simulação, inventário e testes sincronizados.
- `set -Eeuo pipefail` protege o fluxo contra erros, variáveis não definidas e falhas de pipelines; não remova as verificações explícitas nos comandos condicionais.
- `[[ ... ]]` testa expressões/arquivos, `(( ... ))` testa valores aritméticos. `|| return 1` propaga falha; `|| die` interrompe a execução.
- `"${1:-...}"` define o valor padrão de argumento possivelmente vazio; `"${ARRAY[@]}"` preserva cada elemento do array.
- `source` carrega o módulo no mesmo processo; `exec` delega a ação e o retorno a outro programa.
- Blocos heredoc contêm dados, configurações, comandos Python/JS ou textos de ajuda. Não insira comentários de Bash dentro desses dados inadvertidamente.
- Backups e logs respeitam `XDG_STATE_HOME` (por padrão `~/.local/state/linux-hybrid-v2/`). Não remova backups nem invente um snapshot pré-instalação.
- Não execute o script inteiro como root; não use remoções automáticas de pacotes, atualização parcial Pacman ou desative verificações de assinatura.
- Alterar a aparência de Cinnamon, KDE ou XFCE exige testar o ambiente apropriado; testes com mocks não homologam o desktop real.

## Validação antes de publicar

```bash
git diff --check
bash tests/smoke.sh
bash tests/perfis-kde-smoke.sh
bash tests/sweet-barra-smoke.sh
bash tests/browsers-smoke.sh
bash tests/wallpaper-dev-smoke.sh
bash tests/centralizar-barra-cinnamon-smoke.sh
```

Para alterações em um módulo, rode também seu smoke isolado (por exemplo, `bash tests/desktop-restore-smoke.sh` e `bash tests/xfce-taskbar-smoke.sh` para rollback visual). A CI executa a suíte agregada; os testes simulados não instalam pacotes nem modificam a sessão real. Após aprovação, valide em uma VM com snapshot e confira `--verify-profile`.
