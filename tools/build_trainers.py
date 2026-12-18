#!/usr/bin/env python3
"""Writes sprite_styles/data/trainers.lua: which trainer picture of each
source game stands in for each trainer.

No art is produced or shipped: the mod reads every picture at run time from
the player's own imports (Gen 1 Red/Blue/Yellow, Gen 2 Crystal/Gold/Silver,
Gen 3 FireRed/LeafGreen/Emerald/Ruby/Sapphire caches) or dumps (Platinum,
Black/White).

Vocabulary: a "base" names one trainer look (e.g. "brock", "acetrainerf").
`classes` maps the running game's trainer class key to bases (best first,
"|f" starts the female list), `named` lists characters matched by name on
Gen 3, and `sources` maps base -> picture id for each source game.

Usage: build_trainers.py <classes_block.lua> <out trainers.lua>
"""
import sys

BLOCK, OUT = sys.argv[1], sys.argv[2]

# Gen 1: pokered gfx/trainers/<imageBase>.png, as Gen1Recomp's importer names them
GEN1 = {
    "youngster": "youngster", "bugcatcher": "bugcatcher", "lass": "lass", "sailor": "sailor",
    "jrtrainer": "jr.trainerm", "jrtrainerf": "jr.trainerf", "camper": "jr.trainerm",
    "picnicker": "jr.trainerf", "pokemaniac": "pokemaniac", "supernerd": "supernerd",
    "hiker": "hiker", "biker": "biker", "burglar": "burglar", "engineer": "engineer",
    "worker": "engineer", "fisherman": "fisher", "swimmer": "swimmer", "swimmerm": "swimmer",
    "cueball": "cueball", "roughneck": "cueball", "gambler": "gambler", "beauty": "beauty",
    "psychic": "psychic", "rocker": "rocker", "guitarist": "rocker", "juggler": "juggler",
    "tamer": "tamer", "birdkeeper": "birdkeeper", "blackbelt": "blackbelt",
    "blue": "rival3", "blue1": "rival1", "blue2": "rival2", "oak": "prof.oak",
    "scientist": "scientist", "giovanni": "giovanni", "rocket": "rocket",
    "rocketgrunt": "rocket", "teamrocketgruntm": "rocket", "acetrainer": "cooltrainerm",
    "acetrainerf": "cooltrainerf", "bruno": "bruno", "brock": "brock", "misty": "misty",
    "ltsurge": "lt.surge", "erika": "erika", "koga": "koga", "blaine": "blaine",
    "sabrina": "sabrina", "gentleman": "gentleman", "lorelei": "lorelei",
    "channeler": "channeler", "medium": "channeler", "agatha": "agatha", "lance": "lance",
}

# Gen 2: pokecrystal trainer class -> battle/trainers/<class lower>.png
GEN2 = {
    "falkner": "FALKNER", "whitney": "WHITNEY", "bugsy": "BUGSY", "morty": "MORTY",
    "pryce": "PRYCE", "jasmine": "JASMINE", "chuck": "CHUCK", "clair": "CLAIR",
    "silver": "RIVAL1", "oak": "POKEMON_PROF", "will": "WILL", "bruno": "BRUNO",
    "karen": "KAREN", "koga": "KOGA", "lance": "CHAMPION", "brock": "BROCK", "misty": "MISTY",
    "ltsurge": "LT_SURGE", "scientist": "SCIENTIST", "erika": "ERIKA", "youngster": "YOUNGSTER",
    "schoolboy": "SCHOOLBOY", "schoolkid": "SCHOOLBOY", "birdkeeper": "BIRD_KEEPER",
    "lass": "LASS", "janine": "JANINE", "acetrainer": "COOLTRAINERM",
    "acetrainerf": "COOLTRAINERF", "beauty": "BEAUTY", "pokemaniac": "POKEMANIAC",
    "rocketgrunt": "GRUNTM", "teamrocketgruntm": "GRUNTM", "rocket": "GRUNTM",
    "gentleman": "GENTLEMAN", "skier": "SKIER", "skierf": "SKIER", "teacher": "TEACHER",
    "sabrina": "SABRINA", "bugcatcher": "BUG_CATCHER", "fisherman": "FISHER",
    "swimmerm": "SWIMMERM", "swimmer": "SWIMMERM", "swimmerf": "SWIMMERF", "sailor": "SAILOR",
    "supernerd": "SUPER_NERD", "guitarist": "GUITARIST", "rocker": "GUITARIST",
    "hiker": "HIKER", "biker": "BIKER", "blaine": "BLAINE", "burglar": "BURGLAR",
    "firebreather": "FIREBREATHER", "kindler": "FIREBREATHER", "juggler": "JUGGLER",
    "blackbelt": "BLACKBELT_T", "rocketexecutive": "EXECUTIVEM", "psychic": "PSYCHIC_T",
    "picnicker": "PICNICKER", "camper": "CAMPER", "rocketexecutivef": "EXECUTIVEF",
    "sage": "SAGE", "medium": "MEDIUM", "channeler": "MEDIUM", "boarder": "BOARDER",
    "pokefan": "POKEFANM", "kimonogirl": "KIMONO_GIRL", "twins": "TWINS",
    "pokefanf": "POKEFANF", "red": "RED", "blue": "BLUE", "officer": "OFFICER",
    "policeman": "OFFICER", "rocketgruntf": "GRUNTF", "teamrocketgruntf": "GRUNTF",
    "eusine": "MYSTICALMAN",
}

