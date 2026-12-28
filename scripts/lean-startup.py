#!/usr/bin/env python3
# Planeja, aplica e restaura a política de início manual de opcionais; preserva unidades essenciais
# e processos em execução.
"""Keep known optional applications installed but out of login/boot.
Never stop a running process, mask a unit, or touch unrelated entries.
"""
import argparse
import base64
import configparser
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

SYSTEM_UNITS = (
    "docker.service", "docker.socket", "containerd.service",
    "nix-daemon.service", "nix-daemon.socket",
    "ollama.service", "vboxautostart-service.service", "vboxautostart.service",
    "desktop-commander.service", "desktop-commander-remote.service",
)
USER_UNITS = (
    "docker-desktop.service", "docker.service", "docker.socket",
    "containerd.service", "ollama.service", "lm-studio.service",
    "desktop-commander.service", "desktop-commander-remote.service",
)
# Exact desktop IDs and unlocalized application names, not broad substrings.
APPS = {
    "plank", "plank-reloaded",
    "docker-desktop", "com.docker.desktop", "claude", "claude-desktop",
    "claude-desktop-unofficial", "chatgpt", "chatgpt-desktop",
    "com.openai.chatgpt", "lm-studio", "linux-hybrid-lm-studio",
    "com.lmstudio.lmstudio", "obsidian", "md.obsidian.obsidian",
    "whatsie", "com.ktechpit.whatsie", "google-chrome", "google-chrome-stable",
    "google-chrome-background", "chromium", "chromium-browser", "microsoft-edge", "microsoft-edge-stable",
    "firefox", "org.mozilla.firefox", "code", "visual-studio-code", "vscode",
    "com.visualstudio.code", "antigravity", "configs-linux-antigravity-ide",
    "eclipse", "org.eclipse.java", "desktop-commander",
    "desktop-commander-remote", "remote-desktop-commander", "ollama",
}
HIDDEN = b"[Desktop Entry]\nType=Application\nName=Manual startup\nHidden=true\n"
MAX_SIZE = 1024 * 1024


# Normaliza um valor usado nas comparações de identificação.
def normalize(value):
    return re.sub(r"[ _]+", "-", value.strip().lower())


# Executa o subprocesso com os argumentos explícitos do chamador.
def run(args):
    # Delimita a operação que pode falhar; os handlers ou finally tratam recuperação/limpeza.
    try:
        return subprocess.run(args, text=True, capture_output=True, timeout=30)
    except (OSError, subprocess.TimeoutExpired):
        return None


# Chama systemctl no escopo de usuário ou sistema apropriado.
def ctl(scope, *args, admin=False):
    cmd = ["systemctl"] + (["--user"] if scope == "user" else [])
    if admin and scope == "system":
        cmd.insert(0, "sudo")
    return run(cmd + list(args))


# Consulta se uma unidade systemd está habilitada, sem iniciá-la.
def enabled(scope, unit):
    result = ctl(scope, "is-enabled", unit)
    return result.stdout.strip() if result else ""


# Resolve os diretórios XDG usados para examinar autostart.
def dirs():
    home = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    shared = [Path(d) for d in (os.environ.get("XDG_CONFIG_DIRS") or "/etc/xdg").split(":") if d and Path(d).is_absolute()]
    return home / "autostart", [d / "autostart" for d in shared]


# Resolve a área de estado privado por XDG_STATE_HOME ou pelo HOME.
def state_root():
    return Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "linux-hybrid-v2/startup"


# Lê os metadados de uma entrada desktop sem executar o comando Exec.
def entry(path):
    # Delimita a operação que pode falhar; os handlers ou finally tratam recuperação/limpeza.
    try:
        if path.stat().st_size > MAX_SIZE:
            return None
        parser = configparser.ConfigParser(interpolation=None, strict=False)
        parser.optionxform = str
        parser.read_string(path.read_text(encoding="utf-8"))
        return parser["Desktop Entry"]
    except (OSError, UnicodeError, configparser.Error, KeyError):
        return None


