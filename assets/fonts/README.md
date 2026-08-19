# Noto Sans CJK SC UI subset

`NotoSansCJKsc-Regular.subset.otf` is a glyph subset of Noto Sans CJK SC Regular 2.004, used as the project's Godot default UI font so Chinese text is available in Web exports.

- Upstream font: `Sans/OTF/SimplifiedChinese/NotoSansCJKsc-Regular.otf` from <https://github.com/notofonts/noto-cjk>
- Upstream SHA-256: `2c76254f6fc379fddfce0a7e84fb5385bb135d3e399294f6eeb6680d0365b74b`
- Subset SHA-256: `62489395f96769f9c51b744d9ca77511b74bed66cadeb4a6363ff080f93fd57c`
- License: SIL Open Font License 1.1; see `OFL.txt`

The subset was generated with fontTools 4.63.0 from the unique characters in the project's `.gd`, `.tscn`, `.tres`, `project.godot`, and `default_bus_layout.tres` files, plus printable ASCII. It contains 265 requested characters and retains the upstream naming, layout, cmap, and `.notdef` data.

When user-facing text introduces new characters, regenerate the subset from the same upstream font and rerun `tests/test_project_boot.gd` plus the Web screenshot verification.
