# Sprout

Adds **New File** to Finder's right-click menu on macOS. Right-click anywhere in a Finder window, choose **New File**, and pick a type. An `Untitled` file appears in that folder (`Untitled 2`, `Untitled 3`… if the name is taken).

![Sprout demo: right-click in Finder, choose New File and pick a type](docs/demo.gif)

Default items: **Text Document (.txt)**, **Word Document (.docx)** and **Excel Spreadsheet (.xlsx)**. Word and Excel files are real, empty documents that open without errors.

## The app

Open Sprout to manage the menu:

- **+** adds a type: Word 97–2004 (.doc), RTF, Markdown, CSV, HTML, JSON, Python, Shell, any custom extension, or **From Template File…** to use one of your own files (a letterhead, an invoice) as the starting point.
- **−** or ⌫ deletes the selected items.
- Drag rows, or use ↑ ↓, to change the order.
- Untick an item to hide it from the menu without deleting it.
- Right-click a row to rename it or **Edit Template…** to change what new files contain.

Sprout doesn't need to stay open; the menu comes from a Finder extension. You can also add a **New File** toolbar button via Finder → View → Customize Toolbar….

## Download

Get `Sprout-<version>.dmg` from the [latest release](https://github.com/umitkayacan/sprout/releases/latest), drag Sprout to Applications and open it once. Requires macOS 13 or later.

## Build from source

```sh
scripts/build.sh --install   # build, copy to /Applications and open
scripts/build.sh --dmg       # also create build/Sprout-<version>.dmg
```

Needs only the Command Line Tools and macOS 13+. The app is universal (Apple silicon and Intel).

If the menu doesn't appear, turn the extension on under System Settings → General → Login Items & Extensions → Extensions → Finder (the app shows a **Turn On** button when it is off).

The app is ad-hoc signed, so on another Mac the first launch needs right-click → Open (or System Settings → Privacy & Security → Open Anyway).

## How it works

- `Sprout.app` — the settings window. It saves the menu to `~/Library/Application Support/Sprout/menu.json` and keeps one template file per item in `Templates/`.
- `SproutFinder.appex` — a Finder Sync extension. It builds the menu from that file and copies the template into the folder you right-clicked. Nothing runs in the background besides what Finder loads.
