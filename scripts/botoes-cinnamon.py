#!/usr/bin/env python3
# Planeja e corrige controles de janela, tema escuro e contraste GTK, com verificação, backup e
# reversão direcionada.
"""Synchronize Cinnamon and GTK titlebar controls without replacing themes."""
import argparse
import base64
import json
import os
from pathlib import Path
import re
import stat
import tempfile
from gi.repository import Gio, GLib

WM = "org.cinnamon.desktop.wm.preferences"
GNOME = "org.gnome.desktop.wm.preferences"
XSETTINGS = "org.cinnamon.settings-daemon.plugins.xsettings"
OVERRIDE = "Gtk/DecorationLayout"
LAYOUT = ":minimize,maximize,close"
GTK_LAYOUT = "menu:minimize,maximize,close"
START = "/* configs-linux: gtk4-close-contrast begin */"
END = "/* configs-linux: gtk4-close-contrast end */"
# Mint-Y libadwaita normally uses a white close glyph over an accent color.
# Use an explicit contrasting background in LMDE 7 if that color is missing.
# This neither creates controls the application intentionally omits nor changes
# other buttons, widgets, icon themes, scaling or GTK theme selection.
CSS = f"""{START}
windowcontrols > button.close {{
  opacity: 1;
}}
windowcontrols > button.close > image,
windowcontrols > button.close:hover > image,
windowcontrols > button.close:active > image,
windowcontrols > button.close:backdrop > image {{
  color: #ffffff;
  background-color: #356a9c;
  border-radius: 100%;
  opacity: 1;
}}
{END}"""
CIN_IFACE = "org.cinnamon.desktop.interface"
GNOME_IFACE = "org.gnome.desktop.interface"
CIN_THEME = "org.cinnamon.theme"
XAPP_PORTAL = "org.x.apps.portal"
ALLOWED_SETTINGS = {(WM, "button-layout"), (GNOME, "button-layout"), (XSETTINGS, "overrides"),
                    (CIN_IFACE, "gtk-theme"), (GNOME_IFACE, "gtk-theme"), (CIN_THEME, "name"),
                    (WM, "theme"), (CIN_IFACE, "color-scheme"), (GNOME_IFACE, "color-scheme"),
                    (XAPP_PORTAL, "color-scheme")}
ALLOWED_FILES = {"gtk-3.0/settings.ini", "gtk-4.0/settings.ini", "gtk-4.0/gtk.css"}


# Resolve a área de estado privado por XDG_STATE_HOME ou pelo HOME.
def state_root():
    return Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "linux-hybrid-v2/window-buttons"


# Resolve a pasta de configuração XDG do usuário.
def config_root():
    return Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")


# Localiza a configuração Gio/GSettings necessária para consultar ou alterar chaves específicas.
def settings(schema, key):
    source = Gio.SettingsSchemaSource.get_default()
    found = source.lookup(schema, True) if source else None
    if found is None or not found.has_key(key):
        return None
    return Gio.Settings.new_full(found, None, None)


# Converte um valor Gio na representação textual usada para registrar/comparar a configuração.
def variant_text(v):
    return v.print_(True) if v is not None else None


# Enumera os diretórios de temas do usuário e do sistema.
def theme_dirs():
    return [Path.home() / ".themes", Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "themes"] + [
        Path(d) / "themes" for d in (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":") if d
    ]


# Verifica se o nome referencia uma variante escura conhecida.
def dark_named(name):
    value = name.lower()
    return "light" not in value and any(marker in value for marker in ("dark", "mocha", "sweet", "dracula", "nordic"))


# Confere a presença do componente de tema exigido.
def theme_exists(name, component):
    if not name or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9.+_-]*", name):
        return False
    return any((directory / name / component).is_file() for directory in theme_dirs())


