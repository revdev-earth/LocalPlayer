# Contributing to Local Player

Contributions are welcome: ideas, bug reports and pull requests.

## Ideas and bugs

Open an issue. For a bug, include the steps to reproduce it, what you expected, what happened, and your iOS version and device.

For a large change or a new feature, open an issue before writing code, so we can agree on the approach.

## Pull requests

**Keep them small: one thing per pull request.** One fix, one feature or one refactor. Small pull requests are easier to review and get merged sooner. If you find something else along the way, send it separately.

1. Fork the repository and create a branch from `main`.
2. Open `LocalPlayer.xcodeproj` (Xcode 27 or later) and make your change.
3. Check that the project builds, and test the change in the simulator or on an iPhone.
4. Open the pull request, explaining what changes, why, and how you tested it. Add screenshots for UI changes.

## Conventions

- Code, identifiers, comments, documentation and commit messages are written in English.
- User-facing text goes in `LocalPlayer/Resources/Localizable.xcstrings`, with English, German and Spanish. If you can't write one of the translations, say so in the pull request.
- Follow the existing folder structure and reuse the components in `DesignSystem/`.
- If your change affects behavior described in [`docs/`](docs/index), update the docs in the same pull request.

## License

By contributing, you agree that your contributions are distributed under the [Mozilla Public License 2.0](LICENSE).
