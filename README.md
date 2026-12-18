# Sprite Styles (Gen1Recomp mod)

A mod for the [Pokemon Gen 1 Recompilation Project](https://github.com/bryanthaboi/gen1recomp) that lets you pick which generation's Pokémon and trainer sprites the game uses (Gen 1 Red/Blue or Yellow, Gen 2 Crystal, Gen 3 FRLG/Emerald, Gen 4 Platinum, Gen 5 Black/White, animated like the originals), plus 16:9 battle backgrounds (Showdown, Essentials DS, or your own Gen 3 / Platinum games') and battle transitions for every game.

**No Pokémon or trainer sprites are included.** Each style reads them from the games you imported in Gen1Recomp (Platinum and Black/White are optional imports of this mod).

## Install

1. Download `Sprite-Styles-<version>.zip` from [Releases](../../releases).
2. Unzip it into the game's `mods` folder, so you get `mods/sprite_styles/main.lua`.
   On Windows that's `%APPDATA%\pokemon-love2d\mods`.
3. Start the game, open the mod manager (F10) and pick Sprite Styles.

Requires Gen1Recomp 0.1.69 or newer. Full documentation, options and credits are in [sprite_styles/README.md](sprite_styles/README.md); version history in [sprite_styles/CHANGELOG.md](sprite_styles/CHANGELOG.md).

## Credits and legal

Battle backgrounds from [Pokémon Showdown](https://play.pokemonshowdown.com/); ESSENTIALS DS backgrounds and transition masks from Pokémon Essentials (Maruno and contributors). GEN 4 decoding follows [pret/pokeplatinum](https://github.com/pret/pokeplatinum); Gen 3 trainer ids follow pret/pokeemerald and pret/pokefirered. `tools/build_trainers.py` regenerates `data/trainers.lua` (picture ids only, no art).

Pokémon and all related artwork © Nintendo / Creatures Inc. / GAME FREAK inc. This is an unofficial, non-commercial fan project, not affiliated with or endorsed by them. No ownership of any artwork is claimed. The included art is not covered by this repository's license; rights holders can open an issue to have anything removed.
