# Music Player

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
MyApp/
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

## Documentación

Toda la información de la app está en [`docs/`](docs/index): visión general, importación y carpetas enlazadas, biblioteca, reproducción, modelo de datos y decisiones técnicas.