# Gen 3 trainer pic ids (gTrainerFrontPicTable order).
# Emerald: pokeemerald include/constants/trainers.h
EMERALD = {
    "hiker": 0, "teamaquagruntm": 1, "pokemonbreederf": 2, "acetrainer": 3, "birdkeeper": 4,
    "collector": 5, "teamaquagruntf": 6, "swimmerm": 7, "swimmer": 7, "teammagmagruntm": 8,
    "expert": 9, "matt": 10, "blackbelt": 11, "shelly": 12, "archie": 13, "hexmaniac": 14,
    "aromalady": 15, "ruinmaniac": 16, "interviewers": 17, "tuberf": 18, "tuber": 19,
    "acetrainerf": 20, "lady": 21, "beauty": 22, "richboy": 23, "expertf": 24,
    "pokemaniac": 25, "teammagmagruntf": 26, "guitarist": 27, "rocker": 27, "kindler": 28,
    "firebreather": 28, "camper": 29, "picnicker": 30, "bugmaniac": 31, "pokemonbreeder": 32,
    "psychic": 33, "psychicf": 34, "gentleman": 35, "sidney": 36, "phoebe": 37, "glacia": 38,
    "drake": 39, "roxanne": 40, "brawly": 41, "wattson": 42, "flannery": 43, "norman": 44,
    "winona": 45, "tateandliza": 46, "tate": 46, "liza": 46, "juan": 47, "schoolkid": 48,
    "schoolboy": 48, "schoolkidf": 49, "srandjr": 50, "pokefan": 51, "pokefanf": 52,
    "youngster": 53, "wallace": 54, "fisherman": 55, "dragontamer": 62, "ninjaboy": 63,
    "battlegirl": 64, "parasollady": 65, "swimmerf": 66, "twins": 67, "sailor": 68,
    "tabitha": 69, "courtney": 26, "wally": 70, "brendan": 71, "may": 72, "bugcatcher": 73,
    "pokemonranger": 74, "pokemonrangerf": 75, "maxie": 76, "lass": 77, "youngcouple": 78,
    "oldcouple": 79, "sisandbro": 80, "steven": 81, "anabel": 82, "tucker": 83,
    "spenser": 84, "greta": 85, "noland": 86, "lucy": 87, "brandon": 88, "red": 89, "leaf": 90,
}
# FireRed / LeafGreen: pokefirered include/constants/trainers.h (Kanto pics, 82+)
FRLG_KANTO = {
    "youngster": 82, "bugcatcher": 83, "lass": 84, "sailor": 85, "camper": 86, "jrtrainer": 86,
    "picnicker": 87, "jrtrainerf": 87, "pokemaniac": 88, "supernerd": 89, "hiker": 90,
    "biker": 91, "burglar": 92, "engineer": 93, "worker": 93, "fisherman": 94, "swimmerm": 95,
    "swimmer": 95, "cueball": 96, "roughneck": 96, "gamer": 97, "gambler": 97, "beauty": 98,
    "swimmerf": 99, "psychic": 100, "rocker": 101, "guitarist": 101, "juggler": 102,
    "tamer": 103, "birdkeeper": 104, "blackbelt": 105, "blue1": 106, "scientist": 107,
    "giovanni": 108, "rocketgrunt": 109, "teamrocketgruntm": 109, "rocket": 109,
    "acetrainer": 110, "acetrainerf": 111, "lorelei": 112, "bruno": 113, "agatha": 114,
    "lance": 115, "brock": 116, "misty": 117, "ltsurge": 118, "erika": 119, "koga": 120,
    "blaine": 121, "sabrina": 122, "gentleman": 123, "blue2": 124, "blue": 125,
    "channeler": 126, "medium": 126, "twins": 127, "coolcouple": 128, "youngcouple": 129,
    "crushkin": 130, "sisandbro": 131, "oak": 132, "red": 135, "leaf": 136,
    "rocketgruntf": 137, "teamrocketgruntf": 137, "psychicf": 138, "crushgirl": 139,
    "tuberf": 140, "pokemonbreederf": 141, "pokemonbreeder": 141, "pokemonranger": 142,
    "pokemonrangerf": 143, "aromalady": 144, "ruinmaniac": 145, "lady": 146, "painter": 147,
}
# Ruby / Sapphire: the RS pics FireRed keeps at 0..81 are in Ruby's own order
RS = {
    "archie": 0, "teamaquagruntm": 1, "teamaquagruntf": 2, "aromalady": 3, "ruinmaniac": 4,
    "interviewers": 5, "tuberf": 6, "tuber": 7, "acetrainer": 8, "acetrainerf": 9,
    "hexmaniac": 10, "lady": 11, "beauty": 12, "richboy": 13, "pokemaniac": 14,
    "swimmerm": 15, "swimmer": 15, "blackbelt": 16, "guitarist": 17, "rocker": 17,
    "kindler": 18, "firebreather": 18, "camper": 19, "bugmaniac": 20, "psychic": 21,
    "psychicf": 22, "gentleman": 23, "sidney": 24, "phoebe": 25, "roxanne": 26, "brawly": 27,
    "tateandliza": 28, "tate": 28, "liza": 28, "schoolkid": 29, "schoolboy": 29,
    "schoolkidf": 30, "srandjr": 31, "pokefan": 32, "pokefanf": 33, "expert": 34,
    "expertf": 35, "youngster": 36, "steven": 37, "fisherman": 38, "dragontamer": 45,
    "birdkeeper": 46, "ninjaboy": 47, "battlegirl": 48, "parasollady": 49, "swimmerf": 50,
    "picnicker": 51, "twins": 52, "sailor": 53, "collector": 54, "wally": 55, "brendan": 56,
    "may": 57, "pokemonbreeder": 58, "pokemonbreederf": 59, "pokemonranger": 60,
    "pokemonrangerf": 61, "maxie": 62, "teammagmagruntm": 63, "teammagmagruntf": 64,
    "lass": 65, "bugcatcher": 66, "hiker": 67, "youngcouple": 68, "oldcouple": 69,
    "sisandbro": 70, "matt": 71, "shelly": 72, "tabitha": 73, "courtney": 74, "wattson": 75,
    "flannery": 76, "norman": 77, "winona": 78, "wallace": 79, "glacia": 80, "drake": 81,
}

