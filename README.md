# Bloodveil

Bloodveil is a dark-fantasy survivor game with four-player LAN co-op, a persistent hero roster, class-specific equipment, boss loot, and five handcrafted Blender-rendered worlds with distinct in-run weather and particles. The Windows launcher and GitHub update pipeline live in [`launcher`](launcher/README.md).

Track the playable features and next improvements in the [interactive roadmap](ROADMAP.md).

## Start the project

Open `project.godot` in Godot 4.8 or run the Godot executable with `--path` set to this directory. The launcher can start either an installed Windows build or the local Godot project.

## Build a Windows release

Install Godot 4.8 export templates and use the `Windows Desktop` preset in `export_presets.cfg`. The GitHub Actions workflow builds the game and launcher together and attaches both downloadable archives to a tagged GitHub Release.

Release assets are downloaded and checked through the public GitHub Releases feed for `RazerFazer-lang/Bloodveil`.
