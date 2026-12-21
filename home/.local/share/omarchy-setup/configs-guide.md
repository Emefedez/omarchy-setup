# Omarchy — archivos que puedes modificar

Este documento se abre con `configs`. Pulsa `q` para salir.

## Terminal y bienvenida

- `~/.bashrc` — alias, prompt y mensaje de bienvenida.
- `~/.config/foot/foot.ini` — fuente, tamaño, padding y comportamiento de Foot (terminal predeterminado ahora).
- La paleta de Foot viene de `~/.local/state/omarchy/current/theme/foot.ini`; Omarchy genera esa ruta, así que no la edites directamente.

## Temas y presets de color

- `omarchy theme current` — muestra el tema activo (ahora Tokyo Night).
- `omarchy theme list` — enumera temas.
- `omarchy theme set <nombre>` — aplica un tema.
- Para personalizar Tokyo Night, copia `/usr/share/omarchy/themes/tokyo-night/colors.toml` a `~/.config/omarchy/themes/tokyo-night/colors.toml`, edita la copia y ejecuta `omarchy theme set tokyo-night`.
- `~/.config/omarchy/themed/foot.ini.tpl` — plantilla opcional para cambiar cómo se genera Foot en todos los temas. Hay ejemplos en `~/.config/omarchy/themed/`.

## Teclado y ventanas

- `~/.config/hypr/input.lua` — distribución, touchpad y gestos.
- `~/.config/xkb/symbols/es_apple` — los símbolos de las teclas especiales del Apple ISO.
- `~/.config/hypr/looknfeel.lua` — separaciones entre ventanas y apariencia.
- `~/.config/hypr/bindings.lua` — atajos de teclado (`Super+<` maximiza con barra; `Super+Shift+<` ocupa toda la pantalla).

## STM32 en este Mac ARM

- `stm32cubemx` abre CubeMX 6.18.1 con Java 21 nativo mediante `/usr/local/bin/stm32cubemx`. El paquete AUR sigue en `/opt/stm32cubemx/`.
- FEX-Emu y `muvm` están instalados para ejecutar binarios Linux x86/x64 en una máquina virtual de páginas de 4 KiB. Prueba: `muvm -i -t -f /usr/share/fex-emu/RootFS/default.erofs /usr/bin/FEXBash`; dentro, `uname -m` indica `x86_64`.
- La emulación consume más recursos que una aplicación ARM nativa y algunas funciones gráficas o de depuración del IDE podrían no funcionar.
- STM32CubeIDE requiere el instalador Linux x86_64 de ST; la descarga oficial requiere una cuenta ST. Cuando esté en `~/Downloads/`, se podrá completar la instalación y probarla bajo FEX/muvm.

Los archivos de `/usr/share/omarchy/` son ejemplos y valores de fábrica: déjalos intactos.
