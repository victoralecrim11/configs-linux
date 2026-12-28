#!/usr/bin/env python3
# Valida, extrai e ativa a extensão Magic Lamp do Cinnamon sem substituir extensões preexistentes.
"""Install/enable the Cinnamon Spices extension for the current user, not KWin."""
import ast
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess
import sys
import tempfile
import time
import zipfile

UUID = "CinnamonMagicLamp@klangman"
URL = "https://cinnamon-spices.linuxmint.com/files/extensions/CinnamonMagicLamp%40klangman.zip"
SCHEMA = "org.cinnamon"


# Executa o subprocesso com os argumentos explícitos do chamador.
def run(*args):
    return subprocess.check_output(args, text=True, timeout=10).strip()


# Lê uma lista de valores da extensão no Cinnamon.
def get_list(key):
    value = ast.literal_eval(run("gsettings", "get", SCHEMA, key).removeprefix("@as "))
    if not isinstance(value, list) or not all(isinstance(x, str) for x in value):
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise ValueError(f"Lista GSettings invalida: {key}")
    return value


# Escreve a lista atualizada sem eliminar extensões que não foram solicitadas.
def set_list(key, value):
    if run("gsettings", "writable", SCHEMA, key) != "true":
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise ValueError(f"Configuracao bloqueada: {key}")
    run("gsettings", "set", SCHEMA, key, repr(value))
    if get_list(key) != value:
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise ValueError(f"Configuracao nao persistiu: {key}")


# Confere metadados e identidade da extensão antes de ativá-la.
def validate_extension(path):
    # Decodifica o JSON em dados estruturados; a validação precede a restauração.
    meta = json.loads((path / "metadata.json").read_text(encoding="utf-8"))
    versioned = [child for child in path.iterdir()
                 if child.is_dir() and re.fullmatch(r"[1-9][0-9]*\.[0-9]+(?:\.[0-9]+)?", child.name)
                 and (child / "extension.js").is_file()]
    # Confere presença e tipo do caminho antes de ler, gravar ou excluir o recurso.
    if meta.get("uuid") != UUID or not ((path / "extension.js").is_file() or versioned):
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise ValueError("Extensao Magic Lamp incompleta ou UUID incorreto.")
    return path


# Extrai o ZIP em staging validando caminhos para evitar escrita fora do destino.
def extract_extension(archive, staging):
    """Accept flat or UUID-rooted Spices archives; reject traversal and links."""
    # Usa um gerenciador de contexto para liberar o arquivo/recurso mesmo se ocorrer uma exceção.
    with zipfile.ZipFile(archive) as z:
        members = z.infolist()
        if len(members) > 2000 or sum(x.file_size for x in members) > 32 * 1024 * 1024:
            # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
            raise ValueError("ZIP Magic Lamp excede o tamanho esperado.")
        # Processa cada registro da coleção usando item como elemento corrente.
        for item in members:
            path = PurePosixPath(item.filename)
            mode = item.external_attr >> 16
            if (path.is_absolute() or ".." in path.parts or "\\" in item.filename
                    or stat.S_ISLNK(mode)):
                # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
                raise ValueError("Caminho inseguro no ZIP Magic Lamp.")
        z.extractall(staging)
    candidate = staging / UUID if (staging / UUID).is_dir() else staging
    return validate_extension(candidate)


# Resolve o diretório da extensão no escopo do usuário.
def user_path():
    data = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share")
    return data / "cinnamon/extensions" / UUID


# Procura a extensão instalada antes de realizar download.
def find_extension():
    local = user_path()
    # Processa cada registro da coleção usando path como elemento corrente.
    for path in (local, Path("/usr/share/cinnamon/extensions") / UUID):
        # Confere presença e tipo do caminho antes de ler, gravar ou excluir o recurso.
        if path.exists() or path.is_symlink():
            return validate_extension(path)
    return None


