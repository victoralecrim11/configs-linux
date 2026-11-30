# Linux Mint Debian Edition 7 (LMDE 7 Gigi) — VirtualBox e script

O **LMDE 7 Gigi** usa **Debian 13 Trixie** como base e traz **Cinnamon**, não KDE Plasma. O instalador deste repositório aceita **somente o perfil `dev-fullstack`** no LMDE; `premium`, `full`, Krema, KWin, Magic Lamp, atalhos e presets KDE ficam bloqueados/não são aplicados. Não instale Plasma apenas para executar o script. Distros Linux Mint baseadas em Ubuntu não estão homologadas por esta alteração.

## 1. Instalar LMDE 7 numa máquina virtual VirtualBox

1. Baixe a ISO 64 bits oficial em https://www.linuxmint.com/download_lmde.php (LMDE 7 Gigi, Cinnamon). Confira os checksums publicados no site antes de usar.
2. No VirtualBox, clique **Novo**. Nome: `LMDE 7 - Teste`; tipo **Linux**; versão **Debian (64-bit)**. Se o modo de instalação desassistida aparecer, selecione **Ignorar instalação desassistida**.
3. Com RAM de 20 GB no host, use **4096 a 6144 MB RAM**, **2 a 4 vCPUs** (evite ultrapassar metade dos threads do host), **40 a 60 GB** de disco VDI, alocação dinâmica. Deixe EFI desativado para um teste simples, usando BIOS virtual.
4. Em **Tela**, selecione **VMSVGA**, **128 MB de memória de vídeo** e comece com **aceleração 3D desativada**. Ative 3D depois somente se necessário e estável. Em **Armazenamento**, monte a ISO no drive óptico. Rede: **NAT**.
5. Inicie a VM e entre na sessão live. Abra **Install Linux Mint**. Selecione **Português do Brasil**, fuso **America/Sao_Paulo**, layout do teclado **Português (Brasil) ABNT2**, conforme seu teclado. Crie usuário e senha.
6. Escolha instalação automática usando o **disco virtual** (confira a capacidade e o dispositivo; não selecione discos físicos do host!). O disco VDI será apagado. Confirme, aguarde concluir, reinicie e remova a ISO do drive virtual se for solicitado.
7. No sistema instalado, abra Terminal, atualize e reinicie:
   ```bash
   sudo apt update
   sudo apt full-upgrade
   sudo reboot
   ```
8. Para melhor integração com VirtualBox, tente:
   ```bash
   sudo apt install -y virtualbox-guest-utils virtualbox-guest-x11
   sudo reboot
   ```
   Se já estiverem instalados, o APT mantém os pacotes. No VirtualBox, habilite área de transferência compartilhada bidirecional, se desejar.
9. Crie um **snapshot** da VM antes de testar o instalador.

## 2. Preparar o script no LMDE

```bash
sudo apt update
sudo apt install -y git
cd "$HOME"
git clone https://github.com/victoralecrim11/configs-linux.git
cd configs-linux
bash install.sh --detect
bash install.sh --profile dev-fullstack --dry-run
```

**Saída esperada**: `Familia: apt` e `Backend: lmde`. Se aparecer `nao homologado`, não execute a instalação; confira `cat /etc/os-release` e a versão do script. Se estiver testando a implementação antes do merge, use `git switch feat/lmde7-cinnamon-support`. Após merge na `main`, basta `git pull --ff-only`.

O comando `bash install.sh --check-session` é um teste **específico para KDE Wayland** e deve falhar no Cinnamon: isso **não** impede `dev-fullstack`.

## 3. Instalação segura

```bash
bash install.sh --profile dev-fullstack
```

O instalador solicita sudo quando necessário; **nunca use `sudo bash install.sh`**. Instala o conjunto de desenvolvimento (Git, compiladores, Python, pipx, JDK 21, Maven, PHP/Composer, NVM e Node LTS), fontes, Flatpak e **mintinstall**. Não instala Discover nem modifica painéis e atalhos do Cinnamon.

Extras opcionais, após revisar as mudanças e os repositórios externos:

```bash
bash install.sh --profile dev-fullstack --with-node --with-docker --with-dotnet --with-vscode --dry-run
bash install.sh --profile dev-fullstack --with-docker --with-dotnet --with-vscode
```

NVM já fornece Node LTS; `--with-node` instala **também** a versão APT e costuma ser desnecessário. `--with-dotnet` usa o feed Microsoft para **Debian 13**, que não equivale à homologação oficial do LMDE: avalie a compatibilidade antes de confirmar. `--with-vscode` pede consentimento para adicionar o repositório Microsoft. O serviço Docker não é iniciado automaticamente.

## 4. Validar resultado

```bash
bash install.sh --status
bash install.sh --verify-profile dev-fullstack
flatpak remotes --show-details
nvm --version
node --version
npm --version
java -version
python3 --version
php --version
```

Se `nvm` não for encontrado, feche e reabra o Terminal. O Mint Software Manager costuma já vir instalado; o script apenas verifica sua presença. Flathub é adicionado somente se não estiver configurado.

## Limitações explícitas

- **`premium` e `full` não são suportados no Cinnamon/LMDE**. Os comandos recusam esses perfis antes de instalar.
- O catálogo `scripts/perfis-kde.sh` é **somente KDE**, não um gerenciador de temas Cinnamon.
- `--check-session` diagnostica **KDE Wayland**, não Cinnamon.
- A base de pacotes é APT/Debian 13, mas uma instalação real dos pacotes e extras precisa ser validada na VM; os testes automatizados de detecção não substituem esse teste.
- Faça snapshot antes de instalar extras ou alterar repositórios.

Referências oficiais: [Downloads LMDE](https://www.linuxmint.com/download_lmde.php), [notas do LMDE 7](https://www.linuxmint.com/rel_gigi.php), [guia de instalação](https://linuxmint-installation-guide.readthedocs.io/).
