# Changelog

## 3.4.9
- Hotfix for 3.4.8's SEE-THROUGH HUD: on some devices (Android handhelds) the battle HUD, the Pokemon and the text box went missing on alternate frames, so sprites flickered and parts of the HUD disappeared. The see-through HUD is now drawn directly on screen instead of through an off-screen picture. Still on by default.

## 3.4.8
- Gold/Silver/Crystal and Red/Blue/Yellow with battle backgrounds: the HP boxes no longer sit on white rectangles. The white paper behind the names, levels and HP bars is now see-through, so the background shows all around them; the HP and EXP bars themselves stay solid.
- New SEE-THROUGH HUD option (on by default). OFF brings back the classic white boxes.

## 3.4.7
- GEN 4 PLATINUM and GEN 5 BLACK/WHITE backgrounds in FireRed/LeafGreen/Ruby/Sapphire/Emerald: your own Pokemon now stands in the middle of its platform. The platform was drawn 8 px left of and 12 px above the spot where the game puts your Pokemon's feet, so it looked off-centre (the opponent's side was already right).

## 3.4.6
- Sharper shrunk sprites: trainers and Pokemon bigger than the game's picture box (Gen 4/5 trainers such as the Lass, big Gen 4/5 Pokemon) were shrunk by blending pixels, which blurred faces and outlines. They now keep whole source pixels, so eyes, faces and outlines stay crisp.
- New SHRUNK SPRITES option: SHARP (default, the above) or SMOOTH (the old blended look).

## 3.4.5
- GEN 5 trainers never appeared (every game kept its own trainers): Black/White's trainer pictures have a stale size in their header that the game's decoder rejected. All 95 Black/White trainer sprites now load.
- GEN 2 trainers (and GEN 1) no longer show a white square behind them in other games: the white backdrop around the trainer is now transparent, while white inside the drawing (eyes, clothes) stays.

## 3.4.4
- GEN 5 SEASON in FireRed/LeafGreen/Ruby/Sapphire/Emerald: after changing the season, the game frame kept the scene of the old season while the 16:9 bars showed the new one. Both now follow the option.

## 3.4.3
- GEN 5 BLACK/WHITE: tall grass uses Black/White's grass-tuft platform and long grass / forests its dark-grass one, on the green route scene (no more grey ground).
- GEN 5 BLACK/WHITE: Pokemon line up with the platform's raised top instead of the ground under it (1-2 px).

## 3.4.2
- GEN 4 PLATINUM: the opponent's platform was missing on grass scenes (the wrong picture was read); fixed.

## 3.4.1
- GEN 4 PLATINUM backgrounds now have their platforms: Platinum's own terrain sprites for each scene (grass, water, path, rocks, snow, indoors, caves, each Elite Four room, Distortion World, Battle Tower), in the time of day of your clock, under each Pokemon.
- New GEN 5 SEASON option (default SPRING). 3.4.0 followed Black/White's month cycle, which made December winter: the routes and tall grass came out white/grey. FOLLOW THE MONTH keeps that behaviour.

## 3.4.0
- New BATTLE BACKGROUNDS set: GEN 5 BLACK/WHITE. The 3D battle scenes of your Black/White dump (the optional import added in 3.3.0) are rendered by the mod from the game's own models and textures, with the game's single-battle camera, mapped to every area in every game and wide enough for the 16:9 bars. Each platform is drawn on its own, under the spot where the game stands that Pokemon. Seasonal scenes follow the month like Black/White.

## 3.3.0
- No trainer art ships with the mod any more: trainer sprites are read from your own games, like the Pokemon sprites (Red/Blue/Yellow, Crystal/Gold/Silver, FireRed/LeafGreen/Emerald/Ruby/Sapphire imports, your Platinum dump, and a new optional Black/White dump import).
- New TRAINER STYLE option (replaces TRAINER SPRITES): SAME AS SPRITE STYLE, OFF, or any generation on its own. Trainers a game has no sprite for keep the game's own art.
- New BATTLE BACKGROUNDS sets: GEN 3 FRLG/EMERALD (your FireRed/LeafGreen or Emerald backgrounds, in Red/Blue/Yellow and Gold/Silver/Crystal) and GEN 4 PLATINUM (your Platinum dump's backgrounds, following your clock's time of day), mapped to every area and filling the 16:9 bars.
- Gold/Silver/Crystal: the rival is matched as Silver, not Blue.

## 3.2.8
- Gold/Silver/Crystal: with FILL 16:9 BARS on, the wide background no longer covers the battle (the Pokemon vanished behind it). Crystal paints the bars after its battle frame, so they are now drawn only around the frame, lined up with it.

## 3.2.7
- Red/Blue/Yellow: with the game's text box hidden by another mod (modern UI, Kanto Gear), the battle background now reaches the bottom of the screen instead of leaving a white bar where the text box used to be.

## 3.2.6
- Real fix for the Gen 3 background fights: the game caches one draw rectangle per background, sized from the first picture it sees. Sprite Styles' scenes were 240x160 and the game's own 256x256, so whichever came first squashed (OFF: black bar) or zoomed (sets: "window" look) the other. Scenes now come in the game's own picture size; both work together, in any order.

## 3.2.5
- Backgrounds OFF (Gen 3): every all-black row of the game's own background is now filled from the picture row above it, wherever the game left it black, instead of only the bottom 48 rows.