# Gen 4: Platinum trainer class (pokeplatinum generated/trainer_classes.txt
# order); trfgra.narc holds 5 members per class, front_scan.NCGR at +4.
PT_CLASSES = open(sys.argv[3]).read().split() if len(sys.argv) > 3 else None
PLATINUM_BY_CLASS = {
    "youngster": "YOUNGSTER", "lass": "LASS", "camper": "CAMPER", "jrtrainer": "CAMPER",
    "picnicker": "PICNICKER", "jrtrainerf": "PICNICKER", "bugcatcher": "BUG_CATCHER",
    "aromalady": "AROMA_LADY", "twins": "TWINS", "hiker": "HIKER", "battlegirl": "BATTLE_GIRL",
    "fisherman": "FISHERMAN", "blackbelt": "BLACK_BELT", "painter": "ARTIST",
    "pokemonbreeder": "BREEDER_MALE", "pokemonbreederf": "BREEDER_FEMALE",
    "pokefan": "POKEFAN_MALE", "pokefanf": "POKEFAN_FEMALE", "youngcouple": "YOUNG_COUPLE",
    "acetrainer": "ACE_TRAINER_MALE", "acetrainerf": "ACE_TRAINER_FEMALE",
    "expert": "VETERAN", "ninjaboy": "NINJA_BOY", "dragontamer": "DRAGON_TAMER",
    "birdkeeper": "BIRD_KEEPER", "richboy": "RICH_BOY", "lady": "LADY",
    "gentleman": "GENTLEMAN", "beauty": "BEAUTY", "collector": "COLLECTOR",
    "policeman": "POLICEMAN", "officer": "POLICEMAN", "pokemonranger": "RANGER_MALE",
    "pokemonrangerf": "RANGER_FEMALE", "scientist": "SCIENTIST", "swimmer": "SWIMMER_MALE",
    "swimmerm": "SWIMMER_MALE", "swimmerf": "SWIMMER_FEMALE", "tuber": "TUBER_MALE",
    "tuberf": "TUBER_FEMALE", "sailor": "SAILOR", "sisandbro": "SIS_AND_BRO",
    "ruinmaniac": "RUIN_MANIAC", "psychic": "PSYCHIC_MALE", "psychicf": "PSYCHIC_FEMALE",
    "guitarist": "GUITARIST", "rocker": "GUITARIST", "skier": "SKIER_MALE",
    "skierf": "SKIER_FEMALE", "roughneck": "ROUGHNECK", "cueball": "ROUGHNECK",
    "biker": "ROUGHNECK", "juggler": "CLOWN", "worker": "WORKER", "engineer": "WORKER",
    "schoolkid": "SCHOOL_KID_MALE", "schoolboy": "SCHOOL_KID_MALE",
    "schoolkidf": "SCHOOL_KID_FEMALE", "parasollady": "PARASOL_LADY",
    "interviewers": "INTERVIEWERS", "oldcouple": "BELLE_AND_PA",
}