# Produz a lista de entradas XDG opcionais que devem ter início manual.
def app_plan():
    local, shared = dirs()
    seen = set()
    changes = []
    # Processa cada registro da coleção usando folder como elemento corrente.
    for folder in [local] + shared:
        # Processa cada registro da coleção usando path como elemento corrente.
        for path in sorted(folder.glob("*.desktop")):
            if path.name in seen:
                continue
            seen.add(path.name)
            # The explicit dock chosen by a visual profile is part of the
            # desktop. Leave its managed entry alone (including an old
            # disabled entry, which can be repaired explicitly).
            if path.name == "linux-hybrid-plank.desktop":
                continue
            data = entry(path)
            if data is None:
                continue
            ident = normalize(path.stem)
            name = normalize(data.get("Name", ""))
            if ident not in APPS and name not in APPS:
                continue
            if data.get("Hidden", "").lower() == "true" or data.get("X-GNOME-Autostart-enabled", "").lower() == "false":
                continue
            target = local / path.name
            # Confere presença e tipo do caminho antes de ler, gravar ou excluir o recurso.
            if target.is_symlink() or (target.exists() and not target.is_file()):
                print(f"Preservado arquivo especial: {path.name}")
                continue
            original = target.read_bytes() if target.exists() else None
            changes.append({"name": path.name, "original": base64.b64encode(original).decode() if original is not None else None})
    return changes


# Produz a lista de unidades opcionais que podem ser desabilitadas.
def unit_plan():
    return [{"scope": scope, "unit": unit} for scope, units in (("system", SYSTEM_UNITS), ("user", USER_UNITS))
            for unit in units if enabled(scope, unit) == "enabled"]


# Apresenta o plano de alterações antes de qualquer escrita.
def show(apps, units):
    print("Inicializacao manual: somente aplicativos e servicos opcionais conhecidos.")
    print("Preservados: dock gerenciada Cinnamon, CopyQ, Touchegg, desktop, rede, seguranca, atualizacoes e suporte a hardware.")
    # Processa cada registro da coleção usando app como elemento corrente.
    for app in apps:
        print("  Login manual:", app["name"])
    # Processa cada registro da coleção usando item como elemento corrente.
    for item in units:
        print("  Boot manual:", item["scope"], item["unit"])
    print("Containers com restart automatico podem deixar de iniciar no boot; dependencias ainda podem ativar servicos.")
    print("Nenhum processo sera parado agora.")


# Grava o conteúdo em arquivo temporário antes da substituição atômica.
def atomic_write(target, payload):
    # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
    # recurso.
    target.parent.mkdir(parents=True, exist_ok=True)
    # Reserva arquivo/diretório temporário exclusivo para escrita controlada.
    fd, tmp = tempfile.mkstemp(dir=target.parent)
    # Delimita a operação que pode falhar; os handlers ou finally tratam recuperação/limpeza.
    try:
        # Usa um gerenciador de contexto para liberar o arquivo/recurso mesmo se ocorrer uma
        # exceção.
        with os.fdopen(fd, "wb") as f:
            f.write(payload)
        # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
        # recurso.
        os.replace(tmp, target)
    finally:
        if os.path.exists(tmp):
            # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
            # recurso.
            os.unlink(tmp)


# Recupera os bytes originais de uma entrada registrada.
def original_bytes(item):
    return base64.b64decode(item["original"], validate=True) if item["original"] is not None else None


# Lê o estado atual do arquivo alvo, incluindo ausência/bytes conforme o formato esperado.
def current(target):
    # Confere presença e tipo do caminho antes de ler, gravar ou excluir o recurso.
    if target.is_symlink() or (target.exists() and not target.is_file()):
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise OSError("arquivo especial")
    return target.read_bytes() if target.exists() else None


# Persiste o backup em JSON para recuperação posterior.
def save(path, data):
    atomic_write(path, (json.dumps(data, indent=2) + "\n").encode())


# Valida os caminhos e dados de backup antes de restaurar uma entrada gerenciada.
def valid_app(item):
    name = item["name"]
    return isinstance(name, str) and Path(name).name == name and name.endswith(".desktop") and name not in (".desktop", "..desktop")