# Seleciona uma variante escura compatível que esteja realmente disponível.
def dark_theme(name, component):
    # Preserve the accent on Mint-Y and any already-installed dark variant.
    candidates = []
    if dark_named(name):
        candidates.append(name)
    if name.startswith("Mint-Y") and not name.startswith("Mint-Y-Dark"):
        candidates.append(name.replace("Mint-Y", "Mint-Y-Dark", 1))
    candidates.extend([name + "-Dark", name + "-dark", "Mint-Y-Dark", "Mint-Y-Dark-Blue", "Adwaita-dark"])
    # Processa cada registro da coleção usando candidate como elemento corrente.
    for candidate in candidates:
        if dark_named(candidate) and theme_exists(candidate, component):
            return candidate
    # Adwaita-dark is shipped by GTK as its built-in dark variant.
    return "Adwaita-dark" if component == "gtk-3.0/gtk.css" else None


# Planeja a adoção de tema escuro preservando preferências já compatíveis.
def dark_plan():
    plan = []
    # Inclui a chave GSettings no plano apenas quando o schema existe e o valor precisa mudar.
    def add(schema, key, value):
        if value is None:
            return
        s = settings(schema, key)
        if s is not None and s.get_string(key) != value:
            plan.append((schema, key, s, GLib.Variant("s", value)))
    gtk = settings(CIN_IFACE, "gtk-theme")
    if gtk is None:
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise RuntimeError("Schema de tema Cinnamon indisponivel.")
    chosen = dark_theme(gtk.get_string("gtk-theme"), "gtk-3.0/gtk.css")
    add(CIN_IFACE, "gtk-theme", chosen)
    add(GNOME_IFACE, "gtk-theme", chosen)
    shell = settings(CIN_THEME, "name")
    if shell is not None:
        selected = dark_theme(shell.get_string("name"), "cinnamon/cinnamon.css")
        if selected is None:
            print("Tema escuro Cinnamon nao encontrado; tema do shell preservado, GTK em modo escuro.")
        add(CIN_THEME, "name", selected)
    wm = settings(WM, "theme")
    if wm is not None:
        selected = dark_theme(wm.get_string("theme"), "metacity-1/metacity-theme-3.xml") or dark_theme(
            wm.get_string("theme"), "metacity-1/metacity-theme-1.xml")
        add(WM, "theme", selected)
    # Processa cada registro da coleção usando schema como elemento corrente.
    for schema in (CIN_IFACE, GNOME_IFACE, XAPP_PORTAL):
        s = settings(schema, "color-scheme")
        # Valida a chave/schema antes de consultar ou gravar uma configuração.
        if s is not None and s.get_value("color-scheme").get_type_string() == "s" and s.get_property("settings-schema").get_key("color-scheme").range_check(GLib.Variant("s", "prefer-dark")):
            add(schema, "color-scheme", "prefer-dark")
    return plan


# Monta as alterações específicas de GSettings antes da escrita.
def setting_plan(dark=False):
    plan = []
    # Processa cada registro da coleção usando schema como elemento corrente.
    for schema in (WM, GNOME):
        key = "button-layout"
        s = settings(schema, key)
        if s is None:
            # Valida a chave/schema antes de consultar ou gravar uma configuração.
            if schema == WM:
                # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
                raise RuntimeError("Schema Cinnamon indisponivel.")
            print(f"Opcional indisponivel: {schema}")
            continue
        value = GLib.Variant("s", LAYOUT)
        if not s.get_value(key).equal(value):
            plan.append((schema, key, s, value))
    key = "overrides"
    s = settings(XSETTINGS, key)
    if s is not None:
        value = s.get_value(key)
        # Remove *only* the old layout override so the Cinnamon preference
        # propagates dynamically; never replace the complete dictionary.
        d = GLib.VariantDict.new(value)
        if d.remove(OVERRIDE):
            plan.append((XSETTINGS, key, s, d.end()))
    return plan + (dark_plan() if dark else [])


