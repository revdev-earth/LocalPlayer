# Local Player

Local music player for iPhone, built with SwiftUI and SwiftData. No accounts, no ads, and it works offline.

## Features

- **Library** with filters: All, Local, Playlists, Albums, Artists and Tags, as a list or a grid.
- **Linked folders (Local):** link a folder from Files and the app plays the songs where they are, without copying them. It expands as a tree on the same screen and syncs when the app opens.
- **Playlists, custom albums, favorites, virtual folders and tags.**
- **Custom order** per collection: drag a song (press and hold the row) and its position is remembered.
- **Player** with an editable queue, shuffle, repeat, lock screen controls and session restore.
- Editable **metadata and covers**, with the option to restore the originals.
- English, German and Spanish.

## Requirements

- Xcode 27 or later.
- iPhone with iOS 17 or later. Native reordering requires iOS 27; earlier versions show a drag handle.

## Structure

```text
LocalPlayer/
├── App/          composition, routes, UI state
├── Core/         audio, import, metadata, storage
├── DesignSystem/ colors, typography, components
├── Features/     screens (Library, Collections, Folders, Player, Queue, Settings…)
├── Models/       SwiftData models
├── Repositories/ cached data access
├── Services/     library, playlist, album, folder and tag logic
└── Resources/    Localizable.xcstrings
docs/             functional and technical documentation (start with docs/index)
```

## Trying it with a synced folder

1. Sync your music to the iPhone with a sync app (for example, a Syncthing client) until the folder is visible in Files.
2. In the app: on the empty Library or in the "+" menu, tap **Link music folder** and pick that folder.
3. Browse the folders in the **Local** tab. Changes made from other devices are picked up when you open the app or with "Sync now".

Moving or deleting files from the app acts on the real folder, and therefore on every device that syncs it.

## Documentation

All the information about the app is in [`docs/`](docs/index): overview, importing and linked folders, library, playback, data model and technical decisions.

## Contributing

Ideas, bug reports and pull requests are welcome. Please keep pull requests small, one thing at a time. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

Copyright © Local Player contributors.

This project is distributed under the [Mozilla Public License 2.0](LICENSE). You can use, copy and modify the code freely, including in your own or commercial projects. If you modify files from this project and distribute the result, you must publish the source code of those modifications under the same license. New files you add can use a different license.

The app name and icon are not covered by the license.
