-- Gen 3 battle terrain key -> background file in assets/backgrounds/<pack>/.
-- Keys are the engine's terrain sheet names (rse = Ruby/Sapphire/Emerald,
-- frlg = FireRed/LeafGreen).  Every key of both families is covered; where a
-- set has no dedicated scene, one scene is reused for the whole group (one
-- gym scene for every gym, one league room for the Elite Four, ...).
return {
  -- Pokemon Showdown's painted scenes, plus its stadium arenas for the league
  showdown = {
    rse = {
      grass = "meadow", long_grass = "forest", sand = "beach", underwater = "deepsea",
      water = "beachshore", pond = "river", mountain = "mountain", cave = "dampcave",
      building = "city", plain = "route",
      gym = "spl", leader = "spl",
      sidney = "npa", phoebe = "npa", glacia = "npa", drake = "npa", champion = "wcop",
      frontier = "scl",
      magma = "volcanocave", groudon = "volcanocave", aqua = "dampcave", kyogre = "deepsea",
      rayquaza = "space",
    },
    frlg = {
      grass = "meadow", long_grass = "forest", sand = "beach", underwater = "deepsea",
      water = "beachshore", pond = "river", mountain = "mountain", cave = "dampcave",
      building = "city", plain = "route",
      gym = "spl", leader = "spl", link = "scl", indoor_1 = "city", indoor_2 = "city",
      lorelei = "npa", bruno = "npa", agatha = "npa", lance = "npa", champion = "wcop",
    },
  },
  -- Pokemon Essentials battle backgrounds (512x288), with platforms
  essentials = {
    rse = {
      grass = "field", long_grass = "forest", sand = "sand", underwater = "underwater",
      water = "water", pond = "water", mountain = "rocky", cave = "cave1",
      building = "indoor1", plain = "city",
      gym = "indoor2", leader = "indoor2",
      sidney = "elite1", phoebe = "elite4", glacia = "elite2", drake = "elite3", champion = "champion1",
      frontier = "champion2",
      magma = "cave2", groudon = "cave2", aqua = "cave3", kyogre = "underwater",
      rayquaza = "distortion",
    },
    frlg = {
      grass = "field", long_grass = "forest", sand = "sand", underwater = "underwater",
      water = "water", pond = "water", mountain = "rocky", cave = "cave1",
      building = "indoor1", plain = "city",
      gym = "indoor2", leader = "indoor2", link = "indoor3", indoor_1 = "indoor1", indoor_2 = "indoor3",
      lorelei = "elite5", bruno = "elite6", agatha = "elite8", lance = "elite7", champion = "champion1",
    },
  },
  -- Your own games (lib/scenes.lua): FireRed/LeafGreen terrains (else
  -- Emerald/Ruby/Sapphire) by terrain key; in Gen 3 games this set is the
  -- game's own backgrounds
  gen3 = {
    frlg = {
      grass = "grass", long_grass = "long_grass", sand = "sand", underwater = "underwater",
      water = "water", pond = "pond", mountain = "mountain", cave = "cave",
      building = "building", plain = "plain",
      gym = "gym", leader = "leader", link = "link", indoor_1 = "indoor_1", indoor_2 = "indoor_2",
      lorelei = "lorelei", bruno = "bruno", agatha = "agatha", lance = "lance", champion = "champion",
    },
  },
  -- Platinum battle backgrounds by index (pokeplatinum
  -- include/constants/battle/backgrounds.h): 0 plain, 1 water, 2 city,
  -- 3 forest, 4 mountain, 5 snow, 6-8 indoors, 9-11 caves, 12-16 Aaron,
  -- Bertha, Flint, Lucian, Cynthia, 17 Distortion World, 18 Battle Tower
  gen4 = {
    rse = {
      grass = "0", long_grass = "3", sand = "0", underwater = "1",
      water = "1", pond = "1", mountain = "4", cave = "9",
      building = "6", plain = "2",
      gym = "7", leader = "7",
      sidney = "12", phoebe = "13", glacia = "14", drake = "15", champion = "16",
      frontier = "18",
      magma = "10", groudon = "10", aqua = "11", kyogre = "1",
      rayquaza = "17",
    },
    frlg = {
      grass = "0", long_grass = "3", sand = "0", underwater = "1",
      water = "1", pond = "1", mountain = "4", cave = "9",
      building = "6", plain = "2",
      gym = "7", leader = "7", link = "18", indoor_1 = "6", indoor_2 = "8",
      lorelei = "12", bruno = "13", agatha = "14", lance = "15", champion = "16",
    },
  },
  -- Black/White 3D scenes (lib/blackwhite.lua) by batt_bg number; each on
  -- its own batt_stage platform ("bg/stage" picks another: 22 / 23 are the
  -- grass tufts of tall and dark grass), seasonal sets follow GEN 5 SEASON:
  -- 01 field, 02 route (seasons), 03 pale ground + tree line, 04 sandy
  -- path + trees (seasons), 05 cave, 06 night, 07 mint meadow, 08 dirt +
  -- mountains, 09 water, 10 desert, 11 beach, 14 fog/stone, 15 glowing
  -- night sky, 16 overcast, 17 red sky, 18 bright hall, 19 dark hall,
  -- 20 grey hall, 21 fire
  gen5 = {
    rse = {
      grass = "02/22", long_grass = "02/23", sand = "10", underwater = "09",
      water = "09", pond = "09", mountain = "08", cave = "05",
      building = "20", plain = "01",
      gym = "18", leader = "18",
      sidney = "19", phoebe = "14", glacia = "16", drake = "17", champion = "21",
      frontier = "18",
      magma = "21", groudon = "21", aqua = "09", kyogre = "09",
      rayquaza = "15",
    },
    frlg = {
      grass = "02/22", long_grass = "02/23", sand = "10", underwater = "09",
      water = "09", pond = "09", mountain = "08", cave = "05",
      building = "20", plain = "01",
      gym = "18", leader = "18", link = "18", indoor_1 = "20", indoor_2 = "18",
      lorelei = "16", bruno = "17", agatha = "19", lance = "21", champion = "15",
    },
  },
}