# Corrige as chaves gerenciadas do arquivo INI sem reescrever opções não relacionadas.
def correct_ini(text, dark=None):
    """Change existing settings only; keep comments, section order and other keys."""
    in_settings = False
    output = []
    # Processa cada registro da coleção usando line como elemento corrente.
    for line in text.splitlines(keepends=True):
        header = re.match(r"^\s*\[([^]]+)\]\s*(?:\r?\n)?$", line)
        if header:
            in_settings = header.group(1) == "Settings"
        if in_settings:
            old = re.match(r"^(\s*gtk-decoration-layout\s*=\s*)([^\r\n]*)(\r?\n)?$", line)
            if old and old.group(2).strip() != GTK_LAYOUT:
                line = old.group(1) + GTK_LAYOUT + (old.group(3) or "")
            if dark:
                theme_key = re.match(r"^(\s*gtk-theme-name\s*=\s*)([^\r\n]*)(\r?\n)?$", line)
                if theme_key and theme_key.group(2).strip() != dark:
                    line = theme_key.group(1) + dark + (theme_key.group(3) or "")
                dark_key = re.match(r"^(\s*gtk-application-prefer-dark-theme\s*=\s*)([^\r\n]*)(\r?\n)?$", line)
                if dark_key:
                    line = dark_key.group(1) + "1" + (dark_key.group(3) or "")
        output.append(line)
    return "".join(output)


# Ajusta apenas as regras CSS gerenciadas necessárias ao contraste dos controles.
def correct_css(text):
    if START in text or END in text:
        if text.count(START) != 1 or text.count(END) != 1 or text.index(START) > text.index(END):
            # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
            raise RuntimeError("Marcadores CSS divergentes; arquivo preservado.")
        before, rest = text.split(START, 1)
        _, after = rest.split(END, 1)
        return before + CSS + after
    return text + ("\n" if text and not text.endswith("\n") else "") + CSS + "\n"


# Codifica bytes de backup em Base64 para guardar em JSON.
def enc(b):
    return base64.b64encode(b).decode("ascii") if b is not None else None


# Decodifica os bytes originais recuperados do backup JSON.
def dec(s):
    return base64.b64decode(s, validate=True) if s is not None else None


# Lê o estado atual do arquivo alvo, incluindo ausência/bytes conforme o formato esperado.
def current(path):
    # Do not follow symlinked GTK configurations (often managed by themes).
    if path.is_symlink() or path.parent.is_symlink() or (path.exists() and not path.is_file()):
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise RuntimeError(f"Arquivo/pasta especial preservado: {path}")
    # Confere presença e tipo do caminho antes de ler, gravar ou excluir o recurso.
    if path.exists():
        if path.stat().st_size > 2 * 1024 * 1024:
            # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
            raise RuntimeError(f"Arquivo muito grande preservado: {path}")
        return path.read_bytes(), stat.S_IMODE(path.stat().st_mode)
    return None, 0o600


# Calcula as alterações de arquivo necessárias antes de gravar.
def file_plan(contrast, dark=False):
    changes = []
    skipped = False
    gtk = settings(CIN_IFACE, "gtk-theme") if dark else None
    chosen = dark_theme(gtk.get_string("gtk-theme"), "gtk-3.0/gtk.css") if gtk else None
    names = ["gtk-3.0/settings.ini", "gtk-4.0/settings.ini"]
    if contrast:
        names.append("gtk-4.0/gtk.css")
    # Processa cada registro da coleção usando name como elemento corrente.
    for name in names:
        path = config_root() / name
        # Delimita a operação que pode falhar; os handlers ou finally tratam recuperação/limpeza.
        try:
            old, mode = current(path)
        except (RuntimeError, OSError) as exc:
            print(f"AVISO: {exc}")
            skipped = True
            continue
        if old is None and name.endswith("settings.ini"):
            # GTK already defaults to the appropriate layout; don't create a
            # persistent override where none existed.
            continue
        text = old.decode("utf-8") if old is not None else ""
        result = (correct_css(text) if name.endswith("gtk.css") else correct_ini(text, chosen)).encode()
        if result != old:
            changes.append({"name": name, "before": enc(old), "after": enc(result), "mode": mode})
    return changes, skipped


