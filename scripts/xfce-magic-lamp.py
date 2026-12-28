#!/usr/bin/env python3
# Muda somente as chaves Gio do perfil Compiz Mint e a seleção do gerenciador de janelas, com
# backup.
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


# Resolve schema e caminho Gio de um grupo Compiz/Mint.
def settings_for(group):
    name, path = SCHEMAS[group]
    schema = Gio.SettingsSchemaSource.get_default().lookup(name, True)
    # Valida a chave/schema antes de consultar ou gravar uma configuração.
    if schema is None:
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise RuntimeError(f"Schema indisponivel: {name}")
    return Gio.Settings.new_full(schema, None, path)


# Retorna o arquivo de backup do Magic Lamp XFCE por XDG_STATE_HOME.
def state_path():
    return Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "linux-hybrid-v2" / "xfce-magic-lamp.json"


# Confirma o perfil mint e backend GSettings, recusando configurações Compiz personalizadas.
def check_profile():
    # Mint exporta COMPIZ_CONFIG_PROFILE=mint no Xsession. Nao mexer em
    # outros perfis/backends, inclusive um perfil personalizado do CCSM.
    if os.environ.get("COMPIZ_CONFIG_PROFILE") != PROFILE:
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise RuntimeError("Perfil Compiz Mint nao confirmado (COMPIZ_CONFIG_PROFILE=mint); nenhuma alteracao.")
    config = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    file = config / "compiz-1/compizconfig/config"
    parser = configparser.ConfigParser(interpolation=None)
    # Confere presença e tipo do caminho antes de ler, gravar ou excluir o recurso.
    if file.exists():
        parser.read(file)
        # Processa cada registro da coleção usando section como elemento corrente.
        for section in ("general", "general_mint"):
            if parser.has_section(section):
                backend = parser.get(section, "backend", fallback="gsettings")
                profile = parser.get(section, "profile", fallback=PROFILE)
                if backend != "gsettings" or profile != PROFILE:
                    # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
                    raise RuntimeError("Backend/perfil personalizado do Compiz; use CCSM manualmente.")


# Cria o valor GLib.Variant no tipo esperado pelo schema.
def variant(value_type, value):
    return GLib.Variant(value_type, value)


# Calcula as extensões, animações e seleção de WM necessárias, verificando plugins essenciais.
def plan(settings):
    core = settings["core"]
    # Valida a chave/schema antes de consultar ou gravar uma configuração.
    if "active-plugins" not in core.props.settings_schema.list_keys():
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise RuntimeError("Plugin core incompativel.")
    plugins = core.get_strv("active-plugins")
    if not REQUIRED.issubset(plugins) or "minimize" in plugins:
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise RuntimeError("Perfil Compiz sem plugins essenciais ou com conflito de minimizacao; revise no CCSM.")
    changes = []
    if "animation" not in plugins:
        changes.append(("core", "active-plugins", variant("as", plugins + ["animation"])))
    # Processa cada registro da coleção usando event como elemento corrente.
    for event in ("minimize", "unminimize"):
        # Processa cada registro da coleção usando key, kind, value como elemento corrente.
        for key, kind, value in (
            ("effects", "as", [EFFECT]),
            ("durations", "ai", [350]),
            ("matches", "as", [MATCH]),
            ("options", "as", [""]),
        ):
            changes.append(("animation", f"{event}-{key}", variant(kind, value)))
    changes.append(("wm", WM_KEY, variant("s", "compiz")))
    return changes


# Confere existência, tipo e possibilidade de escrita de cada chave antes de modificá-la.
def validate(settings, changes):
    # Processa cada registro da coleção usando group, key, value como elemento corrente.
    for group, key, value in changes:
        setting = settings[group]
        # List keys before get_value: GSettings aborts on unknown keys.
        if key not in setting.props.settings_schema.list_keys():
            # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
            raise RuntimeError(f"Chave indisponivel: {group}/{key}")
        # Valida a chave/schema antes de consultar ou gravar uma configuração.
        if not setting.is_writable(key) or not setting.props.settings_schema.get_key(key).range_check(value):
            # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
            raise RuntimeError(f"Chave bloqueada ou valor incompativel: {group}/{key}")


# Grava o snapshot original de forma exclusiva para não substituí-lo em nova ativação.
def write_state(path, entries):
    # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
    # recurso.
    path.parent.mkdir(parents=True, exist_ok=True)
    # Reserva arquivo/diretório temporário exclusivo para escrita controlada.
    fd, name = tempfile.mkstemp(prefix=".xfce-magic-lamp-", dir=path.parent)
    # Delimita a operação que pode falhar; os handlers ou finally tratam recuperação/limpeza.
    try:
        # Usa um gerenciador de contexto para liberar o arquivo/recurso mesmo se ocorrer uma
        # exceção.
        with os.fdopen(fd, "w") as stream:
            json.dump(entries, stream, indent=2)
        # Preserve first snapshot, even on subsequent invocations.
        os.link(name, path)
    finally:
        # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
        # recurso.
        os.unlink(name)


# Recupera valores Gio anteriores, inclusive chaves sem valor de usuário; verifica a restauração.
def restore(settings, entries):
    # Restore former WM selection first, before the animation settings.
    for item in reversed(entries):
        group, key = item["group"], item["key"]
        setting = settings[group]
        if item["old"] is None:
            # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
            # recurso.
            setting.reset(key)
        else:
            if not setting.set_value(key, variant(item["type"], item["old"])):
                # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
                raise RuntimeError(f"Falha restaurando {group}/{key}")
    # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
    # recurso.
    Gio.Settings.sync()
    # Processa cada registro da coleção usando item como elemento corrente.
    for item in entries:
        # Captura a preferência explícita do usuário, distinguindo valor ausente de padrão.
        value = settings[item["group"]].get_user_value(item["key"])
        if (None if value is None else value.unpack()) != item["old"]:
            # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
            raise RuntimeError(f"Restauracao nao confirmada: {item['key']}")


