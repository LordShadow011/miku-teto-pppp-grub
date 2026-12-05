#!/usr/bin/env bash
# Quita el tema "Miku & Teto" y vuelve al menu normal de GRUB.
[ -n "$BASH_VERSION" ] || exec bash "$0" "$@"
set -e
PATH="$PATH:/usr/sbin:/sbin"
SUDO=""; [ "$(id -u)" -eq 0 ] || SUDO="sudo"

if command -v grub-mkconfig >/dev/null 2>&1; then P=grub
elif command -v grub2-mkconfig >/dev/null 2>&1; then P=grub2
else echo "!! No se encontro GRUB."; exit 1; fi

GRUB_DIR=""
for d in "/boot/$P" /boot/grub /boot/grub2; do
  if $SUDO test -f "$d/grub.cfg"; then GRUB_DIR="$d"; break; fi
done
[ -n "$GRUB_DIR" ] || { echo "!! No encontre grub.cfg."; exit 1; }

$SUDO rm -f /etc/grub.d/06_miku_bg /etc/grub.d/30_miku_windows /etc/grub.d/30_miku_osprober /etc/default/grub.d/99_miku.cfg
$SUDO test -f /etc/default/grub && $SUDO sed -i '/^# >>> miku-teto >>>$/,/^# <<< miku-teto <<<$/d' /etc/default/grub
$SUDO rm -rf /boot/grub/themes/miku-teto /boot/grub2/themes/miku-teto /boot/grub/themes/miku

if [ "$P" = grub ] && command -v update-grub >/dev/null 2>&1; then $SUDO update-grub
else $SUDO "$P-mkconfig" -o "$GRUB_DIR/grub.cfg"; fi
echo ">> Tema quitado. Al reiniciar veras el menu normal de GRUB."
