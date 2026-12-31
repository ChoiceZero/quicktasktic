#!/bin/sh
# Installs Quicktasktic for the current user (~/.local). Run from the extracted folder.
set -e
here=$(cd "$(dirname "$0")" && pwd)
dest="$HOME/.local/opt/quicktasktic"
mkdir -p "$dest" "$HOME/.local/bin" "$HOME/.local/share/applications" "$HOME/.local/share/icons/hicolor/256x256/apps"
# New files instead of writing over the old ones: the app may be open while it is updated.
cp -r --remove-destination "$here"/. "$dest/"
ln -sf "$dest/quicktasktic" "$HOME/.local/bin/quicktasktic"
cp "$here/quicktasktic.png" "$HOME/.local/share/icons/hicolor/256x256/apps/quicktasktic.png"
sed "s|^Exec=.*|Exec=\"$dest/quicktasktic\"|" "$here/quicktasktic.desktop" > "$HOME/.local/share/applications/quicktasktic.desktop"
echo "Quicktasktic installed: find it in your applications menu. / Quicktasktic instalado: búscalo en tu menú de aplicaciones."
