#!/usr/bin/env bash
# Posiciona o painel nativo e organiza applets via GSettings; mantém IDs, favoritos e layouts com
# múltiplos painéis.
# Update only a single Cinnamon panel; preserve multi-monitor layouts.
# Ajusta posição, auto-ocultação e altura do painel conforme a política da dock.
cinnamon_panel_for_dock() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local mode="$1" compact="${2:-0}"
  # Executa o bloco Python incorporado; seus argumentos são passados pelo Bash, não interpolados
  # como código.
  python3 - "$mode" "$compact" <<'PY'
import ast, re, subprocess, sys
mode, compact = sys.argv[1:]
def get(key):
    raw = subprocess.check_output(["gsettings","get","org.cinnamon",key],text=True).strip()
    return ast.literal_eval(raw.removeprefix("@as "))
def put(key, value):
    subprocess.run(["gsettings","set","org.cinnamon",key,repr(value)],check=True)
panels = get("panels-enabled")
if len(panels) != 1:
    print("[AVISO] Layout com varios paineis preservado; ajuste visibilidade manualmente.")
    sys.exit(0)
match = re.fullmatch(r"(\d+):(\d+):(top|bottom|left|right)",panels[0])
if not match:
    raise SystemExit("Formato de painel Cinnamon desconhecido; nenhuma alteracao.")
pid, monitor, position = match.groups()
def update(key, value):
    existing = get(key)
    prefix = pid + ":"
    put(key, [x for x in existing if not x.startswith(prefix)] + [prefix+value])
if mode == "on":
    put("panels-enabled", [f"{pid}:{monitor}:top"])
    update("panels-autohide", "false")
    if compact == "1":
        update("panels-height","28")
        # Reposition existing calendar only; never remove applets or create duplicates.
        applets = get("enabled-applets")
        selected = [x for x in applets if x.startswith("panel"+pid+":") and ":calendar@cinnamon.org:" in x]
        if len(selected) == 1:
            old = selected[0]
            fields = old.split(":")
            if len(fields) == 5 and fields[1] != "center":
                occupied = [int(x.split(":")[2]) for x in applets if x.startswith("panel"+pid+":center:") and len(x.split(":")) == 5 and x.split(":")[2].isdigit()]
                fields[1], fields[2] = "center", str(max(occupied, default=-1)+1)
                put("enabled-applets", [":".join(fields) if x == old else x for x in applets])
else:
    # Preserve the panel and make it reachable before stopping the dock.
    update("panels-autohide","false")
    put("panels-enabled",[f"{pid}:{monitor}:bottom"])
print("[INFO] Painel Cinnamon:", "superior visivel" if mode == "on" else "inferior visivel")
PY
}

# Reference-inspired details; do not claim original LinuxScoop assets.
# Aplica os detalhes de layout específicos do Catppuccin sem recriar lançadores.
cinnamon_catppuccin_details() {
  local icon dir
  # Percorre os itens disponíveis, usando icon como o elemento corrente de cada iteração.
  for icon in Mint-Y-Purple Mint-Y-Dark-Purple Papirus-Dark; do
    # Percorre os itens disponíveis, usando dir como o elemento corrente de cada iteração.
    for dir in "$HOME/.icons" "${XDG_DATA_HOME:-$HOME/.local/share}/icons" /usr/share/icons; do
      # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
      if [[ -f "$dir/$icon/index.theme" ]]; then
        # Grava exclusivamente a chave GSettings selecionada, mantendo as demais chaves.
        gsettings set org.cinnamon.desktop.interface icon-theme "$icon"
        break 2
      fi
    done
  done
}

# Native Windows 11-inspired panel: preserve applet instance IDs/configuration.
# Organiza painel nativo inferior, applets e lista de janelas em layout centralizado.
cinnamon_windows11_panel() {
  # Executa o bloco Python incorporado; seus argumentos são passados pelo Bash, não interpolados
  # como código.
  python3 - <<'PY_WIN'
import ast, re, subprocess
schema = "org.cinnamon"
def get(key):
    return ast.literal_eval(subprocess.check_output(["gsettings","get",schema,key],text=True).strip().removeprefix("@as "))
def put(key,value):
    subprocess.run(["gsettings","set",schema,key,repr(value)],check=True)
panels=get("panels-enabled")
if len(panels)!=1:
    raise SystemExit("Windows 11: requer painel unico; layout multipainel preservado.")
m=re.fullmatch(r"(\d+):(\d+):(top|bottom|left|right)",panels[0])
if not m: raise SystemExit("Formato de painel desconhecido.")
pid,monitor,_=m.groups()
prefix="panel"+pid+":"
applets=get("enabled-applets")
own=[a.split(":") for a in applets if a.startswith(prefix)]
if any(len(a)!=5 or not a[2].isdigit() for a in own):
    raise SystemExit("Formato de applet desconhecido; nenhuma alteracao.")
menus=[a for a in own if a[3]=="menu@cinnamon.org"]
tasks=[a for a in own if a[3] in ("grouped-window-list@cinnamon.org","window-list@cinnamon.org")]
if len(menus)!=1 or len(tasks)!=1:
    raise SystemExit("Windows 11: requer menu e lista de janelas nativos unicos.")
center=menus+tasks
right=[a for a in own if a not in center and (a[1]=="right" or a[3]=="calendar@cinnamon.org")]
right.sort(key=lambda a:(a[3]=="calendar@cinnamon.org", int(a[2])))
left=[a for a in own if a not in center and a not in right]
new=[a for a in applets if not a.startswith(prefix)]
for zone,items in (("left",left),("center",center),("right",right)):
    for i,a in enumerate(items): new.append(":".join([a[0],zone,str(i),a[3],a[4]]))
put("panels-enabled",[f"{pid}:{monitor}:bottom"])
for key,value in (("panels-autohide","false"),("panels-height","48")):
    put(key,[a for a in get(key) if not a.startswith(pid+":")]+[pid+":"+value])
put("enabled-applets",new)
print("[INFO] Windows 11 Cinnamon: barra inferior, menu e tarefas centrais, bandeja direita.")
PY_WIN
}
