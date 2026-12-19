# Sprite Styles (Gen1Recomp mod)

A mod for the [Pokemon Gen 1 Recompilation Project](https://github.com/bryanthaboi/gen1recomp) that lets you pick which generation's Pokémon and trainer sprites the game uses: Gen 1 Red/Blue or Yellow, Gen 2 Crystal, Gen 3 FRLG/Emerald, Gen 4 Platinum or Gen 5 Black/White, animated like the originals. It also adds 16:9 battle backgrounds and battle transitions for every game.

**No Pokémon, trainer or Gen 3–5 background art is included.** Each style reads its art from the games you imported in Gen1Recomp. Platinum and Black/White are optional imports of this mod in the launcher's mod manager.

## Features

- **SPRITE STYLE**: Pokémon sprites from Gen 1 to Gen 5, with each game's own animations.
- **TRAINER STYLE**: opponent trainers from any generation, or the same as the sprite style. Trainers a game has no sprite for keep the game's own art.
- **BATTLE BACKGROUNDS**, mapped to every area and filling 16:9 screens:
  - **SHOWDOWN** and **ESSENTIALS DS** painted scenes;
  - **GEN 3 FRLG/EMERALD**: your FireRed/LeafGreen or Emerald backgrounds, with their platforms;
  - **GEN 4 PLATINUM**: your Platinum dump's backgrounds and platforms, following your clock's time of day;
  - **GEN 5 BLACK/WHITE**: Black/White's 3D battle scenes, rendered from your own dump with the game's battle camera, each Pokémon standing on its platform. **GEN 5 SEASON** picks spring, summer, autumn or winter, or follows the month.
- **BATTLE TRANSITIONS**: full-screen 16:9 transitions that follow the game's own choice.

## Install

1. Download `sprite_styles-<version>.zip` from [Releases](../../releases).
2. Unzip it into the game's `mods` folder, so you get `mods/sprite_styles/main.lua`.
   On Windows that's `%APPDATA%\pokemon-love2d\mods`.
3. Start the game, open the mod manager (F10) and pick Sprite Styles.
4. Optional: in the mod manager, import your Pokémon Platinum and/or Black/White dumps (.nds) for the GEN 4 and GEN 5 styles and backgrounds.

From 3.4.3 on, the mod manager offers new releases of this repository as updates in the game.

Requires Gen1Recomp 0.1.69 or newer. Full documentation and options are in [sprite_styles/README.md](sprite_styles/README.md); version history is in [sprite_styles/CHANGELOG.md](sprite_styles/CHANGELOG.md).

## Credits and legal

Battle backgrounds from [Pokémon Showdown](https://play.pokemonshowdown.com/); ESSENTIALS DS backgrounds and transition masks from Pokémon Essentials (Maruno and contributors). GEN 4 decoding follows [pret/pokeplatinum](https://github.com/pret/pokeplatinum); Gen 3 trainer ids follow pret/pokeemerald and pret/pokefirered. The GEN 5 3D renderer (`sprite_styles/lib/nitro3d.lua`) follows public Nitro format documentation (GBATEK, apicula). `tools/build_trainers.py` regenerates `data/trainers.lua` (picture ids only, no art).

Pokémon and all related artwork © Nintendo / Creatures Inc. / GAME FREAK inc. This is an unofficial, non-commercial fan project, not affiliated with or endorsed by them. No ownership of any artwork is claimed. The included art is not covered by this repository's license; rights holders can open an issue to have anything removed.
