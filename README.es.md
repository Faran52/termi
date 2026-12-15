# Termi

[English](README.md) · [اردو](README.ur.md) · [简体中文](README.zh-CN.md) · **Español** · [日本語](README.ja.md)

Un terminal limpio y minimalista para macOS: un motor de terminal rápido escrito en Zig, con una interfaz nativa en
Swift.

Requiere macOS 26 o posterior en Apple Silicon.

## Funciones

- **Pestañas que muestran lo que están haciendo.** Colorea una pestaña desde su menú contextual: su título y un punto
  en su extremo derecho toman ese color. Un indicador giratorio significa que hay un comando en ejecución, un punto
  ámbar que sonó la campana y una marca roja que el último comando falló.
- **Una barra inferior en cada terminal.** Adjunta un archivo (su ruta se escribe en el prompt), consulta la rama de
  git con un punto si hay cambios sin confirmar, y cómo terminó el último comando y cuánto tardó.
- **Una ventana de Ajustes.** Páginas al estilo de Ajustes del Sistema, con búsqueda, que editan `settings.json` sin
  reescribirlo y conservan tus comentarios.
- **42 temas.** Tarjetas de vista previa en la página Temas, y un tema puede seguir la apariencia clara u oscura del
  sistema.
- **Un visor de Markdown.** Haz Cmd-clic en la ruta de un archivo Markdown para abrirlo renderizado junto al terminal.
  Se recarga cuando el archivo cambia.
- **Actualizaciones en la app.** Las versiones de lanzamiento buscan nuevas versiones y las ofrecen en la barra
  inferior.
- **Sugerencias del historial y fzf en zsh.** Una sugerencia atenuada de tu historial mientras escribes, y listas de
  fzf con Ctrl+R, Ctrl+T y Alt+C. Ambas vienen con Termi, cada una con su interruptor en Ajustes, y se apartan si tu
  configuración ya las carga.

![Pestañas de colores con marcas de actividad](docs/screenshots/tabs.png)

![La ventana de Ajustes](docs/screenshots/settings.png)

![La página Temas](docs/screenshots/themes.png)

## Instalación

Descarga `Termi-<versión>.dmg` de la [última versión](https://github.com/Faran52/termi/releases/latest), ábrelo
y arrastra Termi a Aplicaciones.

Las compilaciones aún no están notarizadas, así que macOS bloquea la primera apertura. Abre Termi una vez, ve a
Ajustes del Sistema > Privacidad y seguridad y elige «Abrir igualmente». Las actualizaciones posteriores se instalan
desde la propia app.

## Configuración

Los ajustes están en `~/Library/Application Support/com.faran52.termi/settings.json`. Es JSON con comentarios (`//`,
`/* */`) y comas finales. Junto a él se escribe un JSON Schema, para que editores como VS Code completen y comprueben
cada clave. La ventana de Ajustes (Termi > Ajustes…, o Cmd-,) edita el mismo archivo.

Tus propios temas van en la carpeta `themes`, junto a `settings.json`.

## Compilación

Necesita Xcode (con el componente Metal Toolchain), Zig 0.17 y gettext.

```sh
zig build                                  # compilación de depuración: zig-out/Termi.app
zig build -Doptimize=ReleaseFast           # compilación de lanzamiento
zig build test                             # pruebas unitarias de Zig y Xcode, lint y formato
```

## Licencia

MIT. Consulta [LICENSE](LICENSE).

Código de terceros y sus licencias: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