# Grava arquivo temporário e substitui o destino de forma atômica.
def atomic(path, data, mode=0o600):
    # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
    # recurso.
    path.parent.mkdir(parents=True, exist_ok=True)
    # Reserva arquivo/diretório temporário exclusivo para escrita controlada.
    fd, temp = tempfile.mkstemp(dir=path.parent)
    # Delimita a operação que pode falhar; os handlers ou finally tratam recuperação/limpeza.
    try:
        # Usa um gerenciador de contexto para liberar o arquivo/recurso mesmo se ocorrer uma
        # exceção.
        with os.fdopen(fd, "wb") as file:
            file.write(data)
            os.fchmod(file.fileno(), mode)
        # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
        # recurso.
        os.replace(temp, path)
    finally:
        if os.path.exists(temp):
            # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
            # recurso.
            os.unlink(temp)


# Executa o plano depois de salvar o estado anterior; trata falhas de aplicação.
def apply(plan, files):
    if not plan and not files:
        print("Botoes ja configurados; nenhuma alteracao.")
        return 0
    # Processa cada registro da coleção usando schema, key, s, _ como elemento corrente.
    for schema, key, s, _ in plan:
        # Valida a chave/schema antes de consultar ou gravar uma configuração.
        if not s.is_writable(key):
            # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
            raise RuntimeError(f"Configuracao bloqueada: {schema}.{key}")
    # Captura a preferência explícita do usuário, distinguindo valor ausente de padrão.
    data = {"settings": [
        {"schema": schema, "key": key, "before": variant_text(s.get_user_value(key)),
         "prior_effective": variant_text(s.get_value(key)), "after": variant_text(value)}
        for schema, key, s, value in plan], "files": files}
    root = state_root()
    # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
    # recurso.
    root.mkdir(parents=True, exist_ok=True)
    # Reserva arquivo/diretório temporário exclusivo para escrita controlada.
    backup = Path(tempfile.mkdtemp(prefix="buttons-", dir=root)) / "backup.json"
    atomic(backup, json.dumps(data, indent=2).encode())
    print(f"Backup: {backup}", flush=True)
    # Processa cada registro da coleção usando (schema, key, s, value), item como elemento corrente.
    for (schema, key, s, value), item in zip(plan, data["settings"]):
        if variant_text(s.get_value(key)) != item["prior_effective"] or not s.set_value(key, value):
            # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
            raise RuntimeError(f"Estado mudou ou falha ao aplicar: {schema}.{key}; use o backup.")
    # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
    # recurso.
    Gio.Settings.sync()
    # Processa cada registro da coleção usando schema, key, s, value como elemento corrente.
    for schema, key, s, value in plan:
        if not s.get_value(key).equal(value):
            # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
            raise RuntimeError(f"Valor nao confirmado: {schema}.{key}; use o backup.")
    # Processa cada registro da coleção usando item como elemento corrente.
    for item in files:
        path = config_root() / item["name"]
        if current(path)[0] != dec(item["before"]):
            # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
            raise RuntimeError(f"Arquivo mudou: {path}; use o backup.")
        atomic(path, dec(item["after"]), item["mode"])
    print("Configuracao aplicada. Feche e reabra o aplicativo para testar.")
    return 0


