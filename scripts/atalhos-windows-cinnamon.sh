#!/usr/bin/env bash
# Windows-like shortcuts for Cinnamon; preserve unrelated shortcuts and back up dconf.
set -Eeuo pipefail
mode="${1:---dry-run}"
case "$mode" in --dry-run|--apply) ;; *) echo "Uso: $0 --dry-run|--apply" >&2; exit 2;; esac
if [[ "$mode" == --apply ]]; then
  [[ "$EUID" != 0 && "${XDG_CURRENT_DESKTOP:-}" == *[Cc]innamon* && -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]] || { echo "Execute no terminal da sessao Cinnamon, sem sudo." >&2; exit 1; }
  command -v dconf >/dev/null
  dir="${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2/shortcuts"
  mkdir -p -m 700 "$dir"
  backup="$(mktemp "$dir/cinnamon-XXXXXXXX.dconf")"
  dconf dump /org/cinnamon/desktop/keybindings/ > "$backup"
  echo "Backup: $backup"
fi
python3 - "$mode" <<'PY'
import ast, shutil, subprocess, sys
apply = sys.argv[1] == "--apply"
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
    (media,"area-screenshot-clip","<Super><Shift>s"),
    (media,"terminal","<Control><Alt>t"),
]
apps = [("Linux Hybrid Settings","cinnamon-settings","<Super>i"),
        ("Linux Hybrid Task Manager","gnome-system-monitor","<Control><Shift>Escape")]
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
def append_binding(schema,key,shortcut):
    vals=read(schema,key)
    if not any(norm(x)==norm(shortcut) for x in vals):
        put(schema,key,[x for x in vals if x]+[shortcut])
if not apply:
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
def assign(s,k,a):
    if (s,k) not in keys:
        print("[AVISO] Acao indisponivel:",k); return False
    conflicts=[]
    for (cs,ck),vals in keys.items():
        if (cs,ck)==(s,k): continue
        for v in vals:
            if norm(v)==norm(a): conflicts.append((cs,ck,v))
    if any(not any(cs==rs and ck==rk and norm(v)==norm(rv) for rs,rk,rv in replace) for cs,ck,v in conflicts):
        print("[AVISO] Atalho ocupado, preservado:",a); return False
    if gs("writable",s,k)!="true" or any(gs("writable",cs,ck)!="true" for cs,ck,v in conflicts):
        print("[AVISO] Atalho bloqueado:",a); return False
    for cs,ck,v in conflicts:
        keys[cs,ck]=[x for x in keys[cs,ck] if norm(x)!=norm(v)]
        put(cs,ck,keys[cs,ck])
    append_binding(s,k,a)
    keys[s,k]=read(s,k)
    print("[OK]",a,"->",k)
    return True
for s,k,a in native: assign(s,k,a)
for idx,(label,command,a) in enumerate(apps):
    if not shutil.which(command):
        print("[AVISO] Aplicativo ausente:",command); continue
    # Use an unused custom number, or reuse our exact named entry.
    selected=None
    for i in custom_ids:
        if "/" in i or not i: continue
        s=custom_schema(i)
        if read(s,"name")==label and read(s,"command")==command: selected=i; break
    fresh=selected is None
    if fresh:
        selected=next("custom"+str(i) for i in range(len(custom_ids)+1) if "custom"+str(i) not in custom_ids)
    s=custom_schema(selected)
    if fresh: keys[s,"binding"]=[]
    if assign(s,"binding",a):
        if fresh:
            put(s,"name",label); put(s,"command",command)
            custom_ids.append(selected); put(base,"custom-list",custom_ids)
print("Confira atalhos em Configuracoes do Sistema > Teclado > Atalhos.")
PY