# Baixa, valida e disponibiliza a extensão Magic Lamp no diretório apropriado.
def install_extension():
    existing = find_extension()
    if existing is not None:
        return existing
    dest = user_path()
    # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
    # recurso.
    dest.parent.mkdir(parents=True, exist_ok=True)
    # Usa um gerenciador de contexto para liberar o arquivo/recurso mesmo se ocorrer uma exceção.
    with tempfile.TemporaryDirectory(prefix=".magic-lamp-", dir=dest.parent) as tmp:
        tmp = Path(tmp)
        archive = tmp / "spice.zip"
        staging = tmp / "extract"
        # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
        # recurso.
        staging.mkdir()
        subprocess.run(["curl", "--fail", "--silent", "--show-error", "--location",
                        "--proto", "=https", "--proto-redir", "=https",
                        "--connect-timeout", "15", "--max-time", "90",
                        "--max-filesize", str(32 * 1024 * 1024), "--output", str(archive), URL],
                       check=True, timeout=100)
        candidate = extract_extension(archive, staging)
        # Keep an existing installation if another process installed it.
        if dest.exists() or dest.is_symlink():
            return validate_extension(dest)
        candidate.rename(dest)
    return dest


# Consulta o estado do aplicativo ou extensão na sessão.
def running():
    result = run("gdbus", "call", "--session", "--dest", "org.Cinnamon",
                 "--object-path", "/org/Cinnamon", "--method",
                 "org.Cinnamon.GetRunningXletUUIDs", "extension")
    result = result.replace("@as ", "")
    return UUID in ast.literal_eval(result)[0]


# Compara a configuração atual com o estado esperado.
def configured():
    if find_extension() is None or UUID not in get_list("enabled-extensions"):
        return False
    keys = run("gsettings", "list-keys", SCHEMA).splitlines()
    if "disabled-extensions" in keys and UUID in get_list("disabled-extensions"):
        return False
    return run("gsettings", "get", SCHEMA, "desktop-effects") == "true"


# Aplica apenas as chaves/recursos gerenciados pelo efeito, mantendo os valores anteriores.
def enable():
    version = re.search(r"(\d+)\.(\d+)\.(\d+)", run("cinnamon", "--version"))
    if version is None or tuple(map(int, version.groups())) < (5, 6, 8):
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise ValueError("Magic Lamp requer Cinnamon 5.6.8 ou superior.")
    install_extension()
    enabled = get_list("enabled-extensions")
    keys = run("gsettings", "list-keys", SCHEMA).splitlines()
    if "disabled-extensions" in keys:
        disabled = get_list("disabled-extensions")
        if UUID in disabled:
            set_list("disabled-extensions", [x for x in disabled if x != UUID])
    run("gsettings", "set", SCHEMA, "desktop-effects", "true")
    # Preserve other extensions and do not force incompatible xlet versions.
    if UUID not in enabled:
        set_list("enabled-extensions", enabled + [UUID])
    if not configured():
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise ValueError("Magic Lamp nao ficou configurado.")
    # Processa cada registro da coleção usando _ como elemento corrente.
    for _ in range(10):
        if running():
            print("[OK] Magic Lamp instalado, habilitado e carregado pelo Cinnamon.")
            return
        time.sleep(0.5)
    # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
    raise ValueError("Magic Lamp configurado, mas Cinnamon nao confirmou o carregamento. "
                     "Saia e entre na sessao e execute status; verifique conflitos em Extensoes.")


# Interpreta a ação solicitada, executa a rotina correspondente e mantém o contrato de códigos de
# saída.
def main():
    if len(sys.argv) != 2 or sys.argv[1] not in ("enable", "disable", "status"):
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise ValueError("Use cinnamon-magic-lamp.py enable|disable|status")
    if os.geteuid() == 0:
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise ValueError("Execute como usuario normal.")
    if sys.argv[1] == "enable":
        enable()
    elif sys.argv[1] == "disable":
        enabled = get_list("enabled-extensions")
        if UUID in enabled:
            set_list("enabled-extensions", [x for x in enabled if x != UUID])
    elif configured() and running():
        print("[OK] Magic Lamp instalado, habilitado e carregado.")
    else:
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise ValueError("Magic Lamp ausente, desabilitado ou nao carregado.")


if __name__ == "__main__":
    # Delimita a operação que pode falhar; os handlers ou finally tratam recuperação/limpeza.
    try:
        main()
    except (OSError, ValueError, SyntaxError, subprocess.SubprocessError, zipfile.BadZipFile) as exc:
        print(f"[ERRO] Magic Lamp: {exc}", file=sys.stderr)
        sys.exit(1)