# Recupera as chaves e arquivos registrados no backup de botões/GTK.
def restore(backup):
    # Confere presença e tipo do caminho antes de ler, gravar ou excluir o recurso.
    if backup.is_symlink() or backup.name != "backup.json" or backup.resolve().parent.parent != state_root().resolve():
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise RuntimeError("Backup fora do diretorio de estado.")
    # Decodifica o JSON em dados estruturados; a validação precede a restauração.
    data = json.loads(backup.read_text())
    # Valida a chave/schema antes de consultar ou gravar uma configuração.
    if any((i["schema"], i["key"]) not in ALLOWED_SETTINGS for i in data["settings"]) or any(
        i["name"] not in ALLOWED_FILES for i in data["files"]
    ):
        # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
        raise RuntimeError("Backup invalido.")
    failed = False
    # Processa cada registro da coleção usando item como elemento corrente.
    for item in data["settings"]:
        s = settings(item["schema"], item["key"])
        key = item["key"]
        # Valida a chave/schema antes de consultar ou gravar uma configuração.
        if s is None or not s.is_writable(key):
            failed = True
            print(f"Indisponivel: {item['schema']}.{key}")
            continue
        before = item["before"]
        if variant_text(s.get_user_value(key)) == before:
            continue
        if variant_text(s.get_value(key)) != item["after"]:
            failed = True
            print(f"Preservado por conflito: {item['schema']}.{key}")
            continue
        if before is None:
            # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
            # recurso.
            s.reset(key)
        elif not s.set_value(key, GLib.Variant.parse(s.get_value(key).get_type(), before, None, None)):
            failed = True
    # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
    # recurso.
    Gio.Settings.sync()
    # Processa cada registro da coleção usando item como elemento corrente.
    for item in data["files"]:
        path = config_root() / item["name"]
        old, _ = current(path)
        if old == dec(item["before"]):
            continue
        if old != dec(item["after"]):
            print(f"Preservado por conflito: {path}")
            failed = True
            continue
        if item["before"] is None:
            # Efetua a alteração específica prevista pelo plano; as validações anteriores protegem o
            # recurso.
            path.unlink()
        else:
            atomic(path, dec(item["before"]), item["mode"] & 0o777)
    print("Restauracao parcial." if failed else "Restauracao concluida.")
    return int(failed)


# Interpreta a ação solicitada, executa a rotina correspondente e mantém o contrato de códigos de
# saída.
def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode", choices=("plan", "apply", "verify", "restore"))
    p.add_argument("backup", nargs="?", type=Path)
    p.add_argument("--gtk4-contrast", action="store_true")
    p.add_argument("--dark", action="store_true")
    args = p.parse_args()
    # Despacha a ação solicitada sem combinar operações incompatíveis.
    if (args.mode == "restore") != (args.backup is not None):
        p.error("restore exige o caminho do backup")
    # Despacha a ação solicitada sem combinar operações incompatíveis.
    if args.mode in ("apply", "restore") and os.geteuid() == 0:
        p.error("execute como usuario normal")
    # Delimita a operação que pode falhar; os handlers ou finally tratam recuperação/limpeza.
    try:
        # Despacha a ação solicitada sem combinar operações incompatíveis.
        if args.mode == "restore":
            return restore(args.backup)
        plan = setting_plan(args.dark)
        files, skipped = file_plan(args.gtk4_contrast, args.dark)
        # Processa cada registro da coleção usando schema, key, _, _ como elemento corrente.
        for schema, key, _, _ in plan:
            print(f"Ajustar: {schema}.{key}")
        # Processa cada registro da coleção usando item como elemento corrente.
        for item in files:
            print(f"Ajustar: {item['name']}")
        # Despacha a ação solicitada sem combinar operações incompatíveis.
        if args.mode == "apply":
            return max(apply(plan, files), int(skipped))
        # Despacha a ação solicitada sem combinar operações incompatíveis.
        if args.mode == "verify":
            print("Configuracao pendente." if plan or files or skipped else "Configuracao dos botoes e tema OK.")
            return int(bool(plan or files or skipped))
        print("Simulacao: nenhuma alteracao.")
        return 0
    except (RuntimeError, OSError, UnicodeError, GLib.Error, ValueError, KeyError) as exc:
        print(f"Falha: {exc}")
        return 1


if __name__ == "__main__":
    # Sinaliza falha explícita ao chamador para interromper a etapa com contexto.
    raise SystemExit(main())
