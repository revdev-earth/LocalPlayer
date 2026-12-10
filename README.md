# Local Player

Reproductor de música local para iPhone, hecho con SwiftUI y SwiftData. Funciona sin cuentas, sin anuncios y sin conexión.

## Qué hace

- **Biblioteca** con filtros: Todo, Local, Playlists, Álbumes, Artistas y Etiquetas, en lista o cuadrícula.
- **Carpetas enlazadas (Local):** enlaza una carpeta de Archivos y la app reproduce las canciones donde están, sin copiarlas. Se despliega como árbol en la misma pantalla y se sincroniza al abrir la app.
- **Playlists, álbumes personalizados, favoritos, carpetas virtuales y etiquetas.**
- **Orden personalizado** por colección: arrastra una canción (mantén pulsada la fila) y su posición se recuerda.
- **Reproductor** con cola editable, aleatorio, repetición, controles de pantalla de bloqueo y restauración de sesión.
- **Metadatos y portadas** editables, con restauración de los originales.
- Español, alemán e inglés.

## Requisitos

- Xcode 27 o superior.
- iPhone con iOS 17 o superior. El reordenamiento nativo requiere iOS 27; en versiones anteriores se muestra un asa de arrastre.

## Estructura

```text
LocalPlayer/
├── App/          composición, rutas, estado de UI
├── Core/         audio, importación, metadatos, almacenamiento
├── DesignSystem/ colores, tipografía, componentes
├── Features/     pantallas (Library, Collections, Folders, Player, Queue, Settings…)
├── Models/       modelos de SwiftData
├── Repositories/ acceso a datos con caché
├── Services/     lógica de biblioteca, playlists, álbumes, carpetas, etiquetas
└── Resources/    Localizable.xcstrings
docs/             documentación funcional y técnica (empieza por docs/index)
```

## Probar con una carpeta sincronizada

1. Sincroniza tu música en el iPhone con una app de sincronización (por ejemplo, un cliente de Syncthing) hasta que la carpeta sea visible en Archivos.
2. En la app: Biblioteca vacía o menú "+" → **Enlazar carpeta de música**, y elige esa carpeta.
3. Mira las carpetas en la pestaña **Local**. Los cambios hechos desde otros dispositivos se recogen al abrir la app o con "Sincronizar ahora".

Ten en cuenta que mover o borrar archivos desde la app actúa sobre la carpeta real, y por tanto sobre los dispositivos que la sincronizan.

## Documentación

Toda la información de la app está en [`docs/`](docs/index): visión general, importación y carpetas enlazadas, biblioteca, reproducción, modelo de datos y decisiones técnicas.

## Licencia

Copyright © Local Player contributors.

Este proyecto se distribuye bajo la [Mozilla Public License 2.0](LICENSE). Puedes usar, copiar y modificar el código libremente, también en proyectos propios o comerciales. Si modificas archivos de este proyecto y distribuyes el resultado, debes publicar el código fuente de esas modificaciones bajo la misma licencia. Los archivos nuevos que añadas pueden tener otra licencia.

El nombre y el ícono de la app no están cubiertos por la licencia.
