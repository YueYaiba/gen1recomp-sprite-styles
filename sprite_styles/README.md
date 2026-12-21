# Sprite Styles

Choose which generation's Pokémon sprites the game uses:

| Style | Animated | Species | Sprites come from |
|---|---|---|---|
| Gen 1 Red/Blue | no (like the originals) | #1–151 | your Red or Blue import |
| Gen 1 Yellow | no (like the originals) | #1–151 | your Yellow import |
| Gen 2 Crystal | yes (front), Crystal's own scripts | #1–251 | your Crystal import (else Gold/Silver, static) |
| Gen 3 Emerald | yes (front), Emerald's own animations | #1–386 | your Emerald import (else Ruby/Sapphire, static) |
| Gen 4 Platinum | yes (front and back), Platinum's own animations | #1–493 | your Platinum dump, imported for this mod |
| Gen 5 Black/White | yes | #1–649 | the launcher's Black/White importer |

**No Pokémon or trainer sprites are included in this mod.** Each style reads the
sprites Gen1Recomp extracted from *your own* games, so the mod can be shared:

- **GEN 1 RED/BLUE** and **GEN 1 YELLOW**: import Pokémon Red or Blue,
  or Yellow, in the launcher. They're coloured with each species' Super Game
  Boy palette, like Gen1Recomp shows them; back sprites are drawn at 2x like
  the originals.
- **GEN 2**: import Pokémon Crystal in the launcher (Gold or Silver also work,
  without animation).
- **GEN 3**: import Pokémon Emerald in the launcher (Ruby or Sapphire also
  work, without animation). The animations are played by Gen1Recomp's own
  Emerald animation code, the same one the Pokémon Box uses.
- **GEN 4**: in the launcher's mod manager, select Sprite Styles and import
  your own Pokémon Platinum dump (.nds, any region) when it asks for the
  optional "Pokemon Platinum (NDS)" file. Sprites are decoded from it as
  they're needed; nothing is extracted to disk. The animations are
  Platinum's own: its frame sequences, and its movement scripts (hops,
  shakes, squashes, flashes) run by a port of the game's animation engine
  (from the pret/pokeplatinum decompilation).
- **GEN 5**: in the launcher, run the **Pokémon Black / White** importer on
  your own Black or White cartridge dump.

A style whose game isn't imported keeps the game's own sprites (the log says
which game it needs). Choosing the style of the game you're playing (GEN 2 in
Crystal, GEN 3 in Emerald, GEN 1 RED/BLUE in Red or Blue, GEN 1 YELLOW in
Yellow) keeps that game's own sprites and animations.

Front, back, normal and shiny are covered. Gen 2 and Gen 3 back sprites are
static, like the originals; Platinum animates its back sprites too. A species a style lacks, and alternate forms
(Unown letters, Castform, Deoxys), keep the game's own art.

## Trainers

**TRAINER STYLE** picks the opponent trainers' look on its own (default
**SAME AS SPRITE STYLE**). Like the Pokémon, trainers are read from your own
games; no trainer art ships with the mod:

- **GEN 1 RED/BLUE**, **GEN 1 YELLOW**: your Red/Blue or Yellow import,
  coloured like the games' own battle intro.
- **GEN 2 CRYSTAL**: your Crystal (or Gold/Silver) import, in each class's
  own colours.
- **GEN 3 FRLG/EMERALD**: Kanto trainers from your FireRed/LeafGreen
  import, Hoenn trainers from Emerald (else Ruby/Sapphire).
- **GEN 4 PLATINUM**: your Platinum dump (the same optional import as the
  GEN 4 sprite style).
- **GEN 5 BLACK/WHITE**: your Black or White dump: in the launcher's mod
  manager, select Sprite Styles and import it when it asks for the optional
  "Pokemon Black or White (NDS)" file.

Gym leaders, Elite Four, champions, rivals and villain admins match by name,
everyone else by trainer class (and gender on Gen 3); where a class has no
exact match, the nearest one stands in (a Camper for a Jr. Trainer, a
Roughneck for a Cue Ball...). A trainer the chosen game has no sprite for
(Brock in Platinum, every Kanto leader in Black/White) keeps the game's own
art. Choosing the running game's own generation keeps its trainers. Trainer
sprites are static and scaled down to the game's trainer box when larger.

## Battle backgrounds

Every game gets a battle scene per area. FireRed, LeafGreen, Ruby, Sapphire
and Emerald use the game's own terrain; Red/Blue/Yellow and Gold/Silver/Crystal
use the map: Elite Four rooms, gyms, towers (Pokémon Tower, Sprout/Burned/Tin/
Radio Tower), forests and the Safari Zone/National Park, caves, buildings,
routes, towns, and surfing. In those two the scene is painted around the HP
displays and above the text box, which keep their white background; with the
HUD and text box moved off-screen (Kanto Gear) it fills the whole field. **BATTLE BACKGROUNDS** chooses the set, live:

- **OFF**: the game's own backgrounds.
- **SHOWDOWN** (default): Pokémon Showdown's painted scenes, with its
  stadium arenas for gyms, the Elite Four, the champion and the Battle Frontier.
- **ESSENTIALS DS**: the Pokémon Essentials battle backgrounds, DS style, with
  platforms placed where the game stands its Pokémon; a separate room for each
  Elite Four member and the champion.
- **GEN 3 FRLG/EMERALD**: the backgrounds of your FireRed/LeafGreen import
  (else Emerald/Ruby/Sapphire), with their platforms, in Red/Blue/Yellow and
  Gold/Silver/Crystal (in the Gen 3 games this is their own set).
