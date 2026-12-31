#!/usr/bin/env bash
# Navegadores opcionais via Flathub; nenhum feed APT/RPM ou AUR e adicionado.
# Mantem navegadores nativos, perfis de usuario e navegador padrao intactos.
browser_plan() {
  (( ${WITH_CHROME:-0} )) && info "Opcional: Google Chrome (com.google.Chrome, Flathub comunitario)." || true
  (( ${WITH_EDGE:-0} )) && info "Opcional: Microsoft Edge (com.microsoft.Edge, Flathub comunitario)." || true
  (( ${WITH_FIREFOX:-0} )) && info "Opcional: Mozilla Firefox (org.mozilla.firefox, Flathub verificado)." || true
  if (( ${WITH_CHROME:-0} || ${WITH_EDGE:-0} || ${WITH_FIREFOX:-0} )); then
    info "Navegadores: somente Flatpak; sem fallback nativo. Remoto existente preservado; perfis e navegador padrao nao alterados."
    info "Automacao externa (incluindo Video Downloader Studio): perfis Flatpak ficam em ~/.var/app; compatibilidade nao garantida."
  fi
}

# Tenta todos os navegadores selecionados mesmo se algum estiver indisponivel.
setup_requested_browsers() {
  local failures=0
  if (( ${WITH_CHROME:-0} )); then flatpak_install_app com.google.Chrome || failures=1; fi
  if (( ${WITH_EDGE:-0} )); then flatpak_install_app com.microsoft.Edge || failures=1; fi
  if (( ${WITH_FIREFOX:-0} )); then flatpak_install_app org.mozilla.firefox || failures=1; fi
  return "$failures"
}