# Gen 5: Black/White /a/0/7/2 sprite group (= trainer class for 0..46,
# class - 1 for 48..91; classes 47, 92-99 and 101 have no sprite)
BW = {
    "youngster": 2, "lass": 3, "schoolkid": 4, "schoolboy": 4, "schoolkidf": 5, "teacher": 13,
    "twins": 16, "pokemonbreeder": 17, "pokemonbreederf": 18, "pokemonranger": 24,
    "pokemonrangerf": 25, "worker": 26, "engineer": 26, "camper": 27, "jrtrainer": 27,
    "picnicker": 28, "jrtrainerf": 28, "fisherman": 29, "guitarist": 30, "rocker": 30,
    "juggler": 32, "painter": 33, "psychic": 35, "psychicf": 36, "richboy": 41, "lady": 42,
    "acetrainer": 49, "acetrainerf": 48, "blackbelt": 50, "scientist": 51, "roughneck": 56,
    "cueball": 56, "pokefan": 58, "pokefanf": 59, "battlegirl": 63, "parasollady": 64,
    "expert": 69, "expertf": 70, "biker": 71, "hiker": 73, "gentleman": 75,
    "swimmer": 83, "swimmerm": 83, "swimmerf": 84, "policeman": 85, "officer": 85,
}


def lua_table(d, indent):
    rows = []
    for k in sorted(d):
        v = d[k]
        v = '"%s"' % v if isinstance(v, str) else str(v)
        rows.append('%s = %s' % (k, v))
    out, line = [], indent
    for r in rows:
        if len(line) + len(r) + 2 > 100:
            out.append(line.rstrip())
            line = indent
        line += r + ", "
    out.append(line.rstrip())
    return "{\n" + "\n".join(out) + "\n" + indent[:-2] + "}"


def main():
    platinum = {}
    if PT_CLASSES:
        index = {c.replace("TRAINER_CLASS_", ""): i for i, c in enumerate(PT_CLASSES)}
        for base, cls in PLATINUM_BY_CLASS.items():
            platinum[base] = index[cls]
    block = open(BLOCK).read()
    lua = ["-- generated by tools/build_trainers.py; do not edit",
           "-- No pictures here: base -> picture id in each source game, read at run time",
           "-- from the player's own imports and dumps.", "return {", block.rstrip(), "  sources = {"]
    lua.append("    gen1 = %s," % lua_table(GEN1, "      "))
    lua.append("    gen2 = %s," % lua_table(GEN2, "      "))
    lua.append("    emerald = %s," % lua_table(EMERALD, "      "))
    lua.append("    frlg = %s," % lua_table(FRLG_KANTO, "      "))
    lua.append("    rs = %s," % lua_table(RS, "      "))
    lua.append("    platinum = %s," % lua_table(platinum, "      "))
    lua.append("    bw = %s," % lua_table(BW, "      "))
    lua += ["  },", "}", ""]
    open(OUT, "w").write("\n".join(lua))


if __name__ == "__main__":
    main()
