# Gladiator
A Game where you play as a tiny gladiator whose movements are only able to oscillate left and right around the arena.

This branch is the Godot version, ported from the Unity project (Version 0.8) on `master`.

## Running
Open `project.godot` in Godot 4.7 and press F5.

| Key | Action |
| --- | --- |
| A / D | Move left / right around the arena |
| Left click | Swing and fire a projectile |
| Escape | Pause / resume |

## Layout
- `scenes/`: menus, arena, player, enemy, projectile, HUD
- `scripts/`: one script per scene, plus `gladiator.gd` (shared by the player and the enemy) and `settings.gd` (saved volume)
- `materials/`: glow materials, sky and bloom, UI theme, sprite animations
- `assets/`: sprites, audio, music, font, sky
- `art_source/`: original Pixil drawings (Godot ignores this folder)

## Credits
- Royalty Free Music: "8 Bit Win!" by HeatleyBros, https://youtu.be/vX1xq4Ud2z8
- Menu music: Brawl Stars old menu theme (8-bit remix)
- Voice clips: Voiceover Pack #1 by Kenney (CC0), see `assets/audio/kenney_license.txt`
