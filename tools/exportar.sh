#!/usr/bin/env bash
# Exporta Raíces del Valle para Linux y Windows (64 bits) y crea un .zip de cada uno.
#   tools/exportar.sh            versión final (release)
#   tools/exportar.sh debug      versión de pruebas (consola, tecla N para dormir, argumentos de depuración)
# Requiere Godot 4.7 en el PATH y sus plantillas de exportación instaladas.
set -euo pipefail
cd "$(dirname "$0")/.."

MODO="${1:-release}"
[[ "$MODO" == "release" || "$MODO" == "debug" ]] || { echo "Uso: $0 [release|debug]"; exit 1; }
GODOT="${GODOT:-godot}"
VERSION=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
SUFIJO=$([[ "$MODO" == "debug" ]] && echo "_debug" || echo "")

rm -rf exports/linux exports/windows
mkdir -p exports/linux exports/windows

echo "== Importando recursos"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

for PRESET in Linux Windows; do
  echo "== Exportando $PRESET ($MODO)"
  case $PRESET in
    Linux)   SALIDA=exports/linux/raices_del_valle.x86_64 ;;
    Windows) SALIDA=exports/windows/RaicesDelValle.exe ;;
  esac
  "$GODOT" --headless --path . "--export-$MODO" "$PRESET" "$SALIDA"
  [[ -f "$SALIDA" ]] || { echo "ERROR: no se generó $SALIDA"; exit 1; }
done
chmod +x exports/linux/*.x86_64 exports/linux/*.sh 2>/dev/null || true

echo "== Empaquetando"
( cd exports/linux && zip -qr "../RaicesDelValle_${VERSION}_linux${SUFIJO}.zip" . )
( cd exports/windows && zip -qr "../RaicesDelValle_${VERSION}_windows${SUFIJO}.zip" . )
ls -lh exports/*.zip
