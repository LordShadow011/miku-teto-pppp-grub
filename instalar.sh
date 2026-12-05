#!/usr/bin/env bash
# =============================================================================
#  Miku & Teto - tema para GRUB
#  Instalador para cualquier distribucion que use GRUB 2 y cualquier pantalla.
#
#  Uso:   bash instalar.sh              (detecta la resolucion sola)
#         bash instalar.sh 1366x768     (fuerza una resolucion)
# =============================================================================
[ -n "$BASH_VERSION" ] || exec bash "$0" "$@"
set -e
cd "$(dirname "$0")"
PATH="$PATH:/usr/sbin:/sbin"
SRC="$(pwd)/miku-teto"

msg() { printf '>> %s\n' "$*"; }
err() { printf '!! %s\n' "$*" >&2; exit 1; }
SUDO=""
if [ "$(id -u)" -ne 0 ]; then
  command -v sudo >/dev/null 2>&1 || err "No tienes sudo. Ejecuta el instalador como root."
  SUDO="sudo"; sudo -v || err "Se necesita la contrasena de administrador."
fi

# -----------------------------------------------------------------------------
# 1. Detectar GRUB (grub en Debian/Ubuntu/Mint/Arch, grub2 en Fedora/openSUSE)
# -----------------------------------------------------------------------------
[ -e /etc/NIXOS ] && err "En NixOS el tema se configura desde configuration.nix (boot.loader.grub.theme)."
if command -v grub-mkconfig >/dev/null 2>&1; then P=grub
elif command -v grub2-mkconfig >/dev/null 2>&1; then P=grub2
else err "No se encontro GRUB. Tu sistema usa otro gestor de arranque (por ejemplo systemd-boot)."
fi
[ -d /etc/grub.d ] || err "No existe /etc/grub.d: esta instalacion de GRUB no se puede personalizar asi."

GRUB_DIR=""
for d in "/boot/$P" /boot/grub /boot/grub2; do
  if $SUDO test -f "$d/grub.cfg"; then GRUB_DIR="$d"; break; fi
done
[ -n "$GRUB_DIR" ] || err "No encontre grub.cfg en /boot/grub ni en /boot/grub2."

PROBE="$(command -v $P-probe)"; RELPATH="$(command -v $P-mkrelpath)"
MKFONT="$(command -v $P-mkfont || true)"
[ -n "$PROBE" ] && [ -n "$RELPATH" ] || err "Faltan $P-probe o $P-mkrelpath."

regen() {
  if [ "$P" = grub ] && command -v update-grub >/dev/null 2>&1; then $SUDO update-grub
  else $SUDO "$P-mkconfig" -o "$GRUB_DIR/grub.cfg"; fi
}
DEST="$GRUB_DIR/themes/miku-teto"
msg "GRUB: $P  |  carpeta: $GRUB_DIR"
FREE_KB=$(df -Pk "$GRUB_DIR" | awk 'NR==2{print $4}')
[ -n "$FREE_KB" ] && [ "$FREE_KB" -lt 20000 ] && err "Hay muy poco espacio libre en $GRUB_DIR (se necesitan unos 20 MB)."
[ -d /sys/firmware/efi ] || msg "Arranque BIOS (Legacy) detectado: si el menu sale descuadrado, mira la parte de resolucion del README."

# -----------------------------------------------------------------------------
# 2. Resolucion de la pantalla
# -----------------------------------------------------------------------------
RES="$1"
if [ -z "$RES" ]; then
  for c in /sys/class/drm/card*-eDP-* /sys/class/drm/card*-LVDS-* /sys/class/drm/card*-DSI-* /sys/class/drm/card*-*; do
    [ -r "$c/status" ] && [ "$(cat "$c/status")" = connected ] || continue
    RES="$(head -n1 "$c/modes" 2>/dev/null)"; [ -n "$RES" ] && break
  done
fi
if [ -z "$RES" ] && command -v xrandr >/dev/null 2>&1; then
  RES="$(xrandr 2>/dev/null | awk '/\*/{print $1; exit}')"
