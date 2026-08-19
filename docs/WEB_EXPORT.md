# Web Export and Local Serving

## Prerequisites

- Godot 4.7.1-stable, matching the project's export templates.
- The Godot Web export templates installed. Use Godot's **Manage Export Templates** UI, or otherwise ensure `web_nothreads_debug.zip` and `web_nothreads_release.zip` exist under the engine's `4.7.1.stable` export-template directory.
- PowerShell 7 or Windows PowerShell.

The committed `export_presets.cfg` defines a single-threaded `Web` release preset. Single-threaded output works with an ordinary local static server and does not require cross-origin isolation headers.

## Build

From the repository root, either set `GODOT_PATH`:

```powershell
$env:GODOT_PATH = "C:\path\to\Godot_v4.7.1-stable_win64_console.exe"
pwsh -File scripts/export_web.ps1
```

or pass the executable explicitly:

```powershell
pwsh -File scripts/export_web.ps1 -GodotPath "C:\path\to\Godot_v4.7.1-stable_win64_console.exe"
```

The script validates the executable, project file, and Web preset. It resolves an exact repository-local `build/web` target, rejects linked build/output directories, removes only that directory, recreates it, and exports `build/web/index.html`. A failed Godot export produces a non-zero PowerShell failure.

`build/web/` is generated and ignored by Git. Do not commit it unless a separate release-artifact workflow explicitly requires that.

The export bundles `assets/fonts/NotoSansCJKsc-Regular.subset.otf` as the global Godot UI font. It is a project-glyph subset of Noto Sans CJK SC Regular under the SIL Open Font License 1.1; source hashes and regeneration notes are in `assets/fonts/README.md` and the license is in `assets/fonts/OFL.txt`.

## Serve locally

Do not open `index.html` with a `file://` URL. Browsers restrict the WebAssembly, pack-file, persistence, and clipboard behavior used by the export.

Start a static HTTP server from the repository root:

```powershell
python -m http.server 8765 --bind 127.0.0.1 --directory build/web
```

Then open [http://127.0.0.1:8765/index.html](http://127.0.0.1:8765/index.html). Keep the same host and port when checking an existing save because browser storage is scoped to the origin.

## Controls

| Input | Action |
| --- | --- |
| A / D | Move left / right |
| K | Jump |
| J | Basic attack |
| Space | Dodge |
| Shift | Switch melee / ranged form |
| Q / E / R | Use the active form's three skills |
| F | Use a nearby seal, checkpoint, or craft altar |
| I | Open/close the run inventory and save menu |

Seal cleansing, checkpoint activation, and crafting are located in the world; the old global debug controls are not present. Press I for equipment and save operations. Using the in-world craft altar also opens crafting, inventory, and save panels.

Web saves use Godot's `user://zhenqi_save.json`, persisted by the browser in IndexedDB. Clearing site data or changing the origin removes access to that browser-local save; export JSON before doing either.

## Automated browser verification

Install Playwright for Python and make Microsoft Edge available (the test uses its Chromium engine by default):

```powershell
python -m pip install playwright
```

With the static server running:

```powershell
$env:ZHENQI_WEB_URL = "http://127.0.0.1:8765/index.html"
python tests/test_web_release.py
```

To use a Playwright-managed Chromium instead, install it with `python -m playwright install chromium` and set `ZHENQI_BROWSER_CHANNEL` to an empty value. The test checks launch, requires 2xx responses for every document/subresource with browser cache disabled, rejects console/page/network errors, dispatches the gameplay controls, opens the normal run menu, exercises equip UI, verifies IndexedDB persistence across reload, and round-trips save export/import.

Optionally capture every gameplay/UI checkpoint:

```powershell
$env:ZHENQI_EVIDENCE_DIR = ".artifacts\web-playtest"
python tests/test_web_release.py
```

The captures are automated evidence from a headless browser, not a human manual playtest.

## Troubleshooting

- `Cannot export project with preset "Web"`: confirm `export_presets.cfg` exists and the working tree is complete.
- `web_nothreads_release.zip` missing: install the exact 4.7.1-stable export templates; templates from another engine version are not compatible.
- Save is absent after changing URL: return to the original scheme/host/port or import a previously exported JSON backup.
- New Chinese text renders as a missing glyph: regenerate the font subset as described in `assets/fonts/README.md`, then rerun the Godot and Web checks.
- Audio does not start immediately: Chromium requires a click or key press before it allows an AudioContext to resume.
