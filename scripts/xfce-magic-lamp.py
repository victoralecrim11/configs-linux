#!/usr/bin/env python3
"""Configura exclusivamente o perfil Compiz/Mint; nao inicia nem mata o WM."""
import configparser
import json
import os
from pathlib import Path
import sys
import tempfile

from gi.repository import Gio, GLib

PROFILE = "mint"
BASE = f"/org/compiz/profiles/{PROFILE}/plugins/"
SCHEMAS = {
    "wm": ("com.linuxmint.desktop", None),
    "core": ("org.compiz.core", BASE + "core/"),
    "animation": ("org.compiz.animation", BASE + "animation/"),
}
WM_KEY = "xfce-window-manager"
EFFECT = "animation:Magic Lamp"
MATCH = "(type=Normal | Dialog | ModalDialog | Unknown)"
REQUIRED = {"core", "composite", "opengl", "decor", "move", "resize"}


def settings_for(group):
    name, path = SCHEMAS[group]
    schema = Gio.SettingsSchemaSource.get_default().lookup(name, True)
    if schema is None:
        raise RuntimeError(f"Schema indisponivel: {name}")
    return Gio.Settings.new_full(schema, None, path)


def state_path():
    return Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "linux-hybrid-v2" / "xfce-magic-lamp.json"


def check_profile():
    # Mint exporta COMPIZ_CONFIG_PROFILE=mint no Xsession. Nao mexer em
    # outros perfis/backends, inclusive um perfil personalizado do CCSM.
    if os.environ.get("COMPIZ_CONFIG_PROFILE") != PROFILE:
        raise RuntimeError("Perfil Compiz Mint nao confirmado (COMPIZ_CONFIG_PROFILE=mint); nenhuma alteracao.")
    config = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    file = config / "compiz-1/compizconfig/config"
    parser = configparser.ConfigParser(interpolation=None)
    if file.exists():
        parser.read(file)
        for section in ("general", "general_mint"):
            if parser.has_section(section):
                backend = parser.get(section, "backend", fallback="gsettings")
                profile = parser.get(section, "profile", fallback=PROFILE)
                if backend != "gsettings" or profile != PROFILE:
                    raise RuntimeError("Backend/perfil personalizado do Compiz; use CCSM manualmente.")


def variant(value_type, value):
    return GLib.Variant(value_type, value)


def plan(settings):
    core = settings["core"]
    if "active-plugins" not in core.props.settings_schema.list_keys():
        raise RuntimeError("Plugin core incompativel.")
    plugins = core.get_strv("active-plugins")
    if not REQUIRED.issubset(plugins) or "minimize" in plugins:
        raise RuntimeError("Perfil Compiz sem plugins essenciais ou com conflito de minimizacao; revise no CCSM.")
    changes = []
    if "animation" not in plugins:
        changes.append(("core", "active-plugins", variant("as", plugins + ["animation"])))
    for event in ("minimize", "unminimize"):
        for key, kind, value in (
            ("effects", "as", [EFFECT]),
            ("durations", "ai", [350]),
            ("matches", "as", [MATCH]),
            ("options", "as", [""]),
        ):
            changes.append(("animation", f"{event}-{key}", variant(kind, value)))
    changes.append(("wm", WM_KEY, variant("s", "compiz")))
    return changes


def validate(settings, changes):
    for group, key, value in changes:
        setting = settings[group]
        # List keys before get_value: GSettings aborts on unknown keys.
        if key not in setting.props.settings_schema.list_keys():
            raise RuntimeError(f"Chave indisponivel: {group}/{key}")
        if not setting.is_writable(key) or not setting.props.settings_schema.get_key(key).range_check(value):
            raise RuntimeError(f"Chave bloqueada ou valor incompativel: {group}/{key}")


def write_state(path, entries):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, name = tempfile.mkstemp(prefix=".xfce-magic-lamp-", dir=path.parent)
    try:
        with os.fdopen(fd, "w") as stream:
            json.dump(entries, stream, indent=2)
        # Preserve first snapshot, even on subsequent invocations.
        os.link(name, path)
    finally:
        os.unlink(name)


