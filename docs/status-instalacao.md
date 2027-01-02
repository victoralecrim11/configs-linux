# Status dos perfis de instalação

O projeto mantém **perfis de instalação e de aparência em sistemas separados**:

| Tipo | Comando | Conteúdo |
| --- | --- | --- |
| Instalação | `bash install.sh --status` | `dev-fullstack`, resultados de execução e inventário de pacotes |
| Aparência | `bash scripts/perfis-kde.sh listar` | Snapshots personalizados do KDE, como Sweet ou Hybrid Premium |

## Consultar sem modificar o sistema

```bash
cd ~/configs-linux

bash install.sh --status
bash install.sh --list-profiles
bash install.sh --verify-profile dev-fullstack

# Simulação não instala nem registra uma conclusão
bash install.sh --profile dev-fullstack --dry-run
```

A verificação mostra quantos pacotes básicos estão instalados e quais faltam. Os extras são verificados quando foram solicitados e registrados em uma instalação. Os pacotes Flatpak/Discover são comuns a todos os perfis; em desktop, quando selecionado, o inventário também verifica Whatsie (`whatsie-flatpak`) nos escopos de usuário e sistema, mas `--status` e `--verify-profile` não verificam a existência do remoto Flathub nem a disponibilidade efetiva da fonte no Discover. Para isso, execute `flatpak remotes --show-details` e confira a seção **Fontes** do Discover.

Novos registros usam `chrome-flatpak`, `edge-flatpak`, `firefox-flatpak`, `vscode-flatpak` e `system-tools-flatpak` para verificar os IDs exatos em ambos os escopos. Registros anteriores com `chrome`, `edge` ou `system-tools` continuam auditando os respectivos pacotes nativos. A instalação isolada de navegadores não grava estado de perfil; use `flatpak list --app`.

Novas execuções Dev Fullstack registram também `zsh`: o pacote nativo e a presença/sintaxe do bloco de PATH gerenciado são verificados (ausência do bloco: `zsh-path`). Registros anteriores não passam a exigi-lo; `--zsh-only` não altera registros do perfil. A verificação não executa as configurações do usuário nem garante que todos os programas estejam disponíveis em cada projeto.

Os presets visuais Sweet, Layan e Breeze **não entram na contagem de pacotes**; são snapshots independentes. Por padrão não são registrados pelo `install.sh`: use `bash scripts/catalogo-visual-kde.sh instalar-todos`. Para saber quais existem, rode `bash scripts/catalogo-visual-kde.sh listar` e `bash scripts/perfis-kde.sh listar`.

## Registro automático de cada etapa

A partir desta versão, o instalador armazena arquivos locais em:

```text
~/.local/state/linux-hybrid-v2/perfis-instalacao/
└── dev.state        # identificador interno legado de dev-fullstack
```

Cada arquivo é gravado atomicamente, com permissão `0600`, e contém perfil, data UTC, distribuição, extras e resultado. Esses arquivos são **dados**, nunca executados como scripts.

| Resultado | Significado |
| --- | --- |
| `concluido` | Etapa executada e dependências previstas presentes |
| `parcial` | Etapa retornou, mas alguma dependência exigida está ausente |
| `falhou` | Execução interrompida durante a etapa |
| `desatualizado` | Registro de conclusão existe, porém uma nova inspeção encontrou pacotes ausentes |
| `sem registro` | Nenhuma conclusão foi registrada pelo rastreador |

Registros históricos `premium.state` e `full.state` não são excluídos, alterados ou exibidos pelo novo instalador. Apenas Dev Fullstack recebe novos registros.

O perfil aparece como **`dev-fullstack`** nos comandos e no status. O nome antigo **`dev`** continua aceito para instalação e consulta; ambos compartilham o mesmo registro local `dev.state`, evitando perder o histórico existente.

**Instalações anteriores à implementação não são marcadas automaticamente como concluídas.** Mesmo um inventário 24/24 prova apenas a presença dos pacotes, não a origem da instalação ou a aplicação do tema/painel. Uma nova execução real e validada cria o registro.

As consultas `--status`, `--verify-profile`, `--list-profiles` e as simulações `--dry-run` **não escrevem estado**. As configurações visuais permanecem separadas em `~/.local/share/linux-hybrid/profiles/`.

Para investigar instalações parciais, consulte os logs `~/.local/state/linux-hybrid-v2/install-*.log` e o [guia de problemas](solucao-de-problemas.md).

Docker Engine, Compose e Buildx são verificados em Dev Fullstack quando solicitados; Docker Desktop somente quando solicitado com `--with-docker-desktop` durante a instalação do perfil. `--docker-only` não registra conclusão de perfil. O inventário não testa o daemon nem executa containers.

## Política clean e migração

Registros novos (`version=2`) guardam os módulos realmente solicitados; o inventário exige apenas a base e os extras gravados. Registros antigos (`version=1`) são lidos com a política anterior, sem exigir Mise, sem reescrever o arquivo e sem remover ferramentas. Uma nova instalação registra o escopo novo. Nix e Mise são verificados por executável/versão; o SDK .NET no HOME (ou existente) é verificado com `--list-sdks` e `--list-runtimes`, não por download de runtimes ou execução do daemon.

O extra Video Downloader Studio verifica o pacote e o executável quando registrado. Registros anteriores não passam a exigir o Studio automaticamente. Os modos do [catálogo isolado](instalacao-isolada.md), incluindo `--downloader-studio-only`, não gravam nem alteram o registro Dev Fullstack; para o Studio, confira o executável com `command -v video-downloader-studio` e o pacote pelo gerenciador da distribuição.

DBeaver Community é verificado pelo ID Flatpak `io.dbeaver.DBeaverCommunity` quando o extra `dbeaver` foi registrado. Novas instalações `--with-all-tools` em desktop registram esse extra; registros antigos não passam a exigir o aplicativo. A instalação isolada `--dbeaver-only` não altera registros do perfil.

ONLYOFFICE Desktop Editors é verificado pelo ID Flatpak `org.onlyoffice.desktopeditors` quando o extra `onlyoffice` foi registrado. Novas instalações `--with-all-tools` em desktop registram o extra; as antigas não passam a exigir o aplicativo. `--onlyoffice-only` não altera o registro do perfil.