fi
RES="$(printf '%s' "$RES" | grep -oE '^[0-9]+x[0-9]+' || true)"
[ -n "$RES" ] || { RES=1920x1080; msg "No pude detectar la pantalla; uso 1920x1080."; }
W=${RES%x*}; H=${RES#*x}
[ "$W" -ge 640 ] && [ "$H" -ge 480 ] || err "Resolucion no valida: $RES"

# Elegir el juego de imagenes con la proporcion mas parecida
R=$(( W * 1000 / H )); BEST=""; BD=999999
for s in 16x9:1920:1080 16x10:1920:1200 3x2:1920:1280 4x3:1920:1440 21x9:2560:1080; do
  IFS=: read -r n rw rh <<< "$s"
  df=$(( R - rw * 1000 / rh )); df=${df#-}
  if [ "$df" -lt "$BD" ]; then BD=$df; BEST=$n; RW=$rw; RH=$rh; fi
done
msg "Pantalla: ${W}x${H}  ->  imagenes $BEST"

SX=$(( W * 1000 / RW )); SY=$(( H * 1000 / RH ))
sx() { echo $(( ($1 * SX + 500) / 1000 )); }
sy() { echo $(( ($1 * SY + 500) / 1000 )); }

# -----------------------------------------------------------------------------
# 3. Copiar imagenes
# -----------------------------------------------------------------------------
msg "Copiando archivos del tema..."
$SUDO rm -rf "$DEST" "$GRUB_DIR/themes/miku"
$SUDO mkdir -p "$DEST/icons"
$SUDO cp "$SRC/$BEST/background.png" "$SRC/$BEST/boot_bg.png" \
         "$SRC/$BEST/boot_bg_win.png" "$SRC/$BEST/console_bg.png" "$DEST/"
$SUDO cp "$SRC/$BEST/teto.png" "$DEST/icons/gnu-linux.png"
$SUDO cp "$SRC/$BEST/miku.png" "$DEST/icons/windows.png"

# Ajustar las imagenes al tamano exacto de la pantalla (si hay alguna herramienta).
# Si no hay ninguna, GRUB las ajusta solo al arrancar (un poco mas lento).
YC=$(sy 70); IW=$W; IH=$(( 2 * (H - YC) ))
scale() {  # archivo ancho alto
  if command -v magick >/dev/null 2>&1; then $SUDO magick "$1" -resize "$2x$3!" "$1"
  elif command -v convert >/dev/null 2>&1; then $SUDO convert "$1" -resize "$2x$3!" "$1"
  elif command -v python3 >/dev/null 2>&1 && python3 -c 'import PIL' 2>/dev/null; then
    $SUDO python3 -c 'import sys; from PIL import Image; im=Image.open(sys.argv[1]); im.resize((int(sys.argv[2]), int(sys.argv[3])), Image.LANCZOS).save(sys.argv[1])' "$1" "$2" "$3"
  else return 1; fi
}
if [ "$W" -ne "$RW" ] || [ "$H" -ne "$RH" ]; then
  if scale "$DEST/icons/gnu-linux.png" "$IW" "$IH" 2>/dev/null; then
    scale "$DEST/icons/windows.png" "$IW" "$IH"
    for f in background boot_bg boot_bg_win console_bg; do scale "$DEST/$f.png" "$W" "$H"; done
    msg "Imagenes ajustadas a ${W}x${H}."
  else
    msg "No hay ImageMagick ni Pillow: GRUB ajustara las imagenes al arrancar."
  fi
fi
# Clases que usan algunas distros en sus entradas (Teto para todas)
DISTRO_ID="$( . /etc/os-release 2>/dev/null; echo "${ID:-linux}" )"
for c in "$DISTRO_ID" kernel; do
  $SUDO ln -f "$DEST/icons/gnu-linux.png" "$DEST/icons/$c.png" 2>/dev/null \
    || $SUDO cp "$DEST/icons/gnu-linux.png" "$DEST/icons/$c.png"
done

# -----------------------------------------------------------------------------
# 4. Fuentes (si hay grub-mkfont y una fuente TTF disponible)
# -----------------------------------------------------------------------------
findfont() {
  local f; f="$(find /usr/share/fonts -iname "$2" 2>/dev/null | head -n1)"
  if [ -z "$f" ] && command -v fc-match >/dev/null 2>&1; then f="$(fc-match -f '%{file}' "$1" 2>/dev/null)"; fi
  case "$f" in *.ttf|*.TTF|*.otf|*.OTF) echo "$f" ;; esac
}
pf2name() {   # lee el nombre interno de un archivo .pf2
  local len
  [ "$($SUDO dd if="$1" bs=1 skip=12 count=4 2>/dev/null)" = NAME ] || return 1
  len=$($SUDO od -An -tu1 -j16 -N4 "$1" | awk '{print $1*16777216+$2*65536+$3*256+$4}')
  $SUDO dd if="$1" bs=1 skip=20 count="$len" 2>/dev/null | tr -d '\0'
}
F_REG="Unifont Regular 16"; F_BOLD="$F_REG"; F_MONO="$F_REG"
mk() {  # mk archivo.pf2 tamano patron-fc nombre-archivo
  local ttf n; ttf="$(findfont "$3" "$4")"; [ -n "$ttf" ] && [ -n "$MKFONT" ] || return 1
  $SUDO "$MKFONT" -s "$2" -o "$DEST/$1" "$ttf" >/dev/null 2>&1 || return 1
  n="$(pf2name "$DEST/$1")" && [ -n "$n" ] && echo "$n"
}
FS_R=$(sy 18); FS_B=$(sy 22); [ "$FS_R" -ge 12 ] || FS_R=12; [ "$FS_B" -ge 14 ] || FS_B=14
n=$(mk f_regular.pf2 "$FS_R" "DejaVu Sans:style=Book" DejaVuSans.ttf)     && F_REG="$n"  || true
n=$(mk f_bold.pf2    "$FS_B" "DejaVu Sans:style=Bold" DejaVuSans-Bold.ttf) && F_BOLD="$n" || true
n=$(mk f_mono.pf2    "$FS_R" "DejaVu Sans Mono"       DejaVuSansMono.ttf)  && F_MONO="$n" || true
msg "Fuentes: '$F_REG' | '$F_BOLD' | '$F_MONO'"

# -----------------------------------------------------------------------------
# 5. theme.txt calculado para esta pantalla
# -----------------------------------------------------------------------------
TXL=$(sx 80)
LBL_W=$(sx 400); LBL_H=$(sy 28); LBL_R=$(( W - $(sx 82) ))
PB_H=$(sy 4); [ "$PB_H" -ge 2 ] || PB_H=2
$SUDO tee "$DEST/theme.txt" > /dev/null << EOF
# Miku & Teto - tema GRUB (generado para ${W}x${H}, imagenes $BEST)
title-text: ""
desktop-image: "background.png"
desktop-color: "#5b4440"
message-font: "$F_REG"
message-color: "#e6ebf0"
terminal-font: "$F_MONO"
terminal-left: "0"
terminal-top: "0"
terminal-width: "100%"
terminal-height: "100%"
terminal-border: "0"

# El menu ocupa toda la pantalla y muestra una opcion a la vez. El "icono" de
# cada opcion es la escena completa; el nombre se dibuja encima, arriba a la izq.
+ boot_menu {
  left = 0
  top = 0
  width = $W
  height = $H
  item_height = $(( 2 * YC ))
  item_spacing = $H
  item_padding = 0
  icon_width = $W
  icon_height = $IH
  item_icon_space = $(( TXL - W ))
  item_font = "$F_BOLD"
  selected_item_font = "$F_BOLD"
  item_color = "#ffffff"
  selected_item_color = "#ffffff"
  scrollbar = false
}

+ label {
  id = "__timeout__"
  left = $(( LBL_R - LBL_W ))
  top = $(( YC - LBL_H / 2 ))
  width = $LBL_W
  height = $LBL_H
  align = "right"
  font = "$F_REG"
  color = "#f4efea"
  text = "Iniciando en %d s"
}

+ progress_bar {
  id = "__timeout__"
  left = 0
  top = $(( H - $(sy 14) ))
  width = $W
  height = $PB_H
  show_text = false
  fg_color = "#f6efe8"
  bg_color = "#5a4a46"
  border_color = "#5a4a46"
}
EOF

# -----------------------------------------------------------------------------
# 6. Fondo de consola y pantallas de carga (script de /etc/grub.d)
# -----------------------------------------------------------------------------
$SUDO tee /etc/grub.d/06_miku_bg > /dev/null << EOS
#!/bin/sh
# Miku & Teto: fondo de la consola y pantallas de carga
DEST="$DEST"
[ -d "\$DEST" ] || exit 0
UUID=\$("$PROBE" --target=fs_uuid "\$DEST" 2>/dev/null) || exit 0
RP=\$("$RELPATH" "\$DEST" 2>/dev/null) || exit 0
cat << EOF
insmod png
search --no-floppy --fs-uuid --set=miku_root \$UUID
set miku_dir="(\\\$miku_root)\$RP"
export miku_dir
background_image --mode stretch "\\\$miku_dir/console_bg.png"
function miku_cargando {
  background_image --mode stretch "\\\$miku_dir/boot_bg.png"
  clear
  echo -n " "
}
function miku_cargando_win {
  background_image --mode stretch "\\\$miku_dir/boot_bg_win.png"
  clear
  echo -n " "
}
function load_video {
  if [ x\\\$feature_all_video_module = xy ]; then
    insmod all_video
  else
    insmod efi_gop
    insmod efi_uga
    insmod ieee1275_fb
    insmod vbe
    insmod vga
    insmod video_bochs
    insmod video_cirrus
  fi
  miku_cargando
}
EOF
EOS
$SUDO chmod +x /etc/grub.d/06_miku_bg

# -----------------------------------------------------------------------------
# 7. Configuracion de GRUB
# -----------------------------------------------------------------------------
# Entradas que agrega os-prober (Windows u otros Linux) en el menu actual
osp_entries() {
  $SUDO awk '/^### BEGIN \/etc\/grub.d\/30_(os-prober|miku_osprober|miku_windows) ###/{f=1;next}
             /^### END /{f=0} f && /menuentry /{c++} END{print c+0}' "$GRUB_DIR/grub.cfg"
}
OSP_BEFORE=$(osp_entries)

write_cfg() {   # $1 = yes -> desactiva el os-prober original (lo usa 30_miku_osprober)
  local body
  body="GRUB_THEME=\"$DEST/theme.txt\"
GRUB_GFXMODE=\"${W}x${H},auto\"
case \"\$GRUB_TERMINAL \$GRUB_TERMINAL_OUTPUT\" in
  *serial*) GRUB_TERMINAL_INPUT=\"console serial\"; GRUB_TERMINAL_OUTPUT=\"gfxterm serial\" ;;
  *) GRUB_TERMINAL_OUTPUT=\"gfxterm\" ;;