## 3.2.4
- FireRed/LeafGreen/Ruby/Sapphire/Emerald: the 16:9 background is now placed from where the game frame is actually drawn on screen (measured every frame), so it lines up in every Kanto Gear layout; the ground fill with backgrounds OFF stays.

## 3.2.3
- The ground fill under the game's own Gen 3 backgrounds is now baked into a copy of the background itself, so it shows on every draw path (and during the intro slide) alongside the 3.2.2 16:9 alignment fix.

## 3.2.2
- FireRed/LeafGreen/Ruby/Sapphire/Emerald: the 16:9 background now lines up when the game draws its frame through its own presenter (e.g. Kanto Gear layouts), instead of showing a second, bigger copy behind the game window.

## 3.2.1
- FireRed/LeafGreen/Ruby/Sapphire/Emerald with the game's own backgrounds: the black area the GBA kept under the text box is filled with the ground, so moving the text box off screen (Kanto Gear Full Gear / companion) no longer leaves a black bar.

## 3.2.0
- New GEN 1 RED/BLUE and GEN 1 YELLOW styles, read from your Red/Blue or Yellow import, coloured with each species' Super Game Boy palette; back sprites at 2x like the originals.

## 3.1.0
- GEN 4 PLATINUM is back, read from your own Platinum dump (optional import of this mod in the launcher's mod manager); covers #1–493, front and back, normal and shiny.
- GEN 4 animations are Platinum's own: frame sequences and the 143 movement scripts, run by a port of the game's animation engine (pret/pokeplatinum).
- The private Gen 4 Pack is no longer needed.

## 3.0.0
- No Pokémon sprites ship with the mod any more. GEN 2 reads your Crystal (or Gold/Silver) import, GEN 3 your Emerald (or Ruby/Sapphire) import, GEN 5 the launcher's Black/White importer.
- GEN 2 animations now run Crystal's own frontpic scripts; GEN 3 animations run Gen1Recomp's Emerald animation code (jumps, stretches, spins), in every game.
- GEN 5 now covers #1–649.
- GEN 6 X/Y Pokémon style, GEN 6 XY/ORAS backgrounds and Gen 6 trainer sprites removed.
- GEN 4 PLATINUM moved to the private "Sprite Styles: Gen 4 Pack" add-on.
- Picking the running game's own style (GEN 2 in Crystal, GEN 3 in Emerald) keeps its native sprites and animations.

## 2.4.0
- FireRed/LeafGreen/Ruby/Sapphire/Emerald: every style sprite stands on the original picture's feet row and centre, so the game's per-species placement puts it on the platform (small Pokemon were up to ~10 px too low).

## 2.3.0
- ANIMATION PAUSE: Gen 2/3/4 styles rest on their first frame between animations (default 3 s) instead of looping non-stop.

## 2.2.0
- Red/Blue/Yellow and Gold/Silver/Crystal: fancier transitions for legendaries, the Elite Four/champion/Red, gym leaders, and the rival/Giovanni/Rocket executives; simpler ones for everything else.

## 2.1.0
- Battle transitions follow the game's own choice instead of a random pick; special transitions (legendaries, Elite Four, Aqua/Magma, Frontier) stay the game's own.

## 2.0.0
- 16:9 battle transitions (Pokémon Essentials masks) in every game while battle backgrounds are on; BATTLE TRANSITIONS option.

## 1.9.0
- Battle backgrounds and 16:9 fill for Red/Blue/Yellow and Gold/Silver/Crystal, picked from the map (E4 rooms, gyms, towers, forests, caves, buildings, routes, towns, surfing).

## 1.8.0
- New ESSENTIALS DS background set (Pokémon Essentials battlebacks, 16:9, with platforms).
- Every set now covers every Gen 3 battle type, reusing one scene per group (gyms, Elite Four, champion) where needed.

## 1.7.0
- Backgrounds trimmed to the two 16:9 sets (SHOWDOWN, GEN 6 XY/ORAS); DS STYLE, SCENIC and HGSS CLASSIC removed.
- The 16:9 background is drawn underneath the game frame using the renderer's real frame placement, fixing the doubled, mis-sized background (with or without Kanto Gear).

## 1.6.0
- New BATTLE BACKGROUNDS choices: SHOWDOWN and GEN 6 XY/ORAS, both fill 16:9 with real art.
- All images stored as lossless palette PNGs (smaller zip).

## 1.5.0
- Scenes continue their ground under the battlefield (Kanto Gear Full Gear no longer shows a smeared strip).
- FILL 16:9 BARS: extends the battle background into the letterbox for widescreen / dual-screen handhelds.

## 1.4.0
- BATTLE BACKGROUNDS is now a choice: OFF / SCENIC (Battle Backgrounds Patch FR) / DS STYLE (Arnie, CFRU) / HGSS CLASSIC (Ruki).

## 1.3.0
- Gen 3 battle backgrounds per terrain (Arnie / CFRU scenes from the LibertyTwins pack); BATTLE BACKGROUNDS option, applies live.

## 1.2.0
- Settings apply live (no restart); OFF restores the game's art immediately.
- Trainer sprites chosen per battle instead of patched at boot; Gen 3 trainers switch live.
- Gen 3 pictures wrap the engine once, so another sprite mod can no longer make the two wrap each other repeatedly.

## 1.1.0
- Trainer sprites in every style (named characters by name, others by class/gender); TRAINER SPRITES option.

## 1.0.0
- First release: Gen 2 Crystal, Gen 3 Emerald, Gen 4 Platinum, Gen 5 Black/White and Gen 6 X/Y styles for Gen 1, 2 and 3 games.
