# Soru Tekrarı 📚

A Flutter mobile application for spaced repetition learning — create question cards organized by categories and review them to boost long-term memory retention.

## Features

- **Question Cards** — Create and manage flashcards with optional image support
- **Categories / Library** — Organize cards into custom categories for structured study sessions
- **Review Mode** — Flip-card style review interface to test your knowledge
- **Saved Cards** — Bookmark cards you want to revisit quickly
- **Dark / Light Theme** — Adaptive Material 3 theming with automatic system-level switching
- **Offline First** — All data stored locally with SQLite; no account or internet required

## Project Structure

```
lib/
├── main.dart                  # App entry point, theme configuration
├── models/
│   └── models.dart            # Data models (Question, Category, etc.)
├── screens/
│   ├── main_shell.dart        # Bottom navigation shell
│   ├── home_screen.dart       # Home / dashboard screen
│   ├── category_screen.dart   # Per-category card list
│   ├── library_screen.dart    # Full library of all categories
│   ├── review_screen.dart     # Individual card review UI
│   ├── review_tab_screen.dart # Tabbed review session
│   ├── saved_screen.dart      # Bookmarked / saved cards
│   └── settings_screen.dart   # App settings (theme, etc.)
└── services/
    ├── database_service.dart  # SQLite persistence layer (sqflite)
    ├── image_storage.dart     # Local image file management
    └── theme_controller.dart  # Theme mode state (ValueNotifier)
```

## Tech Stack

| Package | Purpose |
|---|---|
| `sqflite` | Local SQLite database |
| `shared_preferences` | Lightweight key-value storage |
| `image_picker` | Camera / gallery image selection |
| `path_provider` | Platform-specific file paths |
| `uuid` | Unique ID generation |
| `crypto` | Hashing utilities |
| Flutter Material 3 | UI framework |

## Getting Started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) ≥ 3.x
- Dart SDK `^3.8.1`
- Android Studio / Xcode for device emulation

### Installation

```bash
# Clone the repository
git clone https://github.com/$(git config user.name)/sorutekrar.git
cd sorutekrar

# Install dependencies
flutter pub get

# Run on a connected device or emulator
flutter run
```

### Build

```bash
# Android APK
flutter build apk --release

# iOS (requires macOS + Xcode)
flutter build ios --release
```

## Screenshots

_Coming soon_

## License

MIT
