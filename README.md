# 🚀 LetterLauncher

A keyboard-first, ultra-fast macOS application launcher built with Swift and SwiftUI.

LetterLauncher runs as a lightweight menu bar utility. With a single keyboard shortcut, it brings up a modern, translucent overlay showing your applications. You can instantly jump to apps by typing their first letter, navigate with arrow keys, and launch them with `Return`.

---

## ✨ Features

- **Keyboard-First Design**: Launch any app in seconds without touching your mouse.
- **Letter Jump**: Press a letter key to immediately focus on applications starting with that character.
- **Translucent Overlay**: A beautiful macOS-native design utilizing `.ultraThinMaterial` for a sleek, glassmorphic look.
- **Favorites System**: Keep your most-used apps handy. Toggle favorites with the `Space` key and view them in a dedicated grid.
- **Customizable Shortcuts**: Modify the global hotkeys for both **Favorites** and **All Apps** views directly from the menu bar status item.

---

## ⌨️ How to Use

### Global Shortcuts (Default)
- **All Applications**: `Ctrl` + `Shift` + `J`
- **Favorites Only**: `Ctrl` + `J`

### In-App Navigation
- **`Type a Letter`**: Focus/jump to the first app starting with that letter.
- **`Left / Right Arrow`**: Navigate item-by-item.
- **`Up / Down Arrow`**: Navigate row-by-row (grid spans 7 items wide).
- **`Space`**: Toggle the current application as a favorite (displays a ★).
- **`Return` / `Enter`**: Launch the selected application.
- **`Escape (⎋)`** or **`Click Outside`**: Close the launcher overlay.

---

## 🛠️ Build and Installation

To install and build the application on your computer:

1. **Clone or Download the Repository**:
   ```bash
   git clone https://github.com/shmvon/letterlauncher.git
   cd letterlauncher
   ```

2. **Run the Build Script**:
   ```bash
   bash build.sh
   ```
   A dialog asks for a name suffix (computer name by default, because an ad-hoc signed build only runs on the Mac that built it) and whether to install into `/Applications`. Without the dialog: `bash build.sh --no-dialog [--install] [--suffix NAME]`. `--zip` also writes `dist/LetterLauncher-<version>.zip`; `--clean` flushes the build cache. The script works from any folder, builds in `/private/tmp/LetterLauncher_build` (incremental), and picks the newest macOS SDK that can build on this Mac, falling back to an older one when only the Command Line Tools are installed. The version comes from `VERSION`, the build number from the commit count.

---

## 📂 Project Structure

- [Sources](file:///Users/semvandekerckhove/Google%20Drive%20-%20sem/_Code/AntiGravity/260429_LetterLauncher/Sources) - Swift source files containing the app logic and SwiftUI views.
- [Resources](file:///Users/semvandekerckhove/Google%20Drive%20-%20sem/_Code/AntiGravity/260429_LetterLauncher/Resources) - Shared assets, including the high-resolution application icon.
- [build.sh](file:///Users/semvandekerckhove/Google%20Drive%20-%20sem/_Code/AntiGravity/260429_LetterLauncher/build.sh) - Compilation and packaging script.
- `_Ignore/` - Local development notes, guides, and temporary scratch tests (excluded from GitHub via `.gitignore`).
- `_Scratch/` - Directory for backups, raw assets, and older build versions (excluded from GitHub via `.gitignore`).

---

## 🔒 Permissions & Security

Since LetterLauncher registers global hotkeys and launches other applications, macOS will prompt you to grant it permissions:
- **Accessibility**: Required for `HotkeyManager` to listen to the global keyboard shortcuts even when the app is in the background.
- **Automation / System Events**: Required to launch other applications.

---

*Created by [shmvon](https://github.com/shmvon)*
