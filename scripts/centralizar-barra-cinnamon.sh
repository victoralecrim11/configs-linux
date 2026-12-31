#!/usr/bin/env bash
# Centraliza menu, atalhos e tarefas no painel nativo Cinnamon, sem trocar tema/dock.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/core.sh"
case "${1:---apply}" in
  --help|-h) printf '%s\n' 'Uso: bash scripts/centralizar-barra-cinnamon.sh [--dry-run|--apply|--status|--restore]'; exit 0 ;;
  --dry-run|--apply|--status|--restore) action="${1:---apply}" ;;
  *) die "Opcao invalida. Use --help." ;;
esac
(( $# <= 1 )) || die "Use apenas uma opcao."
[[ "$EUID" -ne 0 ]] || die "Execute como usuario normal, sem sudo."
cinnamon_session_ok || die "Abra um terminal na sessao Cinnamon X11."
require_cmd python3
require_cmd gsettings
python3 - "$action" <<'PY'
import ast
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

action = sys.argv[1]
schema = "org.cinnamon"
key = "enabled-applets"
state = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state")
backup = state / "linux-hybrid-v2" / "centralizar-barra-cinnamon.json"

def gs(*args):
    return subprocess.check_output(["gsettings", *args], text=True).strip()

def get(name):
    values = ast.literal_eval(gs("get", schema, name).removeprefix("@as "))
    if not isinstance(values, list) or not all(isinstance(v, str) for v in values):
        raise ValueError("Formato GSettings desconhecido.")
    return values

def put(values):
    # Grava somente a lista de applets; IDs e configuracoes individuais permanecem.
    subprocess.run(["gsettings", "set", schema, key, repr(values)], check=True)
    if get(key) != values:
        raise RuntimeError("GSettings nao confirmou a lista de applets.")

def layout(panels, current):
    if len(panels) != 1:
        raise ValueError("Layout multipainel preservado; selecione a zona central manualmente.")
    match = re.fullmatch(r"(\d+):\d+:(top|bottom)", panels[0])
    if not match:
        raise ValueError("Requer um painel horizontal Cinnamon.")
    prefix = "panel" + match[1] + ":"
    own = [a.split(":") for a in current if a.startswith(prefix)]
    if len(own) != len(current) or any(
        len(a) != 5 or a[1] not in ("left", "center", "right") or not a[2].isdigit() for a in own
    ):
        raise ValueError("Formato ou painel de applet desconhecido; nenhuma alteracao.")
    if len({a[4] for a in own}) != len(own):
        raise ValueError("IDs de applet duplicados; nenhuma alteracao.")
    menus = [a for a in own if a[3] == "menu@cinnamon.org"]
    tasks = [a for a in own if a[3] in ("grouped-window-list@cinnamon.org", "window-list@cinnamon.org")]
    launchers = [a for a in own if a[3] == "panel-launchers@cinnamon.org"]
    if len(menus) != 1 or len(tasks) != 1:
        raise ValueError("Requer menu e lista de janelas nativos unicos; applets atuais preservados.")
    # Mantem outros applets na zona original e a bandeja/relogio no lado direito.
    moves = menus + launchers + tasks
    new = []
    for zone in ("left", "center", "right"):
        peers = sorted((a for a in own if a[1] == zone and a not in moves),
                       key=lambda a: int(a[2]))
        if zone == "center":
            peers = moves + peers
        for i, a in enumerate(peers):
            new.append(":".join((a[0], zone, str(i), a[3], a[4])))
    return new

def store(data):
    # Snapshot atomico, privado e independente de temas e perfis.
    backup.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode="w", dir=backup.parent, delete=False) as f:
        tmp = Path(f.name)
        try:
            json.dump(data, f, indent=2)
            f.flush()
            os.fsync(f.fileno())
            os.replace(tmp, backup)
        finally:
            tmp.unlink(missing_ok=True)

def load():
    if backup.is_symlink():
        raise ValueError("Backup invalido (link simbolico).")
    data = json.loads(backup.read_text())
    if data.get("version") != 1 or any(
        not isinstance(data.get(k), list) or not all(isinstance(v, str) for v in data[k])
        for k in ("panels", "before", "after")
    ):
        raise ValueError("Backup invalido.")
    if layout(data["panels"], data["before"]) != data["after"]:
        raise ValueError("Backup inconsistente.")
    return data

try:
    panels, before = get("panels-enabled"), get(key)
    if action == "--status":
        print("\n".join(before))
        print("Backup:", backup if backup.is_file() else "ausente")
        sys.exit(0)
    if action == "--restore":
        data = load()
        if panels != data["panels"]:
            raise ValueError("Paineis foram alterados depois do backup; restaure manualmente.")
        if before == data["before"]:
            print("Layout original ja ativo.")
            sys.exit(0)
        if before != data["after"]:
            raise ValueError("Applets alterados apos centralizacao; restaure manualmente para nao perder mudancas.")
        after = data["before"]
    else:
        after = layout(panels, before)
        if action == "--dry-run":
            print("SIMULACAO (nenhuma alteracao):\n" + "\n".join(after))
            sys.exit(0)
        if before == after:
            print("Painel ja centralizado.")
            sys.exit(0)
        if backup.exists() or backup.is_symlink():
            old = load()
            if old["panels"] != panels or old["before"] != before:
                raise ValueError("Backup anterior nao corresponde ao painel atual; preserve-o e revise o layout.")
    if gs("writable", schema, key) != "true":
        raise ValueError("A chave de applets nao permite escrita.")
    if get("panels-enabled") != panels or get(key) != before:
        raise ValueError("Painel mudou durante a operacao; tente novamente.")
    if action != "--restore":
        store(dict(version=1, panels=panels, before=before, after=after))
    try:
        put(after)
    except (OSError, subprocess.SubprocessError, RuntimeError):
        try:
            put(before)
        except (OSError, subprocess.SubprocessError, RuntimeError):
            print("[AVISO] Restauracao automatica falhou; backup:", backup, file=sys.stderr)
        raise
    print("Painel atualizado. Backup:", backup)
except (OSError, ValueError, RuntimeError, SyntaxError, subprocess.SubprocessError) as e:
    print("[ERRO]", e, file=sys.stderr)
    sys.exit(1)
PY
