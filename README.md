# Photo Explorer

A native macOS app that indexes every image file on your Mac (skipping the Apple Photos library)
and lets you browse the results in grid, list, folder, and full-screen detail views.

## Build

```bash
./build.sh
open ".build/Photo Explorer.app"
```

The first launch will scan your home folder. macOS will prompt for access to Desktop / Documents /
Downloads — grant them so the app can index those locations. The index is persisted to
`~/Library/Application Support/PhotoExplorer/index.json` so subsequent launches are instant.

## Quick run (no .app bundle)

```bash
swift run -c release
```

## Features

- **Indexing** — walks your home directory, picking up `jpg/png/heic/heif/gif/tiff/webp/raw/cr2/dng/…`
  and excluding Apple Photos libraries (`*.photoslibrary`), iPhoto, Photo Booth, build dirs,
  caches, hidden directories, etc.
- **Grid view** — adaptive thumbnails, slider to resize.
- **List view** — filename, folder, date, and size.
- **Folders view** — grouped by containing folder, each folder has a one-click *Open in Finder*.
- **Detail view** — full-resolution display that scales to fit any aspect ratio.
- **Arrow keys** — navigate photos in any view; in the grid, ←/→ moves cell-by-cell, ↑/↓ moves a
  row; in detail mode, ←/→/↑/↓/Space all step through photos, Esc closes.
- **Search** — live filter on filename or folder path.
- **Sort** — newest, oldest, name, or file size.
- **Reveal in Finder** / Open with default app via right-click or toolbar.
- **Reindex** — `⌘⇧R` or the toolbar button.

## Project layout

```
Sources/PhotoExplorer/
  PhotoExplorerApp.swift     # @main entry point
  Models/
    Photo.swift              # data model + extension allowlist
    PhotoStore.swift         # @MainActor store, persistence, filtering, sorting
  Indexing/
    Indexer.swift            # filesystem walker w/ exclusions
  Thumbnails/
    ThumbnailLoader.swift    # QuickLook-backed loader, mem + disk cache
  Views/
    ContentView.swift        # toolbar, search, sort, view picker, key handling
    Sidebar.swift
    GridView.swift
    ListView.swift
    FolderView.swift
    DetailView.swift
    ThumbnailView.swift
    PhotoContextMenu.swift
Resources/Info.plist
build.sh
```