esac
GRUB_TERMINAL=
GRUB_TIMEOUT_STYLE=menu
GRUB_TIMEOUT=-1"
  [ "$1" = yes ] && body="$body
GRUB_DISABLE_OS_PROBER=true"
  $SUDO rm -f /etc/default/grub.d/99_miku.cfg
  $SUDO test -f /etc/default/grub && $SUDO sed -i '/^# >>> miku-teto >>>$/,/^# <<< miku-teto <<<$/d' /etc/default/grub
  if [ -d /etc/default/grub.d ]; then
    printf '%s\n' "$body" | $SUDO tee /etc/default/grub.d/99_miku.cfg > /dev/null
  else
    $SUDO test -f /etc/default/grub.miku-backup || $SUDO cp /etc/default/grub /etc/default/grub.miku-backup 2>/dev/null || true
    printf '# >>> miku-teto >>>\n%s\n# <<< miku-teto <<<\n' "$body" | $SUDO tee -a /etc/default/grub > /dev/null
  fi
}

$SUDO rm -f /etc/grub.d/30_miku_windows /etc/grub.d/30_miku_osprober
if [ "$OSP_BEFORE" -gt 0 ] && [ -x /etc/grub.d/30_os-prober ]; then
  # Mismas entradas que detecta os-prober, con la pantalla de carga al inicio:
  # Windows -> pantalla de Windows, otros Linux -> pantalla de Linux
  $SUDO tee /etc/grub.d/30_miku_osprober > /dev/null << 'EOS'
