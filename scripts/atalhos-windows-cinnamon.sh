#!/usr/bin/env bash
# Configura atalhos estilo Windows no Cinnamon via GSettings, respeitando conflitos e fazendo backup
# do dconf.
# Windows-like shortcuts for Cinnamon; preserve unrelated shortcuts and back up dconf.
set -Eeuo pipefail
mode="${1:---dry-run}"
# Seleciona a implementação aplicável ao valor de "$mode"; os demais casos seguem os seus próprios
# caminhos.
case "$mode" in --dry-run|--apply|--verify) ;; *) echo "Uso: $0 --dry-run|--apply|--verify" >&2; exit 2;; esac
# Confere se a dependência/componente já existe antes de escolher a próxima ação.
if [[ "$mode" != --dry-run ]] && ! command -v dconf >/dev/null; then
  echo "[AVISO] dconf ausente: instale dconf-cli (ou dconf na sua distribuicao) para garantir o backup dos atalhos." >&2
  exit 1
fi
if [[ "$mode" == --apply ]]; then
  [[ "$EUID" != 0 && "${XDG_CURRENT_DESKTOP:-}" == *[Cc]innamon* && -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]] || { echo "Execute no terminal da sessao Cinnamon, sem sudo." >&2; exit 1; }
  # Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
  dir="${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2/shortcuts"
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir -p -m 700 "$dir"
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  backup="$(mktemp "$dir/cinnamon-XXXXXXXX.dconf")"
  # Exporta somente o namespace dconf indicado para preservar suas chaves.
  dconf dump /org/cinnamon/desktop/keybindings/ > "$backup"
  echo "Backup: $backup"
fi
clipboard_status=0
# Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
if [[ "$mode" != --dry-run && "${XDG_SESSION_TYPE:-}" == x11 ]]; then
  bash "$(dirname -- "${BASH_SOURCE[0]}")/configurar-copyq-cinnamon.sh" "$mode" || clipboard_status=1
fi
# Executa o bloco Python incorporado; seus argumentos são passados pelo Bash, não interpolados como
# código.
python3 - "$mode" "$clipboard_status" <<'PY'
import ast, os, shlex, shutil, subprocess, sys
mode = sys.argv[1]
apply = mode == "--apply"
base = "org.cinnamon.desktop.keybindings"
wm, media = base + ".wm", base + ".media-keys"
native = [
    (wm,"show-desktop","<Super>d"), (media,"home","<Super>e"),
    (media,"screensaver","<Super>l"), (wm,"panel-run-dialog","<Super>r"),
    (wm,"toggle-window-selection","<Super>Tab"),
    (wm,"push-tile-left","<Super>Left"), (wm,"push-tile-right","<Super>Right"),
    (wm,"maximize","<Super>Up"), (wm,"minimize","<Super>Down"),
    (wm,"switch-windows","<Alt>Tab"), (wm,"close","<Alt>F4"),
    (wm,"switch-to-workspace-left","<Control><Super>Left"),
    (wm,"switch-to-workspace-right","<Control><Super>Right"),
    (media,"terminal","<Control><Alt>t"),
]
# The native media-key daemon could have the expected binding without actually
# launching the capture selector. Use a dedicated custom command on Cinnamon.
# Existing Print/Shift+Print/Ctrl+Shift+Print bindings remain untouched.
monitors = ["gnome-system-monitor", "mate-system-monitor", "xfce4-taskmanager"]
monitor = next((app for app in monitors if shutil.which(app)), monitors[0])
apps = [("Linux Hybrid Settings","cinnamon-settings","<Super>i"),
        ("Linux Hybrid Screenshot","cinnamon-screenshot --area --clipboard","<Super><Shift>S"),
        ("Linux Hybrid Task Manager",monitor,"<Control><Shift>Escape")]
# Usar o popup da area de transferencia do CopyQ no X11, sem disputar
# atalhos com o Klipper do KDE ou forcar XWayland em outras sessoes.
if mode == "--dry-run" or (os.environ.get("XDG_SESSION_TYPE") == "x11" and sys.argv[2] == "0"):
    apps.append(("Linux Hybrid Clipboard History","copyq menu","<Super>v"))
def gs(*args):
    return subprocess.check_output(["gsettings",*args],text=True).strip()
def put(schema,key,value):
    subprocess.run(["gsettings","set",schema,key,repr(value)],check=True)
def read(schema,key):
    return ast.literal_eval(gs("get",schema,key).removeprefix("@as "))
def norm(a):
    import re
    mods = sorted(x.lower().replace("primary","control") for x in re.findall(r"<([^>]+)>",a))
    return tuple(mods), re.sub(r"<[^>]+>","",a).lower()
def append_binding(schema,key,shortcut,exact_key=False):
    vals=read(schema,key)
    if not has_binding(vals,shortcut,exact_key):
        # Cinnamon's custom accelerator requires uppercase S for Shift+S.
        # Replace the previous lowercase form, preserving all other chords.
        put(schema,key,[x for x in vals if x and norm(x)!=norm(shortcut)]+[shortcut])
