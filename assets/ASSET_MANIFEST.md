# Residual Moon Presentation Asset Manifest

All raster art is original for this project. The permanent palette is deep indigo (`#0b1026`), moon purple (`#6f4aa8`), pale silver (`#c4c7e7`) and ghostfire cyan (`#55e6ef`). Red/orange appears only in momentary damage, warning, enraged and seal feedback.

## Character animation sheets

- `sprites/player/player_action_atlas.png` — compact 24-pixel-era cells for idle, run, jump, dodge, hit, death, three-hit basic chain, 回风斩, 镇势, 断契式, ranged cast, 镇魂钉, 缚灵符 and 雷火印.
- `sprites/enemies/enemy_roster_atlas.png` — 24-pixel-era poses for wandering soul, paper puppet, lamp wisp, rift-contract attendant elite and Red Yan's three phases; each family includes idle/attack/hit/death feedback and the Boss includes warning/enraged poses.

## World and interface

- `tiles/residual_moon_tileset.png` — original 16×16 shrine floor, broken stone, altar, column, gate and cyan brazier tiles.
- `ui/skill_icons.png` — six 24×24 icons: 回风斩 arc, 镇势 control ring, 断契式 broken contract, 镇魂钉 soul nail, 缚灵符 binding seal, 雷火印 thunder-fire seal.
- HUD plates and form state are native `StyleBoxFlat`/label resources in `ui/hud.tscn`; the atlas contains the form markers and cyan/purple particle symbols in its margin.
- Runtime feedback: purple-silver melee arcs, blue-purple ranged seals, cyan control ring, purple-black Boss ground glyph, white/cyan recovery spark and orange/red seal/danger flash.

## Audio

- `audio/music/residual_moon_exploration.ogg` — looping cold xun-like breath, glass synth and sparse bowed texture.
- `audio/music/residual_moon_boss.ogg` — looping combat ostinato; phase three adds a distorted drum/human-breath layer in runtime.
- `audio/music/residual_moon_phase_three.ogg` — distorted drum/human-breath layer introduced only in phase three.
- `audio/sfx/melee_hit_recovery.ogg` — effective melee hit plus energy recovery.
- `audio/sfx/hit.ogg` — generic confirmed-damage impact for player and enemy hit paths.
- `audio/sfx/remote_energy_spend.ogg` — ranged energy spend/cast.
- `audio/sfx/cast.ogg` — generic ability cast.
- `audio/sfx/control_confirm.ogg` — successful control confirmation.
- `audio/sfx/dodge.ogg` — dodge movement.
- `audio/sfx/boss_warning.ogg` — Boss danger warning.
- `audio/sfx/seal.ogg` — seal cleanse/activation.
- Audio buses: `Music`, `Sfx`, `Ui`.
