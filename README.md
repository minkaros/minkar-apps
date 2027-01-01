# Minkar's apps

The applications of Atlas, [Minkar](https://github.com/minkaros/minkar)'s
desktop, that are not part of the system's core. They use only the system's
public frameworks, as any other application does: they are built against the
Minkar SDK, without Minkar's source tree.

| App | What it does | Bundle identifier |
| --- | --- | --- |
| Archive Manager | Expands archives: zip, tar, gzip, bzip2 and xz | `org.minkar.ArchiveManager` |
| Calculator | Basic, scientific and programmer's, with a paper tape | `org.minkar.Calculator` |
| Disks | Disks, volumes and disk images | `org.minkar.Disks` |
| Document Viewer | PDF documents: read, search and copy | `org.minkar.DocumentViewer` |
| Image Viewer | Pictures, their details and a slideshow | `org.minkar.ImageViewer` |
| Logs | The system's messages and crash reports, with filters | `org.minkar.Logs` |
| Screenshot | The screen, a window or a region, as a picture | `org.minkar.Screenshot` |
| System Information | The machine's hardware, network and software, by category | `org.minkar.SystemInformation` |
| System Monitor | The processes, and the use of processor, memory, disk and network | `org.minkar.SystemMonitor` |
| Terminal | A terminal, with tabs, colors and its own preferences | `org.minkar.Terminal` |
| Text Editor | Plain and rich text, in tabs: find and replace, encodings, printing | `org.minkar.TextEditor` |

They came from Minkar's tree, with their history
([Structure.md](https://github.com/minkaros/minkar/blob/devel/Docs/Structure.md),
step R4). What is the system's own stays there: the Dock, Files, the login
window, the menu bar and System Preferences.

- To build them: [BUILDING.md](BUILDING.md).
- To test them: [Tests/README.md](Tests/README.md).

## What is where

- One directory per app: its sources, its `Makefile` and its `MANIFEST`, which
  says the least SDK it needs.
- `AppsCommon`: what several apps share.
- `Tests`: the apps' tests.
- `sdk.manifest` and `toolchain.manifest`: the SDK and the toolchain, pinned
  by SHA-256.

Minkar's image takes the apps from a commit of this repository that Minkar
pins, and builds them with `build.sh` against the SDK it has just built.

## License

BSD 2-Clause ([LICENSE](LICENSE)). The icons are GPL-3.0 data files; see
[NOTICE](NOTICE). Trademarks: Minkar's
[TRADEMARKS.md](https://github.com/minkaros/minkar/blob/devel/TRADEMARKS.md).