# Aplica apenas as chaves/recursos gerenciados pelo efeito, mantendo os valores anteriores.
def enable(settings, path):
    # Confere presença e tipo do caminho antes de ler, gravar ou excluir o recurso.
    if path.exists():
        # Decodifica o JSON em dados estruturados; a validação precede a restauração.
        entries = json.loads(path.read_text())
        # Verifica os dados de recuperação disponíveis antes de modificar o estado.
        if all(settings[i["group"]].get_value(i["key"]).unpack() == i["new"] for i in entries):
            print("Magic Lamp ja configurado; backup original preservado.")
            return
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise RuntimeError("Ja existe um backup com configuracao divergente; use status ou off antes de reaplicar.")
    changes = plan(settings)
    validate(settings, changes)
    entries = []
    # Processa cada registro da coleção usando group, key, value como elemento corrente.
    for group, key, value in changes:
        # Captura a preferência explícita do usuário, distinguindo valor ausente de padrão.
        old = settings[group].get_user_value(key)
        entries.append({"group": group, "key": key, "type": value.get_type_string(),
                        "old": None if old is None else old.unpack(),
                        "previous_effective": settings[group].get_value(key).unpack(), "new": value.unpack()})
    write_state(path, entries)
    # Delimita a operação que pode falhar; os handlers ou finally tratam recuperação/limpeza.
    try:
        # Processa cada registro da coleção usando group, key, value como elemento corrente.
        for group, key, value in changes:
            if not settings[group].set_value(key, value):
                # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
                raise RuntimeError(f"Falha ao configurar {group}/{key}")
        # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
        # recurso.
        Gio.Settings.sync()
        # Processa cada registro da coleção usando group, key, value como elemento corrente.
        for group, key, value in changes:
            if not settings[group].get_value(key).equal(value):
                # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
                raise RuntimeError(f"Configuracao nao confirmada: {group}/{key}")
    except Exception:
        restore(settings, entries)
        # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
        # recurso.
        path.unlink()
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise
    print(f"Magic Lamp configurado (minimizar/restaurar, 350 ms). Backup: {path}")
    print("Salve seu trabalho e faca logout/login para o Mint selecionar Compiz. Nenhum WM foi encerrado.")


# Valida o backup e detecta alterações posteriores antes de recuperar o gerenciador e animações
# originais.
def disable(settings, path):
    # Confere presença e tipo do caminho antes de ler, gravar ou excluir o recurso.
    if not path.exists():
        print("Nenhum backup deste recurso; nada foi alterado.")
        return
    # Decodifica o JSON em dados estruturados; a validação precede a restauração.
    entries = json.loads(path.read_text())
    # Nao sobrescreve silenciosamente edicoes manuais posteriores.
    for item in entries:
        group, key = item["group"], item["key"]
        # Valida a chave/schema antes de consultar ou gravar uma configuração.
        if key not in settings[group].props.settings_schema.list_keys():
            # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
            raise RuntimeError(f"Chave indisponivel: {group}/{key}")
        current = settings[group].get_value(key).unpack()
        if current not in (item["new"], item["previous_effective"]):
            # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
            raise RuntimeError(f"Configuracao editada depois da ativacao: {group}/{key}. Backup preservado em {path}.")
    restore(settings, entries)
    # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
    # recurso.
    path.unlink()
    print("Configuracoes anteriores restauradas. Faca logout/login para trocar o WM, se necessario.")


# Interpreta a ação solicitada, executa a rotina correspondente e mantém o contrato de códigos de
# saída.
def main():
    action = sys.argv[1]
    path = state_path()
    # Despacha a ação solicitada sem combinar operações incompatíveis.
    if action == "status":
        wm = settings_for("wm")
        print(f"Gerenciador selecionado no Mint: {wm.get_string(WM_KEY)}")
        print(f"Backup do Magic Lamp: {'presente' if path.exists() else 'ausente'}")
        # Confere presença e tipo do caminho antes de ler, gravar ou excluir o recurso.
        if path.exists():
            settings = {group: settings_for(group) for group in SCHEMAS}
            # Decodifica o JSON em dados estruturados; a validação precede a restauração.
            entries = json.loads(path.read_text())
            configured = all(settings[i["group"]].get_value(i["key"]).unpack() == i["new"] for i in entries)
            print(f"Configuracao gerenciada: {'confirmada' if configured else 'divergente'}")
        return
    # Despacha a ação solicitada sem combinar operações incompatíveis.
    if action == "on":
        check_profile()
    # Confere presença e tipo do caminho antes de ler, gravar ou excluir o recurso.
    elif not path.exists():
        print("Nenhum backup deste recurso; nada foi alterado.")
        return
    settings = {group: settings_for(group) for group in SCHEMAS}
    # Despacha a ação solicitada sem combinar operações incompatíveis.
    if action == "on":
        enable(settings, path)
    else:
        disable(settings, path)


if __name__ == "__main__":
    # Delimita a operação que pode falhar; os handlers ou finally tratam recuperação/limpeza.
    try:
        main()
    except (RuntimeError, OSError, ValueError, KeyError, GLib.Error) as exc:
        sys.exit(f"[ERRO] {exc}")