- **GEN 4 PLATINUM**: the battle backgrounds of your Platinum dump, in the
  time of day of your clock (day, evening, night); one scene serves several
  areas (one for every gym, one for each Elite Four room), with Platinum's
  own platforms under each Pokémon.
- **GEN 5 BLACK/WHITE**: the 3D battle scenes of your Black/White dump (the
  same optional import as the GEN 5 trainers), rendered once per scene from
  the game's own models with the single-battle camera, with each platform
  placed under its Pokémon. **GEN 5 SEASON** picks the season of the routes
  and tall grass (spring by default, or following the month like the game).

Every set covers every battle type in both Ruby/Sapphire/Emerald (23) and
FireRed/LeafGreen (20); where a set has no dedicated scene, one scene is
reused for the group (one gym scene for every gym, one league room for the
Elite Four).

All sets are wider than the game (the GEN 3 and GEN 4 sets are mirrored outward
to fill the bars), so **FILL 16:9 BARS** (on by default) shows
the rest of the real image around the game frame and the battle fills a
16:9 screen. The image is drawn underneath the game frame, sized from the
renderer's own frame placement, so it lines up with any scale mode and with
or without Kanto Gear (including Full Gear on a dual-screen handheld).
SHOWDOWN has no platforms (Pokémon stand on the scenery).

In Red/Blue/Yellow and Gold/Silver/Crystal, **SEE-THROUGH HUD** (on by
default) lets the background show behind the HP boxes: the white paper the
game prints names, levels and HP bars on is keyed out, while the HP and EXP
bars stay solid. Turn it off for the classic white boxes.

## Battle transitions

With battle backgrounds on, battles start with a full-screen 16:9 transition
(Pokémon Essentials masks). It is never random: it follows the transition the
game itself picked.

- FireRed/LeafGreen/Ruby/Sapphire/Emerald: each of the game's regular
  transitions has its own mask (wild or trainer, weaker or stronger opponent,
  outdoors, cave, dark cave or water). Special transitions keep the game's own:
  Groudon, Kyogre, Rayquaza, the Regis, Elite Four and champion mugshots,
  Teams Aqua and Magma, and the Battle Frontier.
- Red/Blue/Yellow and Gold/Silver/Crystal: the big moments get the fancier
  transitions: legendaries (the birds, Mewtwo, Mew, the beasts, Lugia, Ho-Oh,
  Celebi) a flower, the Elite Four, champion and Red on Mt. Silver hexagons,
  gym leaders sparkles, the rival, Giovanni and the Rocket executives bubbles.
  Every other battle gets a simpler one, from the same facts these games use
  (trainer or wild, stronger opponent, cave/dungeon).

It covers the whole playfield (not a Kanto Gear panel), holds black until the
battle's first frame and then fades into the battle. **BATTLE TRANSITIONS**
turns it off; with BATTLE BACKGROUNDS set to OFF it never plays.

## Use

Open the mod manager (F10) → Sprite Styles → **SPRITE STYLE**. Changes apply
immediately, even mid-battle. In Red/Blue/Yellow and Gold/Silver/Crystal a
new trainer sprite shows from the next battle, because those games load the
trainer picture when a battle starts. **ANIMATION** turns the Pokémon
animation off (first frame only). **ANIMATION PAUSE** (default MEDIUM, 3 s;
also NONE, SHORT 1.5 s, LONG 6 s) rests the Gen 2, 3 and 4 styles on their
first frame between animations, since those games played them once on entry.
Gen 5 keeps looping continuously, as in Black/White.

- Red / Blue / Yellow and Gold / Silver / Crystal: battle sprites.
- FireRed / LeafGreen / Ruby / Sapphire / Emerald: battle sprites, plus the
  summary, Pokédex and other screens that show the Pokémon's picture.

Sprites sit in the game's own picture box, so positioning, send-out, faint,
substitute and move animations all stay the game's own. Large art is scaled
down to fit the box.

## With other sprite mods

Kanto in Motion and other battle-sprite mods draw over the same pictures, and
on Gen 3 KIM draws its own HD Pokémon on top, hiding Sprite Styles. Turn their
battle sprites off (KIM: BATTLE SPRITES → OFF, MENU SPRITES → VANILLA) or
disable them while using Sprite Styles.

## Sharing

The mod contains code, the battle backgrounds from Pokémon Showdown, and the
Pokémon Essentials backgrounds and transition masks, but no Pokémon or
trainer sprites and nothing extracted from a ROM.

**Before sharing, delete the `baseroms` folder inside `sprite_styles`** if
you imported Platinum or Black/White: that's where the launcher keeps your
copies of the dumps.
(Replacing the mod folder with a new version also removes it, so you'd
import them again.)

## Credits

Battle backgrounds: Pokémon Showdown's battle backgrounds
(https://play.pokemonshowdown.com/fx/). ESSENTIALS DS and the battle
transitions: Pokémon Essentials' battlebacks and transition masks (Maruno and
the Essentials contributors), via the Pokémon Tectonic team's Essentials
repository.

Pokémon and trainer sprites, and the GEN 3 / GEN 4 backgrounds, are read
from your own imported games at run time.
Pokémon and all artwork © Nintendo / Creatures Inc. / GAME FREAK inc. For
personal, non-commercial use. No ownership is claimed.

GEN 4 decoding and the animation engine port follow the pret/pokeplatinum
decompilation (https://github.com/pret/pokeplatinum); Gen 3 trainer picture
ids follow pret/pokeemerald and pret/pokefirered. GEN 5 trainers are read
with Gen1Recomp's own Black/White decoders.

Based on the Pokemon Gen 1 Recompilation Project by BOIS CLUB GAMES, LLC
(https://github.com/bryanthaboi/gen1recomp).
