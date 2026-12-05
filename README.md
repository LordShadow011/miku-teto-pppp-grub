# miku-teto-pppp-grub

Tema para GRUB con Miku y Teto, estilo visual novel. Sale Teto cuando seleccionas Linux, Miku cuando seleccionas Windows y las dos en las opciones avanzadas. También cambia la pantalla de carga y el fondo de la consola.

<img src="capturas/menu-linux.jpg" width="49%"> <img src="capturas/menu-windows.jpg" width="49%">

## Instalación

```
git clone https://github.com/LordShadow011/miku-teto-pppp-grub.git
cd miku-teto-pppp-grub
bash instalar.sh
```

Reinicia y listo.

El script detecta la resolución de tu pantalla. Si el menú sale descuadrado, puedes ponerla a mano:

```
bash instalar.sh 1366x768
```

Para ver qué resoluciones acepta tu equipo, en el menú de GRUB presiona `c` y escribe `videoinfo`.

## Desinstalar

```
bash quitar.sh
```

## Notas

- Funciona en distros que usan GRUB (Mint, Ubuntu, Debian, Fedora, Arch, openSUSE, etc.). No sirve con systemd-boot.
- Con Secure Boot activado GRUB no deja cargar otras fuentes, así que el texto del menú sale con la letra que trae GRUB.
- Si tienes varios Linux instalados, instálalo en el que maneja el GRUB que ves al encender la computadora.
- Si después instalas Windows u otro Linux, vuelve a ejecutar `instalar.sh` para que también tenga su pantalla de carga.

## Imágenes

Las imágenes fueron sacadas directamente del video [[MV] TAK - 'PPPP' feat. Hatsune Miku, Kasane Teto](https://www.youtube.com/watch?v=8Cm-7oCq9HA) del canal TAK / DORIDORI. Los derechos corresponden a su respectivo autor.

---

Hecho por [LordShadow011](https://github.com/LordShadow011)
