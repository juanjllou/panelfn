#!/bin/bash
# Compila PanelFn en este Mac. Solo necesita las herramientas de Apple: xcode-select --install
#   ./compilar.sh            compila y deja entrega/PanelFn.zip
#   ./compilar.sh pruebas    corre las pruebas de la lógica
#   ./compilar.sh instalar   compila, instala en Aplicaciones y abre la app
# Cada compilación cambia la firma: al reinstalar hay que volver a dar los dos permisos.
set -euo pipefail
R="$(cd "$(dirname "$0")" && pwd)"
F="$R/PanelFn/Sources"
ID=co.myzima.panelfn
MODO="${1:-compilar}"
case "$MODO" in compilar|pruebas|instalar) ;; *) echo "Uso: ./compilar.sh [pruebas|instalar]"; exit 2 ;; esac
# A veces el Mac tiene las herramientas pero apunta a un Xcode que ya no está. Se usan solo aquí, sin cambiar el ajuste del Mac.
clt="${HERRAMIENTAS:-/Library/Developer/CommandLineTools}"
if ! xcrun --find swiftc >/dev/null 2>&1 && [ -x "$clt/usr/bin/swiftc" ]; then export DEVELOPER_DIR="$clt"; fi
motivo="$(xcrun --find swiftc 2>&1 >/dev/null)" || {
  echo "Faltan las herramientas de Apple. Corre: xcode-select --install"
  echo "Si dice que ya están instaladas, actualízalas en Ajustes del Sistema > General > Actualización de software."
  echo "Detalle: $motivo"
  exit 1
}

compila() {      # $1 = programa (PanelFn o pruebas)
  local D="$R/build/$1" OPC
  mkdir -p "$D/mc"
  OPC=(-swift-version 5 -O -target "$(uname -m)-apple-macosx13.0" -module-cache-path "$D/mc")
  xcrun swiftc "${OPC[@]}" -wmo -enable-testing -parse-as-library -emit-library -static -emit-module \
    -module-name PanelFnCore "$F"/PanelFnCore/*.swift -o "$D/libPanelFnCore.a" -emit-module-path "$D/PanelFnCore.swiftmodule"
  xcrun swiftc "${OPC[@]}" -wmo -module-name "$1" -I "$D" -L "$D" -lPanelFnCore "$F/$1"/*.swift -o "$D/$1"
}

if [ "$MODO" = pruebas ]; then compila pruebas; exec "$R/build/pruebas/pruebas"; fi

compila PanelFn
# Se arma y se firma fuera del proyecto: en Documentos o Escritorio, iCloud agrega etiquetas que codesign rechaza.
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
APP="$TMP/PanelFn.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$R/entrega"
cp "$R/build/PanelFn/PanelFn" "$APP/Contents/MacOS/PanelFn"
cp "$R/recursos/Info.plist" "$APP/Contents/Info.plist"
cp "$R/recursos/PanelFn.icns" "$APP/Contents/Resources/"
xattr -cr "$APP"
codesign --force --options runtime -s - --identifier "$ID" "$APP"
codesign --verify --strict "$APP"
ditto -c -k --keepParent "$APP" "$R/entrega/PanelFn.zip"
echo "Lista: $R/entrega/PanelFn.zip"

if [ "$MODO" = instalar ]; then
  DESTINO="${DESTINO:-/Applications}/PanelFn.app"
  pkill -f "^$DESTINO/Contents/MacOS/PanelFn" || true      # solo la copia que se va a reemplazar
  if [ -e "$DESTINO" ]; then      # versión anterior: sus permisos ya no sirven para esta firma
    rm -rf "$DESTINO"
    tccutil reset Accessibility "$ID" >/dev/null 2>&1 || true
    tccutil reset ListenEvent "$ID" >/dev/null 2>&1 || true
  fi
  ditto "$APP" "$DESTINO"
  codesign --verify --strict "$DESTINO"
  [ -n "${SIN_ABRIR:-}" ] || open "$DESTINO"
  echo "Instalada: $DESTINO"
fi