if mode == "--dry-run":
    for s,k,a in native: print(a,"->",k)
    for n,c,a in apps: print(a,"->",c)
    sys.exit(0)
# Only these known defaults may be displaced; unrelated custom bindings are preserved.
replace = {(base,"looking-glass-keybinding","<Super>l"),
           (wm,"push-tile-up","<Super>Up"), (wm,"push-tile-down","<Super>Down")}
keys={}
for schema in (base,wm,media):
    for key in gs("list-keys",schema).splitlines():
        if key=="custom-list": continue
        try:
            val=read(schema,key)
            if isinstance(val,list) and all(isinstance(x,str) for x in val): keys[schema,key]=val
        except (ValueError,SyntaxError,subprocess.CalledProcessError): pass
custom_ids=read(base,"custom-list")
def custom_schema(i): return base+".custom-keybinding:/org/cinnamon/desktop/keybindings/custom-keybindings/"+i+"/"
for i in custom_ids:
    if "/" in i or not i: continue
    s=custom_schema(i)
    try: keys[s,"binding"]=read(s,"binding")
    except (ValueError,SyntaxError,subprocess.CalledProcessError): pass
def has_binding(vals,a,exact_key=False):
    return any(norm(v)==norm(a) and (not exact_key or v.rsplit(">",1)[-1]==a.rsplit(">",1)[-1]) for v in vals)
def conflicts_for(s,k,a):
    return [(cs,ck,v) for (cs,ck),vals in keys.items()
            if (cs,ck)!=(s,k) for v in vals if norm(v)==norm(a)]
def assign(s,k,a,allowed=(),fresh=False,exact_key=False):
    if (s,k) not in keys:
        print("[AVISO] Acao indisponivel:",k); return False
    conflicts=conflicts_for(s,k,a)
    if any(not any(cs==rs and ck==rk and norm(v)==norm(rv) for rs,rk,rv in (*replace,*allowed)) for cs,ck,v in conflicts):
        print("[AVISO] Atalho ocupado, preservado:",a); return False
    if gs("writable",s,k)!="true" or any(gs("writable",cs,ck)!="true" for cs,ck,v in conflicts):
        print("[AVISO] Atalho bloqueado:",a); return False
    for cs,ck,v in conflicts:
        keys[cs,ck]=[x for x in keys[cs,ck] if norm(x)!=norm(v)]
        put(cs,ck,keys[cs,ck])
    if fresh: put(s,k,[a])
    else: append_binding(s,k,a,exact_key)
    keys[s,k]=read(s,k)
    if not has_binding(keys[s,k],a,exact_key):
        print("[AVISO] Atalho nao persistiu:",a); return False
    print("[OK]",a,"->",k)
    return True
failures=int(sys.argv[2])
for s,k,a in native:
    if apply:
        ok=assign(s,k,a)
    else:
        ok=has_binding(keys.get((s,k),[]),a) and not conflicts_for(s,k,a)
        print("[OK]" if ok else "[AVISO]",a,"->",k)
    failures+=not ok

for label,command,a in apps:
    exact_key=label=="Linux Hybrid Screenshot"
    if not shutil.which(shlex.split(command)[0]):
        print("[AVISO] Aplicativo ausente:",command)
        failures+=1
        continue
    selected=None
    for i in custom_ids:
        if "/" in i or not i: continue
        s=custom_schema(i)
        # Reuse our exact entry; an already working user-defined equivalent
        # needs no duplicate, and we never alter another custom command.
        if read(s,"command")==command:
            if read(s,"name")==label or has_binding(keys.get((s,"binding"),[]),a):
                selected=i; break
    fresh=selected is None
    if not apply:
        ok=False
        if not fresh:
            s=custom_schema(selected)
            ok=has_binding(keys.get((s,"binding"),[]),a,exact_key) and not conflicts_for(s,"binding",a)
        print("[OK]" if ok else "[AVISO]",a,"->",command)
        failures+=not ok
        continue
    if fresh:
        selected=next("custom"+str(i) for i in range(len(custom_ids)+1) if "custom"+str(i) not in custom_ids)
    s=custom_schema(selected)
    if fresh:
        keys[s,"binding"]=[]
        if any(gs("writable",schema,key)!="true" for schema,key in
               ((s,"name"),(s,"command"),(base,"custom-list"))):
            print("[AVISO] Configuracao personalizada bloqueada:",a)
            failures+=1; continue
    # Move only our specific legacy screenshot binding to its explicit
    # launcher. Do not displace unrelated shortcuts assigned by users.
    allowed=((media,"area-screenshot-clip","<Super><Shift>s"),) if label=="Linux Hybrid Screenshot" else ()
    if assign(s,"binding",a,allowed=allowed,fresh=fresh,exact_key=exact_key):
        if fresh:
            put(s,"name",label); put(s,"command",command)
            custom_ids.append(selected); put(base,"custom-list",custom_ids)
    else:
        failures+=1

print("Confira atalhos em Configuracoes do Sistema > Teclado > Atalhos.")
sys.exit(1 if failures else 0)
PY