#!/bin/sh
[ -x /etc/grub.d/30_os-prober ] || exit 0
GRUB_DISABLE_OS_PROBER=false /etc/grub.d/30_os-prober | sed \
  -e "/^[[:space:]]*menuentry '[^']*[Ww]indows[^']*'/{/--class windows/!s/^\([[:space:]]*menuentry '[^']*'\)/\1 --class windows/;}" \
  -e '/^[[:space:]]*menuentry .*--class windows/a\	miku_cargando_win' \
  -e '/^[[:space:]]*menuentry .*--class gnu-linux/a\	miku_cargando'
EOS
  $SUDO chmod +x /etc/grub.d/30_miku_osprober
  write_cfg yes
else
  write_cfg no
fi

# Fedora: que el menu no se oculte solo
command -v grub2-editenv >/dev/null 2>&1 && $SUDO grub2-editenv - unset menu_auto_hide 2>/dev/null || true

msg "Generando la configuracion de GRUB..."
regen

OSP_AFTER=$(osp_entries)
if [ -f /etc/grub.d/30_miku_osprober ] && [ "$OSP_AFTER" -lt "$OSP_BEFORE" ]; then
  msg "Faltan sistemas en el menu; vuelvo a las entradas normales de os-prober."
  $SUDO rm -f /etc/grub.d/30_miku_osprober
  write_cfg no
  regen
fi

echo ""
msg "Tema instalado para ${W}x${H} (imagenes $BEST)."
if [ -f /etc/grub.d/30_miku_osprober ]; then
  NW=$($SUDO grep -c '^[[:space:]]*miku_cargando_win$' "$GRUB_DIR/grub.cfg" || true)
  NL=$($SUDO awk '/^### BEGIN \/etc\/grub.d\/30_miku_osprober ###/{f=1;next} /^### END /{f=0} f && /^[[:space:]]*miku_cargando$/{c++} END{print c+0}' "$GRUB_DIR/grub.cfg")
  [ "$NW" -gt 0 ] && msg "Windows con pantalla de carga: OK"
  [ "$NL" -gt 0 ] && msg "Otros Linux con pantalla de carga: OK ($NL)"
fi
msg "Listo. Reinicia para ver el tema."