def restore(settings, entries):
    # Restore former WM selection first, before the animation settings.
    for item in reversed(entries):
        group, key = item["group"], item["key"]
        setting = settings[group]
        if item["old"] is None:
            setting.reset(key)
        else:
            if not setting.set_value(key, variant(item["type"], item["old"])):
                raise RuntimeError(f"Falha restaurando {group}/{key}")
    Gio.Settings.sync()
    for item in entries:
        value = settings[item["group"]].get_user_value(item["key"])
        if (None if value is None else value.unpack()) != item["old"]:
            raise RuntimeError(f"Restauracao nao confirmada: {item['key']}")


def enable(settings, path):
    if path.exists():
        entries = json.loads(path.read_text())
        if all(settings[i["group"]].get_value(i["key"]).unpack() == i["new"] for i in entries):
            print("Magic Lamp ja configurado; backup original preservado.")
            return
        raise RuntimeError("Ja existe um backup com configuracao divergente; use status ou off antes de reaplicar.")
    changes = plan(settings)
    validate(settings, changes)
    entries = []
    for group, key, value in changes:
        old = settings[group].get_user_value(key)
        entries.append({"group": group, "key": key, "type": value.get_type_string(),
                        "old": None if old is None else old.unpack(),
                        "previous_effective": settings[group].get_value(key).unpack(), "new": value.unpack()})
    write_state(path, entries)
    try:
        for group, key, value in changes:
            if not settings[group].set_value(key, value):
                raise RuntimeError(f"Falha ao configurar {group}/{key}")
        Gio.Settings.sync()
        for group, key, value in changes:
            if not settings[group].get_value(key).equal(value):
                raise RuntimeError(f"Configuracao nao confirmada: {group}/{key}")
    except Exception:
        restore(settings, entries)
        path.unlink()
        raise
    print(f"Magic Lamp configurado (minimizar/restaurar, 350 ms). Backup: {path}")
    print("Salve seu trabalho e faca logout/login para o Mint selecionar Compiz. Nenhum WM foi encerrado.")


def disable(settings, path):
    if not path.exists():
        print("Nenhum backup deste recurso; nada foi alterado.")
        return
    entries = json.loads(path.read_text())
    # Nao sobrescreve silenciosamente edicoes manuais posteriores.
    for item in entries:
        group, key = item["group"], item["key"]
        if key not in settings[group].props.settings_schema.list_keys():
            raise RuntimeError(f"Chave indisponivel: {group}/{key}")
        current = settings[group].get_value(key).unpack()
        if current not in (item["new"], item["previous_effective"]):
            raise RuntimeError(f"Configuracao editada depois da ativacao: {group}/{key}. Backup preservado em {path}.")
    restore(settings, entries)
    path.unlink()
    print("Configuracoes anteriores restauradas. Faca logout/login para trocar o WM, se necessario.")


def main():
    action = sys.argv[1]
    path = state_path()
    if action == "status":
        wm = settings_for("wm")
        print(f"Gerenciador selecionado no Mint: {wm.get_string(WM_KEY)}")
        print(f"Backup do Magic Lamp: {'presente' if path.exists() else 'ausente'}")
        if path.exists():
            settings = {group: settings_for(group) for group in SCHEMAS}
            entries = json.loads(path.read_text())
            configured = all(settings[i["group"]].get_value(i["key"]).unpack() == i["new"] for i in entries)
            print(f"Configuracao gerenciada: {'confirmada' if configured else 'divergente'}")
        return
    if action == "on":
        check_profile()
    elif not path.exists():
        print("Nenhum backup deste recurso; nada foi alterado.")
        return
    settings = {group: settings_for(group) for group in SCHEMAS}
    if action == "on":
        enable(settings, path)
    else:
        disable(settings, path)


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, OSError, ValueError, KeyError, GLib.Error) as exc:
        sys.exit(f"[ERRO] {exc}")