# Executa o plano depois de salvar o estado anterior; trata falhas de aplicação.
def apply(apps, units):
    if not apps and not units:
        print("Nenhuma alteracao necessaria.")
        return 0
    if any(item["scope"] == "system" for item in units):
        auth = subprocess.run(["sudo", "-v"])
        # Trata o retorno do subprocesso antes de confiar no resultado.
        if auth.returncode:
            print("Permissao administrativa indisponivel; nada alterado.")
            return 1
    root = state_root()
    # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
    # recurso.
    root.mkdir(parents=True, exist_ok=True)
    # Reserva arquivo/diretório temporário exclusivo para escrita controlada.
    backup = Path(tempfile.mkdtemp(prefix="boot-", dir=root)) / "backup.json"
    data = {"apps": [], "units": []}
    save(backup, data)
    print("Backup:", backup, flush=True)
    local, _ = dirs()
    failed = False
    # Processa cada registro da coleção usando item como elemento corrente.
    for item in apps:
        target = local / item["name"]
        # Delimita a operação que pode falhar; os handlers ou finally tratam recuperação/limpeza.
        try:
            if current(target) != original_bytes(item):
                # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
                raise OSError("estado mudou")
            data["apps"].append(item)
            save(backup, data)
            atomic_write(target, HIDDEN)
        except OSError:
            print("Nao alterado ou falha:", item["name"])
            failed = True
    # Processa cada registro da coleção usando item como elemento corrente.
    for item in units:
        scope, unit = item["scope"], item["unit"]
        if enabled(scope, unit) != "enabled":
            print("Estado mudou; preservado:", unit)
            continue
        data["units"].append(item)
        save(backup, data)
        response = ctl(scope, "disable", unit, admin=True)
        # Trata o retorno do subprocesso antes de confiar no resultado.
        if not response or response.returncode or enabled(scope, unit) == "enabled":
            print("Falha ao desabilitar:", scope, unit)
            failed = True
    print("Reverter: python3 scripts/lean-startup.py restore", backup)
    print("Reinicie quando conveniente; nenhum processo foi parado.")
    return int(failed)


# Recupera arquivos XDG e estados de habilitação registrados, recusando caminhos e alterações
# divergentes.
def restore(backup):
    # Only backups from this user's startup state; do not accept arbitrary unit names.
    if backup.is_symlink() or not backup.is_file() or backup.resolve().parent.parent != state_root().resolve() or backup.name != "backup.json":
        print("Backup invalido.")
        return 1
    # Decodifica o JSON em dados estruturados; a validação precede a restauração.
    data = json.loads(backup.read_text())
    apps, units = data["apps"], data["units"]
    if not all(valid_app(x) for x in apps) or not all(
        x["unit"] in (SYSTEM_UNITS if x["scope"] == "system" else USER_UNITS if x["scope"] == "user" else ()) for x in units
    ):
        print("Backup invalido.")
        return 1
    local, _ = dirs()
    failed = False
    # Processa cada registro da coleção usando item como elemento corrente.
    for item in apps:
        target = local / item["name"]
        # Delimita a operação que pode falhar; os handlers ou finally tratam recuperação/limpeza.
        try:
            old = original_bytes(item)
            actual = current(target)
            if actual == old:
                continue
            if actual != HIDDEN:
                # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
                raise OSError("estado mudou")
            if old is None:
                # Efetua a alteração específica prevista pelo plano; as validações anteriores
                # protegem o recurso.
                target.unlink()
            else:
                atomic_write(target, old)
        except OSError:
            print("Preservado por conflito:", item["name"])
            failed = True
    # Processa cada registro da coleção usando item como elemento corrente.
    for item in units:
        scope, unit = item["scope"], item["unit"]
        status = enabled(scope, unit)
        if status == "enabled":
            continue
        if status != "disabled":
            print("Preservado por estado diferente:", scope, unit, status)
            failed = True
            continue
        response = ctl(scope, "enable", unit, admin=True)
        # Trata o retorno do subprocesso antes de confiar no resultado.
        if not response or response.returncode:
            print("Falha ao restaurar:", scope, unit)
            failed = True
    print("Restauracao concluida." if not failed else "Restauracao parcial; revise os avisos.")
    return int(failed)


# Interpreta a ação solicitada, executa a rotina correspondente e mantém o contrato de códigos de
# saída.
def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("plan", "apply", "restore"))
    parser.add_argument("backup", nargs="?", type=Path)
    args = parser.parse_args()
    # Despacha a ação solicitada sem combinar operações incompatíveis.
    if (args.mode == "restore") != (args.backup is not None):
        parser.error("restore exige o caminho do backup; demais modos nao aceitam caminho")
    # Despacha a ação solicitada sem combinar operações incompatíveis.
    if args.mode != "plan" and os.geteuid() == 0:
        parser.error("execute como usuario normal, sem sudo no script")
    # Despacha a ação solicitada sem combinar operações incompatíveis.
    if args.mode == "restore":
        return restore(args.backup)
    apps, units = app_plan(), unit_plan()
    show(apps, units)
    return apply(apps, units) if args.mode == "apply" else 0


if __name__ == "__main__":
    # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
    raise SystemExit(main())
