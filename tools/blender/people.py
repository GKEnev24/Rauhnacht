"""Builds every character from MakeHuman (MPFB) bodies and clothes, plus fur, horns, carved masks and bells made here.

blender -b -P tools/blender/people.py -- [names]      writes game/assets/people/<name>.gltf
"""
import gzip
import math
import os
import sys
import time
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

sys.path.insert(0, str(Path(__file__).parent))
import dress
import skel

bpy.ops.wm.read_homefile(use_empty=True)
bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
from bl_ext.user_default.mpfb.services.exportservice import ExportService
from bl_ext.user_default.mpfb.services.faceservice import FaceService
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.targetservice import TargetService

DATA = Path(os.environ["BLENDER_USER_RESOURCES"]) / "extensions/.user/user_default/mpfb/data"
OUT = skel.GAME / "assets" / "people"
TMP = skel.TOOLS / "tmp" / "tex"
OUT.mkdir(parents=True, exist_ok=True)
TMP.mkdir(parents=True, exist_ok=True)

KEEP_FACE = ["viseme_aa", "viseme_E", "viseme_I", "viseme_O", "viseme_U", "viseme_PP", "viseme_FF", "viseme_SS", "viseme_DD", "eyeBlinkLeft", "eyeBlinkRight",
             "browDownLeft", "browDownRight", "browInnerUp", "jawOpen", "mouthSmileLeft", "mouthSmileRight", "mouthFrownLeft", "mouthFrownRight", "eyeWideLeft", "eyeWideRight", "noseSneerLeft", "noseSneerRight"]
GRIM = {"mouth-angles-down": .15}
both = lambda t, w: {f"{s}-{t}": w for s in "lr"}
# The common head has a long nose, small eyes and no lips. Everyone who is not meant to be hideous starts from these instead
FAIR_M = {"nose-scale-vert-decr": .45, "nose-scale-horiz-decr": .30, "nose-volume-decr": .40, "nose-point-width-decr": .35, "nose-flaring-decr": .3, "mouth-scale-horiz-incr": .25, "mouth-lowerlip-volume-incr": .40, "mouth-upperlip-volume-incr": .30,
          "chin-width-incr": .35, "chin-prominent-incr": .30, "chin-bones-incr": .25, "forehead-scale-vert-decr": .55, "head-scale-vert-decr": .15, "eyebrows-trans-up": .3, **both("eye-eyefold-up", .25), **both("eye-height2-incr", .2), **both("eye-scale-incr", .35), **both("cheek-bones-incr", .35), **both("cheek-volume-decr", .15)}
FAIR_W = {"nose-scale-vert-decr": .40, "nose-scale-horiz-decr": .45, "nose-volume-decr": .60, "nose-point-width-decr": .35, "nose-flaring-decr": .5, "nose-point-up": .20, "nose-hump-decr": .35, "mouth-lowerlip-volume-incr": .60, "mouth-upperlip-volume-incr": .60, "mouth-cupidsbow-incr": .3,
          "chin-width-decr": .35, "chin-bones-decr": .45, "chin-height-decr": .05, "head-oval": .45, "eyebrows-trans-up": .7, "eyebrows-angle-up": .9, "l-ear-scale-decr": .45, "r-ear-scale-decr": .45, **both("eye-eyefold-up", .4), **both("eye-height2-incr", .2), "forehead-scale-vert-decr": .55, **both("eye-scale-incr", .42), **both("cheek-bones-incr", .30), **both("cheek-volume-decr", .15), **both("eye-corner2-up", .2)}
# What makes each of the women herself, on top of that
HANNE = {**GRIM, "head-oval": .2, "head-rectangular": .45, "nose-scale-vert-decr": .1, "nose-hump-decr": 0, "nose-hump-incr": .35, "nose-point-up": 0, "chin-height-incr": .3, "chin-bones-decr": .6, "mouth-upperlip-volume-incr": .25, "mouth-lowerlip-volume-incr": .4,
         **both("cheek-bones-incr", .75), **both("cheek-volume-decr", .6), **both("cheek-inner-decr", .3), **both("eye-bag-incr", .45), **both("eye-scale-incr", .3), **both("eye-corner2-up", 0), **both("eye-corner2-down", .25)}
OTTILIE = {"mouth-angles-up": .2, "head-oval": 0, "head-round": .75, "head-fat-incr": .3, "chin-height-decr": .35, "chin-width-decr": .6, "chin-bones-decr": .8, "nose-point-up": .55, "nose-scale-vert-decr": .7, "nose-width3-incr": .3, "mouth-scale-horiz-incr": .35,
           **both("cheek-volume-decr", 0), **both("cheek-volume-incr", .45), **both("cheek-trans-up", .5), **both("eye-scale-incr", .5)}
GRETA = {"head-oval": 0, "head-invertedtriangular": .55, "chin-width-decr": .8, "chin-bones-decr": .8, "chin-triangle": .2, "nose-point-up": .2, "nose-scale-vert-decr": .4, "nose-width3-incr": .1, "mouth-scale-horiz-decr": .2, "mouth-upperlip-volume-incr": .8,
         "eyebrows-trans-up": .9, **both("eye-scale-incr", .75), **both("eye-corner2-up", .15), **both("cheek-bones-incr", .5), **both("cheek-volume-decr", .2)}
AGNES = {"head-oval": .9, "head-scale-horiz-decr": .3, "chin-width-decr": .6, "chin-bones-decr": .9, "nose-scale-horiz-decr": .75, "nose-scale-vert-decr": .15, "nose-point-up": .05, "nose-greek-incr": .3, "mouth-upperlip-volume-incr": .35, "mouth-lowerlip-volume-incr": .5, "mouth-scale-horiz-decr": .3,
         **both("eye-bag-incr", .3), **both("eye-scale-incr", .6), **both("cheek-bones-incr", .55), **both("cheek-volume-decr", .75), **both("cheek-inner-decr", .35), **both("eye-corner2-up", 0), **both("eye-corner2-down", .35)}
MARTA = {**GRIM, "head-oval": 0, "head-square": .35, "chin-width-decr": 0, "chin-bones-decr": 0, "chin-prominent-incr": .4, "nose-hump-decr": 0, "nose-hump-incr": .6, "nose-scale-horiz-decr": .2, "nose-scale-vert-decr": .15, "nose-point-up": 0, "nose-left-dilatation": 0, "asym-nose-1-l": .5,
         "mouth-scale-horiz-incr": .4, "mouth-upperlip-volume-incr": .25, "eyebrows-trans-up": .1, **both("eye-bag-incr", .7), **both("eye-scale-incr", .2), **both("eye-eyefold-up", .1), **both("cheek-bones-incr", .8), **both("cheek-volume-decr", .7)}
PLAIN = ("krampus", "butcher", "carver_man", "perchta_crone")
HAG = {"nose-hump-incr": .9, "nose-scale-vert-incr": .8, "nose-point-down": .8, "chin-prominent-incr": .9, "chin-prognathism-incr": .6, "l-cheek-inner-decr": .9, "r-cheek-inner-decr": .9, "head-age-incr": 1}
SNEER = {"nose-hump-incr": .9, "noseSneerLeft": .8, "noseSneerRight": .8, "browDownLeft": .5, "browDownRight": .5, "l-cheek-bones-incr": 1, "r-cheek-bones-incr": 1, "l-cheek-inner-decr": 1, "r-cheek-inner-decr": 1, "chin-prominent-incr": .8, "chin-height-incr": .6,
         "nose-point-down": .6, "head-age-incr": 1, "eyeWideLeft": 1, "eyeWideRight": 1, "jawOpen": .12, "mouthUpperUpLeft": .35, "mouthUpperUpRight": .35, "head-scale-vert-incr": .5}
DEVIL = dict(tongue=.16, tusks=False)
GRIN = dict(long=1, grin=.058, gape=.015, curl=9.0, nose=.07)
BOAR = dict(tusks=True, gape=.024, nose=.034, size=1.08)
HOWL = dict(long=1, grin=.034, gape=.034, curl=-4.0, nose=.045)
GOAT = dict(snout=1, size=1.25)

MAN = dict(gender=1, age=.6, muscle=.6, weight=.5, height=.55, proportions=.55)
WOMAN = dict(gender=0, age=.6, muscle=.45, weight=.5, height=.5, proportions=.55, cupsize=.45)
HIDE = dict(gender=1, age=.5, muscle=.8, weight=.6, height=.65, proportions=.5)
# clothes: name, tint (r, g, b), keep (how much of the original colour survives)
CAST = {
    "matthias": dict(body={**MAN, "age": .57, "muscle": .74}, face={**GRIM, "nose-hump-incr": .30, "chin-width-incr": .55, "chin-prominent-incr": .45, **both("cheek-inner-decr", .30), **both("eye-bag-incr", .15)}, skin="middleage_caucasian_male",
                     hair=("back", (.16, .11, .08)), brow=("eyebrow012", (.12, .08, .06)), beard=[("scruffy_beard1", (.17, .115, .08)), ("grinsegold_moustache", (.17, .115, .08))], eyes="grey",
                     wear=[("viking_tunic", (.62, .56, .5), .75), ("wool_pants", (.17, .155, .15), .5), ("viking_boots", (.5, .42, .36), .7)], mantle=((.13, .10, .08), 900, .14)),
    "liesl": dict(body=dict(gender=0, age=.17, muscle=.4, weight=.45, height=.5, proportions=.6), skin="young_caucasian_female", hair=("braids", (.24, .16, .09)), brow=("eyebrow004", (.4, .28, .18)), eyes="grey",
                  wear=[("medieval_dress", (.17, .080, .072), .35), ("medieval_boots", (.4, .3, .24), .6)]),
    "benedikt": dict(body={**MAN, "age": .97, "muscle": .4, "height": .6}, face={"mouth-angles-up": .4, "nose-hump-incr": .4, "l-eye-bag-incr": .8, "r-eye-bag-incr": .8}, skin="old_caucasian_male", hair=("tonsure", (.62, .61, .58)), brow=("eyebrow009", (.6, .6, .57)),
                     beard=[("beard_sigmund_wip", (.62, .61, .58))], eyes="lightblue", wear=[("monk_robe", (.62, .55, .48), .8), ("monk_robe_hood_off", (.62, .55, .48), .8), ("medieval_boots", (.35, .28, .24), .6)]),
    "hanne": dict(shawl=((.30, .26, .23), (.56, .47, .34), .34), apron=(.42, .39, .34), body={**WOMAN, "age": .59, "weight": .42}, face=HANNE, skin="middleage_caucasian_female", hair=("bun", (.185, .125, .09)), brow=("eyebrow002", (.17, .12, .09)), eyes="green",
                  wear=[("knitted_sweater_01", (.20, .21, .17), .3), ("long_full_skirt", (.17, .16, .15), .05), ("medieval_boots", (.4, .3, .24), .6)]),
    "korbinian": dict(mantle=((.17, .115, .075), 800, .09), body={**MAN, "age": .7, "muscle": .95, "weight": .72, "height": .64}, face={"nose-scale-horiz-incr": .8, "chin-width-incr": .8, **GRIM}, skin="middleage_caucasian_male", hair=("messy", (.17, .09, .05)), brow=("eyebrow009", (.3, .15, .08)),
                      beard=[("beard_viking", (.24, .12, .065)), ("moustache_viking", (.24, .12, .065))], eyes="brown", wear=[("viking_tunic", (.42, .33, .27), .5), ("wool_pants", (.32, .28, .25), .5), ("viking_boots", (.4, .34, .3), .7), ("gloves_long", (.34, .22, .15), .4)]),
    "voss": dict(body={**MAN, "age": .82, "muscle": .35, "weight": .85, "height": .45}, face={"nose-point-down": .5, "head-fat-incr": .8}, skin="old_caucasian_male", hair=("back", (.45, .43, .4)), brow=("eyebrow012", (.35, .33, .3)), beard=[("moustache_viking", (.45, .43, .4))], eyes="brownlight",
                 wear=[("kimono", (.24, .07, .08), .08), ("wool_pants", (.15, .14, .14), .5), ("riding_boots", (.2, .18, .17), .7)], mantle=((.32, .24, .16), 700, .07)),
    "reiss": dict(body={**MAN, "age": .58, "muscle": .72, "height": .62}, face={"nose-hump-incr": .9, "chin-prominent-incr": .5, "l-cheek-inner-decr": .8, "r-cheek-inner-decr": .8, "l-cheek-bones-incr": .6, "r-cheek-bones-incr": .6}, skin="middleage_caucasian_male", hair=("crop", (.05, .045, .04)), brow=("eyebrow008", (.05, .04, .04)),
                  beard=[("grinsegold_moustache", (.05, .045, .04))], eyes="ice", wear=[("viking_tunic", (.30, .27, .29), .35), ("male_trousers_2", (.18, .17, .18), .6), ("riding_boots", (.2, .18, .17), .8), ("gloves_medium", (.14, .12, .11), .5)], hat=(.05, .045, .045), mantle=((.05, .045, .05), 700, .1)),
    "ottilie": dict(shawl=((.44, .37, .28), (.48, .15, .11), .30), apron=(.52, .49, .43), body={**WOMAN, "age": .55, "weight": .68}, face=OTTILIE, skin="young_caucasian_female", hair=("crown", (.36, .19, .10)), brow=("eyebrow001", (.35, .15, .08)), eyes="bluegreen",
                    wear=[("knitted_sweater_02", (.40, .17, .12), .3), ("long_full_skirt", (.26, .13, .10), .1), ("medieval_boots", (.35, .27, .2), .6)]),
    "veit": dict(scarf=((.23, .20, .15),), body={**MAN, "age": 1.0, "muscle": .25, "weight": .3, "height": .42}, face={**GRIM, "nose-point-down": .8, "l-cheek-inner-decr": 1, "r-cheek-inner-decr": 1, "chin-prognathism-incr": .6}, skin="old_caucasian_male", brow=("eyebrow009", (.7, .7, .68)), beard=[("scruffy_beard1", (.62, .6, .56))], eyes="grey",
                 wear=[("knitted_sweater_01", (.30, .27, .24), .3), ("wool_pants", (.24, .22, .2), .5), ("medieval_boots", (.3, .24, .2), .6), ("slouchy_beanie1", (.26, .22, .2), .5)]),
    "man_1": dict(scarf=((.22, .29, .25),), body={**MAN, "age": .5}, face={"nose-hump-incr": .5}, skin="young_caucasian_male", hair=("messy", (.3, .2, .1)), brow=("eyebrow008", (.28, .19, .1)), beard=[("full_beard", (.3, .2, .1))], wear=[("fisherman_sweater", (.13, .17, .22), .1), ("wool_pants", (.28, .25, .22), .5), ("viking_boots", (.4, .34, .3), .7), ("male_flat_cap1", (.3, .27, .24), .4)]),
    "peddler": dict(scarf=((.30, .12, .08), (.55, .45, .28)), body={**MAN, "age": .74, "muscle": .4, "weight": .42, "height": .5}, face={"nose-hump-incr": .5, "nose-scale-horiz-decr": .1, "mouth-angles-up": .5, "chin-prominent-incr": .4, **both("cheek-bones-incr", .6), **both("eye-bag-incr", .4)}, skin="middleage_caucasian_male", hair=("messy", (.27, .22, .18)), brow=("eyebrow009", (.26, .21, .17)), beard=[("scruffy_beard1", (.30, .25, .20)), ("moustache_viking", (.30, .25, .20))], eyes="green",
                    wear=[("viking_tunic", (.20, .24, .19), .4), ("male_trousers_2", (.24, .19, .14), .5), ("riding_boots", (.24, .18, .13), .7)], hat=(.15, .105, .07), hat_back=.24),
    "man_2": dict(body={**MAN, "age": .85, "weight": .7, "height": .4}, face={"head-fat-incr": .5}, skin="old_caucasian_male", hair=("messy", (.55, .53, .5)), brow=("eyebrow009", (.5, .48, .45)), beard=[("moustache_viking", (.55, .53, .5))], wear=[("monk_robe", (.40, .42, .40), .5), ("viking_boots", (.4, .34, .3), .7), ("sherpa_hat", (.4, .34, .3), .5)]),
    "woman_1": dict(shawl=((.24, .29, .35), (.52, .50, .46), .34), apron=(.36, .34, .31), body={**WOMAN, "age": .5}, face=GRETA, skin="young_caucasian_female2", hair=("crown", (.15, .10, .065)), brow=("eyebrow001", (.16, .11, .07)), wear=[("knitted_sweater_02", (.22, .24, .28), .3), ("long_full_skirt", (.13, .12, .12), .05), ("charity_veil1", (.42, .38, .34), .25), ("medieval_boots", (.35, .27, .2), .6)]),
    "marta": dict(body={**WOMAN, "age": .62, "muscle": .8, "weight": .42}, face=MARTA, skin="middleage_caucasian_female", skin_tint=(.90, .82, .78), hair=("long", (.30, .17, .09)), brow=("eyebrow004", (.25, .15, .1)), eyes="brown",
                  wear=[("viking_tunic", (.22, .19, .17), .5), ("viking_pants", (.2, .18, .16), .5), ("viking_boots", (.3, .25, .2), .6)], mantle=((.10, .075, .055), 1300, .2)),
    "child_1": dict(body=dict(gender=1, age=.20, muscle=.4, weight=.4, height=.5, proportions=.6), skin="young_caucasian_male", hair=("messy", (.16, .10, .06)), brow=("eyebrow004", (.25, .16, .1)), eyes="brown", wear=[("monk_robe", (.36, .32, .27), .6), ("medieval_boots", (.35, .27, .2), .6)]),
    "child_2": dict(body=dict(gender=0, age=.15, muscle=.4, weight=.5, height=.45, proportions=.6), skin="young_caucasian_female", hair=("braids", (.42, .28, .15)), brow=("eyebrow004", (.45, .3, .2)), eyes="green", wear=[("medieval_dress", (.32, .36, .30), .5), ("medieval_boots", (.35, .27, .2), .6)]),
    # The people outside the valley
    "kunz": dict(scarf=((.50, .46, .38),), body={**MAN, "age": .68, "weight": .72, "muscle": .6, "height": .52}, face={"head-round": .5, "head-fat-incr": .4, "nose-volume-incr": .3, **both("eye-bag-incr", .4)}, skin="middleage_caucasian_male", hair=("crop", (.42, .36, .28)), brow=("eyebrow009", (.38, .32, .25)), beard=[("moustache_viking", (.42, .35, .27))], eyes="lightblue",
                 wear=[("viking_tunic", (.55, .52, .46), .3), ("wool_pants", (.34, .31, .27), .5), ("medieval_boots", (.35, .29, .23), .6), ("male_flat_cap1", (.48, .45, .40), .3)]),
    "rosa": dict(shawl=((.16, .24, .20), (.60, .48, .26), .32), apron=(.60, .57, .50), body={**WOMAN, "age": .64, "weight": .80, "height": .45}, face={**OTTILIE, "nose-point-up": .2, "chin-width-decr": .2, "head-fat-incr": .55, **both("eye-bag-incr", .35)}, skin="middleage_caucasian_female", hair=("bun", (.10, .075, .06)), brow=("eyebrow002", (.11, .08, .06)), eyes="brown",
                 wear=[("knitted_sweater_02", (.18, .27, .22), .3), ("long_full_skirt", (.15, .13, .16), .05), ("medieval_boots", (.35, .27, .2), .6)]),
    "lorenz": dict(body={**MAN, "age": .70, "weight": .62, "height": .66, "muscle": .55}, face={"nose-hump-incr": .7, "nose-scale-vert-incr": .1, "chin-prominent-incr": .5, "head-rectangular": .4, **both("cheek-bones-incr", .6)}, skin="middleage_caucasian_male", hair=("back", (.36, .35, .33)), brow=("eyebrow012", (.28, .27, .25)), beard=[("grinsegold_moustache", (.34, .33, .31)), ("scruffy_beard1", (.36, .35, .33))], eyes="grey",
                   wear=[("kimono", (.10, .13, .20), .1), ("wool_pants", (.13, .13, .14), .5), ("riding_boots", (.16, .13, .11), .7)], mantle=((.20, .15, .10), 700, .07), hat=(.07, .075, .09), hat_back=.12),
    "gretl": dict(shawl=((.20, .17, .15), (.42, .38, .32), .36), body={**WOMAN, "age": .97, "height": .32, "weight": .35}, face={**GRIM, "head-age-incr": .7, "nose-point-down": .4, "mouth-angles-up": .2, **both("cheek-inner-decr", .6), **both("eye-bag-incr", .7)}, skin="old_caucasian_female", hair=("bun", (.72, .71, .68)), brow=("eyebrow002", (.6, .59, .56)), eyes="lightblue",
                  wear=[("knitted_sweater_01", (.24, .20, .17), .3), ("long_full_skirt", (.12, .11, .11), .05), ("charity_veil1", (.20, .18, .17), .2), ("medieval_boots", (.3, .24, .2), .6)]),
    "ambros": dict(body={**MAN, "age": .84, "muscle": .3, "weight": .35, "height": .68}, face={"head-oval": .6, "nose-scale-vert-incr": .2, "forehead-scale-vert-incr": .2, **both("cheek-inner-decr", .7), **both("eye-bag-incr", .6)}, skin="old_caucasian_male", hair=("tonsure", (.70, .68, .64)), brow=("eyebrow009", (.62, .60, .56)), eyes="ice",
                   wear=[("monk_robe", (.09, .085, .085), .4), ("monk_robe_hood_off", (.09, .085, .085), .4), ("medieval_boots", (.3, .24, .2), .6)]),
    "barbara": dict(shawl=((.22, .30, .34), (.58, .55, .48), .30), apron=(.50, .55, .56), body={**WOMAN, "age": .60, "height": .66, "weight": .45}, face={**HANNE, "nose-hump-incr": .1, "head-rectangular": .2, "mouth-angles-up": .2, **both("cheek-inner-decr", .1)}, skin="middleage_caucasian_female", hair=("crown", (.50, .37, .21)), brow=("eyebrow001", (.42, .31, .18)), eyes="green",
                    wear=[("viking_tunic", (.30, .37, .40), .3), ("long_full_skirt", (.20, .24, .27), .05), ("medieval_boots", (.35, .27, .2), .6)]),
    "dorn": dict(body={**MAN, "age": .76, "muscle": .75, "weight": .4, "height": .72}, face={**GRIM, "head-square": .5, "chin-width-incr": .7, "nose-hump-incr": .4, "asym-nose-1-l": .5, **both("cheek-inner-decr", .8), **both("eye-bag-incr", .6)}, skin="middleage_caucasian_male", skin_tint=(.92, .86, .84), hair=("crop", (.45, .44, .42)), brow=("eyebrow012", (.35, .34, .32)), beard=[("moustache_viking", (.45, .44, .41))], eyes="ice",
                 wear=[("viking_tunic", (.26, .22, .15), .4), ("male_trousers_2", (.24, .10, .09), .4), ("riding_boots", (.17, .14, .12), .7), ("gloves_long", (.26, .19, .13), .5)], hat=(.10, .075, .055), hat_back=.10),
    "ilse": dict(shawl=((.33, .15, .14), (.62, .55, .42), .30), apron=(.46, .44, .40), body={**WOMAN, "age": .50, "weight": .52, "height": .56}, face={**AGNES, "nose-point-up": .3, "mouth-scale-horiz-incr": .3, "mouth-scale-horiz-decr": 0, **both("cheek-volume-decr", .3)}, skin="young_caucasian_female2", hair=("long", (.13, .085, .06)), brow=("eyebrow004", (.12, .08, .06)), eyes="brown",
                 wear=[("knitted_sweater_01", (.38, .30, .20), .3), ("long_full_skirt", (.19, .12, .11), .05), ("medieval_boots", (.35, .27, .2), .6)]),
    "matz": dict(scarf=((.24, .10, .06),), body={**MAN, "age": .56, "muscle": .85, "weight": .60, "height": .48}, face={"head-square": .4, "nose-volume-incr": .4, "mouth-angles-up": .4, "chin-width-incr": .4}, skin="young_caucasian_male", hair=("messy", (.40, .17, .07)), brow=("eyebrow009", (.40, .18, .08)), beard=[("full_beard", (.40, .17, .07))], eyes="green",
                 wear=[("fisherman_sweater", (.25, .22, .20), .2), ("wool_pants", (.20, .18, .17), .5), ("viking_boots", (.3, .26, .23), .7), ("gloves_medium", (.28, .19, .12), .5)]),
    "traudl": dict(body={**WOMAN, "age": .66, "muscle": .85, "weight": .55, "height": .60}, face={**MARTA, "head-square": .55, "nose-hump-incr": .2, "asym-nose-1-l": 0, "mouth-lowerlip-volume-incr": .4}, skin="middleage_caucasian_female", skin_tint=(.86, .80, .77), hair=("braid", (.33, .29, .25)), brow=("eyebrow004", (.26, .22, .19)), eyes="grey",
                   wear=[("fisherman_sweater", (.16, .15, .15), .2), ("viking_pants", (.18, .16, .14), .5), ("viking_boots", (.25, .21, .18), .6), ("male_flat_cap1", (.14, .12, .11), .3)]),
    "urban": dict(scarf=((.34, .30, .22),), body={**MAN, "age": .88, "muscle": .4, "weight": .4, "height": .58}, face={"nose-scale-vert-incr": .1, "head-oval": .4, "mouth-angles-up": .2, **both("cheek-inner-decr", .5), **both("eye-bag-incr", .5)}, skin="old_caucasian_male", hair=("messy", (.66, .64, .60)), brow=("eyebrow009", (.6, .58, .54)), beard=[("beard_sigmund_wip", (.68, .66, .62))], eyes="lightblue",
                  wear=[("knitted_sweater_01", (.46, .43, .37), .3), ("wool_pants", (.28, .25, .21), .5), ("medieval_boots", (.32, .26, .2), .6), ("sherpa_hat", (.46, .40, .32), .5)], mantle=((.50, .46, .39), 800, .08)),
    "zenta": dict(scarf=((.38, .13, .10), (.62, .56, .46)), body={**WOMAN, "age": .52, "muscle": .75, "weight": .38, "height": .68}, face={**GRETA, "chin-width-decr": .3, "chin-bones-decr": .3, "head-invertedtriangular": .2, **both("eye-scale-incr", .45), **both("cheek-bones-incr", .75)}, skin="young_caucasian_female", hair=("braid", (.52, .40, .24)), brow=("eyebrow001", (.44, .33, .20)), eyes="ice",
                  wear=[("viking_tunic", (.20, .23, .30), .3), ("viking_pants", (.19, .17, .15), .5), ("viking_boots", (.36, .30, .25), .7), ("gloves_medium", (.22, .17, .13), .5)], mantle=((.24, .20, .16), 800, .09)),
    "severin": dict(body={**MAN, "age": 1.0, "muscle": .35, "weight": .45, "height": .62}, face={"head-rectangular": .4, "mouth-angles-up": .5, "head-age-incr": .5, "nose-volume-incr": .3, **both("eye-bag-incr", .9)}, skin="old_caucasian_male", hair=("back", (.82, .81, .79)), brow=("eyebrow009", (.78, .77, .74)), beard=[("full_beard", (.82, .81, .78))], eyes="ice",
                    wear=[("viking_tunic", (.33, .16, .13), .35), ("wool_pants", (.24, .22, .20), .5), ("medieval_boots", (.32, .26, .2), .6)]),
    "franzi": dict(body=dict(gender=0, age=.175, muscle=.4, weight=.42, height=.48, proportions=.6), skin="young_caucasian_female", hair=("braids", (.50, .22, .09)), brow=("eyebrow004", (.45, .22, .11)), eyes="green", wear=[("medieval_dress", (.16, .25, .20), .3), ("medieval_boots", (.35, .27, .2), .6)]),
    "jakob": dict(body={**MAN, "age": .80, "muscle": .55, "weight": .38, "height": .60}, face={**GRIM, "nose-hump-incr": .8, "chin-prominent-incr": .5, **both("cheek-inner-decr", .6), **both("cheek-bones-incr", .5), **both("eye-bag-incr", .5)}, skin="old_caucasian_male", hair=("long", (.40, .38, .35)), brow=("eyebrow008", (.33, .31, .28)), beard=[("scruffy_beard1", (.42, .40, .37))], eyes="brownlight",
                  wear=[("viking_tunic", (.17, .22, .14), .4), ("male_trousers_2", (.22, .18, .14), .5), ("viking_boots", (.32, .26, .21), .7)], hat=(.13, .15, .09), hat_back=.16, mantle=((.22, .17, .12), 800, .08)),
    "farmer_a": dict(scarf=((.40, .33, .20),), body={**MAN, "age": .62, "weight": .6}, face={"head-round": .4, "nose-volume-incr": .2}, skin="middleage_caucasian_male", hair=("messy", (.22, .16, .11)), brow=("eyebrow008", (.2, .14, .1)), beard=[("scruffy_beard1", (.24, .17, .11))], eyes="brown", wear=[("knitted_sweater_01", (.27, .24, .16), .3), ("wool_pants", (.22, .20, .18), .5), ("viking_boots", (.35, .3, .26), .7), ("slouchy_beanie1", (.30, .12, .10), .4)]),
    "farmer_b": dict(body={**MAN, "age": .48, "weight": .42, "height": .64}, face={"head-oval": .5, "nose-hump-incr": .3}, skin="young_caucasian_male", hair=("crop", (.38, .28, .16)), brow=("eyebrow008", (.34, .25, .15)), eyes="lightblue", wear=[("viking_tunic", (.22, .25, .32), .4), ("male_trousers_2", (.26, .22, .17), .5), ("medieval_boots", (.35, .28, .22), .6), ("male_flat_cap1", (.22, .20, .18), .4)], mantle=((.30, .25, .19), 700, .07)),
    "wife_a": dict(shawl=((.36, .30, .20), (.20, .26, .30), .32), apron=(.50, .47, .42), body={**WOMAN, "age": .57, "weight": .6}, face={**OTTILIE, "nose-point-up": .1, "head-round": .3}, skin="middleage_caucasian_female", hair=("bun", (.30, .20, .12)), brow=("eyebrow002", (.27, .18, .11)), eyes="brown", wear=[("knitted_sweater_02", (.30, .24, .30), .3), ("long_full_skirt", (.17, .18, .22), .05), ("medieval_boots", (.35, .27, .2), .6)]),
    "wife_b": dict(shawl=((.15, .19, .28), (.55, .20, .15), .33), body={**WOMAN, "age": .72, "weight": .5, "height": .42}, face={**HANNE, "nose-hump-incr": .1, "head-round": .3}, skin="middleage_caucasian_female", hair=("crown", (.44, .42, .39)), brow=("eyebrow002", (.38, .36, .33)), eyes="grey", wear=[("knitted_sweater_01", (.24, .17, .15), .3), ("long_full_skirt", (.12, .13, .15), .05), ("charity_veil1", (.50, .47, .42), .25), ("medieval_boots", (.35, .27, .2), .6)]),
    # People of the towns, each with a voice of their own (game/scripts/world/town.gd)
    "burgher": dict(scarf=((.42, .40, .36),), body={**MAN, "age": .66, "weight": .82, "height": .52, "muscle": .4}, face={"head-round": .6, "head-fat-incr": .5, "nose-volume-incr": .35, "mouth-angles-up": .35, **both("cheek-volume-incr", .5)}, skin="middleage_caucasian_male", hair=("back", (.30, .22, .15)), brow=("eyebrow008", (.26, .19, .13)), beard=[("scruffy_beard1", (.34, .26, .18))], eyes="brownlight",
                    wear=[("viking_tunic", (.13, .17, .24), .25), ("wool_pants", (.17, .15, .14), .4), ("medieval_boots", (.24, .18, .14), .4)], hat=(.10, .09, .10), mantle=((.20, .13, .09), 900, .07)),
    "youth": dict(body={**MAN, "age": .37, "weight": .32, "height": .56, "muscle": .42}, face={"head-oval": .5, "mouth-angles-up": .3, "chin-width-decr": .3, "nose-point-up": .3, **both("eye-scale-incr", .35)}, skin="young_caucasian_male", hair=("messy", (.46, .30, .15)), brow=("eyebrow008", (.38, .26, .14)), eyes="green",
                  wear=[("knitted_sweater_01", (.20, .27, .22), .35), ("male_trousers_2", (.28, .23, .17), .5), ("viking_boots", (.33, .27, .22), .6)]),
    "maid": dict(shawl=((.30, .13, .11), (.46, .38, .26), .30), apron=(.58, .55, .50), body={**WOMAN, "age": .42, "weight": .42, "height": .50}, face={**GRETA, "head-round": .35, "mouth-angles-up": .35}, skin="young_caucasian_female", hair=("braids", (.55, .38, .20)), brow=("eyebrow002", (.42, .30, .17)), eyes="lightblue",
                 wear=[("knitted_sweater_02", (.24, .30, .26), .3), ("long_full_skirt", (.21, .14, .13), .05), ("medieval_boots", (.35, .27, .2), .6)]),
    "granny": dict(shawl=((.16, .15, .17), (.33, .30, .27), .35), body={**WOMAN, "age": .95, "weight": .52, "height": .28}, face={**HANNE, "mouth-angles-up": .4, "head-round": .4, "nose-volume-incr": .2, "head-age-incr": .5, **both("eye-bag-incr", .8)}, skin="old_caucasian_female", hair=("bun", (.74, .73, .71)), brow=("eyebrow002", (.62, .61, .59)), eyes="grey",
                   wear=[("knitted_sweater_01", (.20, .16, .20), .3), ("long_full_skirt", (.13, .12, .14), .05), ("charity_veil1", (.40, .37, .34), .25), ("medieval_boots", (.3, .24, .19), .6)]),
    # The Perchten: villagers under fur and carved wood
    "percht_runner": dict(body={**HIDE, "weight": .45, "muscle": .65}, percht=True, mask=GRIN, paint=(.22, .10, .06), horns=("faun_horns", 1.25), fur=((.13, .10, .08), 2300, .15), bells=1),
    "percht_reaver": dict(body=HIDE, percht=True, mask=DEVIL, paint=(.07, .055, .05), horns=("minotaur_horns", 1.0), fur=((.055, .047, .045), 2700, .19), bells=3),
    "percht_shield": dict(body={**HIDE, "weight": .7}, percht=True, mask=BOAR, paint=(.32, .05, .035), horns=("gazelle_horns_1", 1.0), fur=((.24, .19, .14), 2600, .17), bells=2),
    "percht_ringer": dict(body={**HIDE, "height": .85, "weight": .35}, percht=True, mask=HOWL, paint=(.62, .58, .50), horns=("deer_antlers_1", 1.15), fur=((.30, .28, .26), 1700, .2), bells=5, wear=[("monk_robe", (.25, .23, .23), .5)]),
    "percht_brute": dict(body={**HIDE, "muscle": 1.0, "weight": .95, "height": .95}, percht=True, mask={**BOAR, "tongue": .2, "gape": .03}, paint=(.12, .02, .015), horns=("longhorn_steer_horns_1", 1.0), fur=((.075, .05, .04), 3300, .24), bells=4),
    "percht_marksman": dict(body={**HIDE, "weight": .4, "muscle": .6}, percht=True, mask=HOWL, paint=(.16, .18, .15), horns=("faun_horns", .9), fur=((.17, .15, .12), 1500, .13), bells=1, wear=[("viking_tunic", (.35, .33, .3), .4), ("viking_pants", (.35, .3, .27), .5)]),
    # The Beaked Ones: patched skirts, linen wound round the head, and no eyes at all
    "beak": dict(scarf=((.26, .10, .075),), apron=(.29, .25, .20), body={**WOMAN, "height": .58, "weight": .28}, percht=True, beak=dict(long=.40), fur=((.11, .095, .085), 0, 0), wear=[("knitted_sweater_02", (.15, .13, .125), .3), ("long_full_skirt", (.13, .10, .085), .1), ("medieval_boots", (.22, .18, .15), .6)]),
    "beak_mother": dict(apron=(.34, .30, .24), body={**WOMAN, "height": .58, "weight": .28}, percht=True, beak=dict(long=.60, pale=1), fur=((.05, .047, .05), 0, 0), wear=[("knitted_sweater_01", (.10, .09, .095), .2), ("long_full_skirt", (.09, .075, .075), .1), ("medieval_boots", (.2, .16, .14), .6)], mantle=((.035, .033, .037), 1700, .26), bells=2, claws=True),
    "walburga": dict(apron=(.34, .30, .24), body={**WOMAN, "age": .95, "height": .55, "weight": .2}, face={**HANNE, "head-age-incr": .6, **both("cheek-inner-decr", .8), **both("eye-bag-incr", .8)}, skin="old_caucasian_female", hair=("bun", (.66, .65, .62)), brow=("eyebrow002", (.55, .54, .5)), eyes="green",
                     wear=[("knitted_sweater_01", (.10, .09, .095), .2), ("long_full_skirt", (.09, .075, .075), .1), ("medieval_boots", (.2, .16, .14), .6)], mantle=((.035, .033, .037), 1100, .2)),
    # Bosses
    "krampus": dict(body=dict(gender=1, age=.72, muscle=1.0, weight=.62, height=1.0, proportions=.4), face=SNEER, skin="zombie_skin", skin_tint=(.23, .17, .16), eyes="brownlight", glow=True,
                    beard=[("beard_viking", (.04, .035, .035))], horns=("gazelle_horns_2", 1.3), horn_tint=(.10, .085, .075), fur=((.045, .036, .036), 3600, .30), fur_parts=("thigh", "calf", "pelvis", "spine_01", "clavicle", "upperarm", "neck"), hooves=True, bells=0, chain=True, hair=("long", (.035, .03, .03)), claws=True),
    "matthias_horned": dict(body={**MAN, "age": .74, "muscle": .8}, face={**GRIM, "nose-hump-incr": .5, "chin-width-incr": .4, "l-eye-bag-incr": 1, "r-eye-bag-incr": 1, "l-cheek-inner-decr": .7, "r-cheek-inner-decr": .7, "head-age-incr": .6}, skin="middleage_caucasian_male", skin_tint=(.75, .72, .72),
                            hair=("back", (.10, .08, .07)), brow=("eyebrow012", (.12, .08, .06)), beard=[("full_beard", (.12, .09, .07)), ("grinsegold_moustache", (.12, .09, .07))], eyes="grey", glow=True, horns=("gazelle_horns_2", 1.1), horn_tint=(.10, .085, .075),
                            wear=[("viking_tunic", (.35, .31, .28), .6), ("viking_pants", (.3, .27, .25), .6), ("viking_boots", (.35, .3, .26), .7)], mantle=((.045, .036, .036), 1700, .28)),
    "habergeiss": dict(body={**HIDE, "height": 1.0, "weight": .2, "muscle": .45}, percht=True, mask=GOAT, paint=(.55, .50, .42), horns=("gazelle_horns_1", 2.1), fur=((.42, .39, .35), 3400, .34), bells=2, claws=True),
    "overman": dict(body=dict(gender=0, age=.6, muscle=1.0, weight=.8, height=1.0, proportions=.4, cupsize=.3), percht=True, mask=BOAR, paint=(.20, .20, .21), metal=True, horns=("minotaur_horns", 1.45), fur=((.10, .075, .055), 3000, .22), bells=3, chain=True),
    "perchta": dict(body={**WOMAN, "age": .5, "height": 1.0, "weight": .3}, face={"l-cheek-bones-incr": .8, "r-cheek-bones-incr": .8}, skin="young_caucasian_female", skin_tint=(.80, .84, .92), eyes="ice", glow=True, hair=("long", (.55, .57, .6)), brow=("eyebrow004", (.7, .72, .75)), horns=("deer_antlers_1", 1.35), horn_tint=(.75, .74, .7),
                    wear=[("f_dress_09", (.70, .74, .80), .15), ("winter_coat", (.80, .84, .90), .3)], mantle=((.55, .57, .62), 1200, .17), claws=True),
    "perchta_crone": dict(body={**WOMAN, "age": .95, "height": 1.0, "weight": .15}, face={**HAG, "mouth-angles-down": .8}, skin="female_zombie_skin", skin_tint=(1.5, 1.45, 1.5), eyes="ice", glow=True, hair=("long", (.26, .26, .27)), horns=("deer_antlers_1", 1.6), horn_tint=(.12, .1, .1),
                          wear=[("f_dress_09", (.20, .20, .23), .25), ("winter_coat", (.22, .22, .25), .3)], mantle=((.09, .085, .09), 1400, .24), claws=True),
    "saint": dict(body={**MAN, "age": .97, "muscle": .7, "height": 1.0, "weight": .45}, face={"nose-hump-incr": .6, "l-cheek-inner-decr": .7, "r-cheek-inner-decr": .7}, skin="old_caucasian_male", skin_tint=(.92, .92, .95), eyes="ice", glow=True, hair=("long", (.62, .62, .6)), brow=("eyebrow009", (.9, .9, .88)),
                  beard=[("beard_viking", (.64, .63, .6)), ("moustache_viking", (.64, .63, .6))], wear=[("wizard_robe", (.15, .014, .022), .03), ("winter_coat", (.19, .020, .028), .05), ("riding_boots", (.3, .2, .16), .6)], mitre=True, mantle=((.34, .32, .29), 1500, .12)),
    # The later chapters
    "carver": dict(body={**HIDE, "height": .8, "weight": .25, "muscle": .4}, percht=True, mask={**GRIN, "size": 1.15}, paint=(.66, .58, .44), horns=("deer_antlers_1", 1.0), fur=((.20, .16, .12), 1500, .16), bells=0, wear=[("monk_robe", (.30, .22, .16), .5)], claws=True),
    "carver_man": dict(body={**MAN, "age": .95, "muscle": .3, "weight": .25, "height": .8}, face={**HAG}, skin="old_caucasian_male", hair=("long", (.55, .53, .5)), brow=("eyebrow008", (.6, .58, .55)), eyes="lightblue", wear=[("monk_robe", (.30, .22, .16), .5), ("medieval_boots", (.3, .24, .2), .6)]),
    "sexton": dict(body={**HIDE, "height": .95, "weight": .3}, percht=True, mask={**HOWL, "size": 1.1}, paint=(.50, .52, .50), fur=((.13, .13, .13), 1300, .13), bells=0, wear=[("monk_robe", (.09, .10, .10), .3), ("monk_robe_hood", (.09, .10, .10), .3)]),
    "soldier": dict(scarf=((.32, .29, .24),), body={**MAN, "age": .52, "muscle": .7}, face={**GRIM, "nose-hump-incr": .6}, skin="young_caucasian_male", hair=("messy", (.2, .14, .09)), brow=("eyebrow008", (.2, .14, .09)), beard=[("moustache_viking", (.22, .15, .1))], eyes="brown",
                    wear=[("viking_tunic", (.23, .125, .10), .4), ("male_trousers_2", (.26, .23, .2), .5), ("riding_boots", (.2, .17, .15), .7), ("gloves_medium", (.2, .15, .11), .5)], hat=(.12, .10, .09)),
    "agnes": dict(shawl=((.38, .35, .31), (.20, .17, .15), .32), body={**WOMAN, "age": .48, "weight": .35}, face=AGNES, skin="young_caucasian_female", skin_tint=(1.03, 1.0, 1.02), hair=("bun", (.40, .29, .17)), brow=("eyebrow003", (.34, .24, .15)), eyes="grey", wear=[("knitted_sweater_02", (.30, .28, .25), .3), ("long_full_skirt", (.20, .16, .13), .1), ("medieval_boots", (.35, .27, .2), .6)]),
    "ruprecht": dict(body={**HIDE, "height": 1.0, "weight": .45}, percht=True, mask={**HOWL, "size": 1.12}, paint=(.10, .10, .11), metal=True, fur=((.035, .033, .035), 2000, .2), bells=2, chain=True, wear=[("monk_robe", (.05, .045, .05), .2), ("monk_robe_hood", (.05, .045, .05), .2)], claws=True),
    "jost": dict(body={**MAN, "age": .6, "height": 1.0, "weight": .3}, face={**GRIM, "l-eye-bag-incr": 1, "r-eye-bag-incr": 1, "l-cheek-inner-decr": 1, "r-cheek-inner-decr": 1}, skin="middleage_caucasian_male", skin_tint=(.86, .86, .92), hair=("back", (.42, .41, .40)), brow=("eyebrow008", (.3, .28, .26)), eyes="lightblue",
                 wear=[("monk_robe", (.05, .045, .05), .2), ("monk_robe_hood_off", (.05, .045, .05), .2), ("medieval_boots", (.2, .17, .15), .6)], mantle=((.035, .033, .035), 1100, .18)),
    "butcher": dict(body=dict(gender=1, age=.72, muscle=.95, weight=1.0, height=1.0, proportions=.35), face={**SNEER, "head-fat-incr": 1}, skin="zombie_skin", skin_tint=(.95, .85, .82), eyes="ice", glow=True, wear=[("wool_pants", (.16, .12, .11), .4), ("viking_boots", (.2, .15, .13), .6), ("gloves_long", (.26, .06, .05), .3)], chain=True, mantle=((.09, .06, .05), 1300, .2)),
    "korbinian_masked": dict(body={**MAN, "age": .7, "muscle": .95, "weight": .72, "height": .64}, percht=True, mask={**BOAR, "tongue": .1}, paint=(.55, .48, .16), metal=True, horns=("minotaur_horns", 1.2), fur=((.10, .06, .045), 2300, .2), bells=3, wear=[("viking_tunic", (.42, .33, .27), .5)]),
    # The Wild Hunt, the unpaid winter, the feast
    "huntsman": dict(body={**MAN, "age": .82, "muscle": .85, "height": 1.0, "weight": .35}, face={**GRIM, "nose-hump-incr": .9, "nose-point-down": .4, "l-cheek-inner-decr": 1, "r-cheek-inner-decr": 1, "l-cheek-bones-incr": .8, "r-cheek-bones-incr": .8, "chin-prominent-incr": .5}, skin="old_caucasian_male", skin_tint=(.66, .72, .78), eyes="ice", glow=True,
                     hair=("long", (.40, .41, .42)), brow=("eyebrow009", (.42, .42, .42)), beard=[("beard_viking", (.42, .43, .44)), ("moustache_viking", (.42, .43, .44))], hat=(.035, .04, .035), wear=[("viking_tunic", (.10, .12, .10), .3), ("male_trousers_2", (.10, .09, .08), .5), ("winter_coat", (.055, .075, .060), .25), ("riding_boots", (.12, .10, .09), .7), ("gloves_long", (.12, .09, .07), .4)], mantle=((.10, .10, .105), 1900, .22)),
    "agnes_late": dict(shawl=((.38, .35, .31), (.20, .17, .15), .32), body={**WOMAN, "age": .88, "weight": .2}, face={**AGNES, "head-age-incr": .5, **both("cheek-inner-decr", .8), **both("eye-bag-incr", .8)}, skin="middleage_caucasian_female", skin_tint=(1.0, .99, 1.02), hair=("bun", (.60, .59, .57)), brow=("eyebrow003", (.45, .43, .40)), eyes="grey",
                       wear=[("knitted_sweater_02", (.30, .28, .25), .3), ("long_full_skirt", (.20, .16, .13), .1), ("medieval_boots", (.35, .27, .2), .6)]),
    "voss_masked": dict(body={**MAN, "age": .82, "muscle": .5, "weight": .85, "height": .85}, percht=True, mask={**GRIN, "size": 1.12}, paint=(.52, .44, .30), horns=("gazelle_horns_1", 1.3), fur=((.20, .15, .10), 900, .13), fur_parts=("neck", "clavicle"), bells=4, chain=True, wear=[("kimono", (.24, .07, .08), .08), ("riding_boots", (.2, .18, .17), .7)]),
    "anselm": dict(body={**MAN, "age": .74, "muscle": .35, "weight": .25, "height": .5}, face={**GRIM, "l-eye-bag-incr": .7, "r-eye-bag-incr": .7, "l-cheek-inner-decr": .6, "r-cheek-inner-decr": .6}, skin="middleage_caucasian_male", skin_tint=(.88, .88, .92), hair=("tonsure", (.24, .19, .15)), brow=("eyebrow008", (.22, .18, .14)), eyes="brown", wear=[("monk_robe", (.20, .16, .13), .6), ("monk_robe_hood_off", (.20, .16, .13), .6), ("medieval_boots", (.3, .24, .2), .6)]),
    "cellarer": dict(body=dict(gender=1, age=.78, muscle=.75, weight=1.0, height=.95, proportions=.35), face={"head-fat-incr": 1, "nose-scale-horiz-incr": .7, "mouth-scale-horiz-incr": .8, "mouth-angles-up": .8}, skin="old_caucasian_male", skin_tint=(.98, .80, .76), hair=("tonsure", (.34, .30, .26)), brow=("eyebrow009", (.35, .31, .27)), eyes="ice", glow=True, wear=[("monk_robe", (.13, .095, .075), .4), ("monk_robe_hood_off", (.13, .095, .075), .4), ("medieval_boots", (.2, .16, .13), .6)], chain=True),
    "child_3": dict(body=dict(gender=0, age=.18, muscle=.4, weight=.4, height=.55, proportions=.6), skin="young_caucasian_female", hair=("braid", (.12, .08, .05)), brow=("eyebrow004", (.15, .1, .07)), eyes="brown", wear=[("medieval_dress", (.20, .24, .34), .3), ("medieval_boots", (.35, .27, .2), .6)]),
    "brine": dict(body=dict(gender=1, age=.17, muscle=.3, weight=.25, height=.5, proportions=.6), skin="young_caucasian_male", skin_tint=(.62, .72, .74), hair=("messy", (.20, .22, .21)), brow=("eyebrow004", (.2, .2, .2)), eyes="ice", glow=True, wear=[("monk_robe", (.30, .33, .32), .4)]),
}


def find(kind, name, ext):
    roots = (DATA / kind, DATA / "clothes") if kind == "hair" else (DATA / kind,)
    for pattern in (f"{name}.{ext}", f"*{name}.{ext}"):
        for root in roots:
            hits = sorted(root.glob(f"*/{pattern}"))
            if hits:
                return hits[0]
    raise FileNotFoundError(f"{kind}/{name}")


def pixels(img):
    a = np.empty(img.size[0] * img.size[1] * 4, "f4")
    img.pixels.foreach_get(a)
    return a.reshape(img.size[1], img.size[0], 4)


def picture(name, a, alpha=False):
    name = f"{WHO[0]}_{name}".replace(f"{WHO[0]}_{WHO[0]}_", f"{WHO[0]}_")
    h, w = a.shape[:2]
    im = bpy.data.images.new(name, w, h, alpha=alpha)
    im.pixels.foreach_set(a.astype("f4").ravel())
    im.file_format = "PNG" if alpha else "JPEG"
    im.filepath_raw = str(TMP / (name + (".png" if alpha else ".jpg")))
    im.save()
    im.pack()
    return im


def fit(a, limit):
    while max(a.shape[:2]) > limit:
        h, w = a.shape[0] // 2 * 2, a.shape[1] // 2 * 2
        a = a[:h, :w].reshape(h // 2, 2, w // 2, 2, -1).mean((1, 3))
    return a


def material(name, base=None, normal=None, rough=.8, metal=0.0, color=(1, 1, 1), alpha=False, vcol=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t, b = m.node_tree, m.node_tree.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = rough, metal
    b.inputs["Base Color"].default_value = (*color, 1)
    if base:
        n = t.nodes.new("ShaderNodeTexImage")
        n.image = base
        t.links.new(n.outputs[0], b.inputs["Base Color"])
        if alpha:
            t.links.new(n.outputs[1], b.inputs["Alpha"])
    if normal:
        n, k = t.nodes.new("ShaderNodeTexImage"), t.nodes.new("ShaderNodeNormalMap")
        n.image = normal
        normal.colorspace_settings.name = "Non-Color"
        t.links.new(n.outputs[0], k.inputs[1])
        t.links.new(k.outputs[0], b.inputs["Normal"])
    if vcol:
        n = t.nodes.new("ShaderNodeVertexColor")
        n.layer_name = "Col"
        t.links.new(n.outputs[0], b.inputs["Base Color"])
    return m


def restyle(o, name, tint, keep, limit=1024, alpha=False, rough=.85):
    """Swap an asset's material for a simple one with a graded copy of its texture."""
    src, nrm = None, None
    for m in o.data.materials:
        for n in m.node_tree.nodes if m and m.use_nodes else []:
            if n.type == "TEX_IMAGE" and n.image and n.image.size[0]:
                k = (n.label + n.name + n.image.name).lower()
                if any(w in k for w in ("normal", "nrm", "_nor", "norm")):
                    nrm = nrm or n.image
                elif any(w in k for w in ("bump", "spec", "rough", "transp", "displ", "_ao", "metal")):
                    continue
                else:
                    src = src or n.image
    base = None
    if src:
        a = fit(pixels(src), limit)
        g = a[..., :3] @ np.array([.3, .59, .11])
        solid = a[..., 3] > .5
        g = g / max(float(np.percentile(g[solid], 80) * .72 if name.startswith('hair') else np.median(g[solid])) if solid.any() else 1, .02)
        graded = np.clip(g, 0, 1.9)[..., None] ** (.10 if 'skirt' in name else .9) * np.array(tint)
        a[..., :3] = np.clip(graded * (1 - keep) + a[..., :3] * np.array(tint) * keep * 1.35, 0, 1)
        base = picture(f"{name}_c", a, alpha)
    nim = picture(f"{name}_n", fit(pixels(nrm), limit)) if nrm and 'skirt' not in name else None
    m = material(name, base, nim, rough, color=tint, alpha=alpha)
    o.data.materials.clear()
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.material_index = 0


def new_mesh(name, verts, faces, rig, mats, uv=None, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    for m in mats:
        me.materials.append(m)
    if uv is not None:
        l = me.uv_layers.new(name="UVMap")
        l.data.foreach_set("uv", np.array([uv[i] for f in faces for i in f], "f4").ravel())
    if smooth:
        me.polygons.foreach_set("use_smooth", [True] * len(faces))
    o.parent = rig
    o.modifiers.new("Armature", "ARMATURE").object = rig
    return o


def rigid(o, bone):
    g = o.vertex_groups.new(name=bone)
    g.add(range(len(o.data.vertices)), 1, "REPLACE")


def weights(o):
    names = [g.name for g in o.vertex_groups]
    return [[(names[g.group], g.weight) for g in v.groups if names[g.group] in BONES] for v in o.data.vertices]


def fur(name, body, rig, tint, count, length, parts, W, rng, lift=.012, above=None, comb=(0, 0, 0)):
    """Hair cards rooted on the body, combed down and out."""
    me = body.data
    me.calc_loop_triangles()
    co = np.array([v.co for v in me.vertices])
    tris = np.array([t.vertices for t in me.loop_triangles])
    dom = [max(w, key=lambda q: q[1])[0] if w else "" for w in W]
    ok = np.array([any(dom[i].startswith(p) for p in parts) for i in tris[:, 0]])
    if above is not None:
        ok &= co[tris[:, 0], 2] > above
    tris = tris[ok]
    if not len(tris):
        return None
    A, B, C = co[tris[:, 0]], co[tris[:, 1]], co[tris[:, 2]]
    N = np.cross(B - A, C - A)
    area = np.linalg.norm(N, axis=1)
    N = N / np.maximum(area, 1e-9)[:, None]
    pick = rng.choice(len(tris), int(count * 2.0), p=area / area.sum())
    verts, faces, uv, cols, wt = [], [], [], [], []
    for t in pick:
        r1, r2 = math.sqrt(rng.random()), rng.random()
        p = A[t] * (1 - r1) + B[t] * r1 * (1 - r2) + C[t] * r1 * r2
        n = N[t]
        # Tufts lean together, so that the coat parts and gathers instead of lying like shingles
        tuft = np.array([math.sin(p[2] * 55 + p[0] * 40), math.sin(p[0] * 48 + p[1] * 52 + 1), .4 * math.sin(p[1] * 60 + 2)]) * .30
        d = np.array([0, 0, -1.0]) + np.array(comb) + n * rng.uniform(.25, .6) + tuft + rng.normal(0, .14, 3)
        d -= n * min(0, d @ n)
        d = skel.unit(d)
        side = skel.unit(np.cross(d, n) + rng.normal(0, .25, 3))
        L = length * rng.uniform(.65, 1.2)
        w = min(L * rng.uniform(.10, .17), .020)
        lock = rng.integers(7)
        shade = rng.uniform(.65, 1.25)
        base = len(verts)
        for k in range(4):
            s = k / 3
            q = p + n * (lift + .02 * math.sin(s * 2.4)) + d * L * s + np.array([0, 0, -1]) * L * .25 * s * s
            ww = w * (.45, 1.0, .9, .6)[k]
            verts += [q - side * ww, q + side * ww]
            uv += [((lock + .04) / 8, s * .98 + .01), ((lock + .96) / 8, s * .98 + .01)]
            c = shade * (.35 + .75 * s)
            cols += [(c, c, c, 1)] * 2
            wt += [W[tris[t][0]]] * 2
        faces += [(base + 2 * k, base + 2 * k + 1, base + 2 * k + 3, base + 2 * k + 2) for k in range(3)]
    o = new_mesh(name, verts, faces, rig, [], uv)
    img = bpy.data.images.get(f"{WHO[0]}_strands") or dress.strands(picture, rng)
    a = pixels(img).copy()
    a[..., :3] = np.clip(a[..., :3] * np.array(tint) * 1.9, 0, 1)
    o.data.materials.append(material(name, picture(name + "_c", a, True), rough=.75, alpha=True))
    at = o.data.color_attributes.new("Col", "BYTE_COLOR", "POINT")
    at.data.foreach_set("color", np.array(cols, "f4").ravel())
    groups = {}
    for i, ws in enumerate(wt):
        for b, w in ws:
            groups.setdefault(b, []).append((i, w))
    for b, l in groups.items():
        g = o.vertex_groups.new(name=b)
        for i, w in l:
            g.add([i], w, "REPLACE")
    # Normals follow the body, so the coat lights as one soft volume instead of flat strips
    nn = [tuple(skel.unit(np.array(verts[i]) - (co[tris[t][0]] - N[t] * .25))) for i, t in enumerate(np.repeat(pick, 8))]
    o.data.normals_split_custom_set_from_vertices(nn)
    return o


def carve(name, rig, b, kind, paint, metal):
    """A Percht mask: relief carved on a curved shell. kind picks the features."""
    rng = np.random.default_rng(sum(map(ord, name)))
    head = rig.data.bones["head"].head_local
    co = np.array([v.co for v in b.data.vertices])
    face = co[(co[:, 2] > head.z) & (np.abs(co[:, 0]) < .012)]
    tip = face[np.argmin(face[:, 1])]
    size = kind.get("size", 1.0) * (head.z / 1.55) ** .5
    n, m = 121, 165
    U, V = np.meshgrid(np.linspace(-1, 1, n), np.linspace(-1, 1, m))
    long, snout = kind.get("long", 0), kind.get("snout", 0)
    zt, zb = .128, -.165 - .05 * long - .05 * snout
    Z = np.where(V > 0, V * zt, -V * zb)
    taper = 1 - .30 * np.clip(-V, 0, 1) ** 1.6 - .16 * np.clip(V, 0, 1) ** 3 - .30 * snout * np.clip(-V, 0, 1)
    A = U * 1.45
    X = .112 * np.sin(A) * taper
    Y = -.105 * np.cos(A) * (1 - .55 * np.abs(V) ** 2.6)
    up = np.clip(V, 0, 1)
    Z = Z - .060 * (X / .11) ** 2 * up ** 2
    Y = Y + .055 * up ** 3
    g = lambda x, z, sx, sz, a=0: np.exp(-(((X - x) * math.cos(a) + (Z - z) * math.sin(a)) / sx) ** 2 - ((-(X - x) * math.sin(a) + (Z - z) * math.cos(a)) / sz) ** 2)
    H = np.zeros_like(X)
    ax = np.abs(X)
    ez, ex = .040, .040
    # brow: two heavy ridges falling to a knot between the eyes
    H += .034 * np.exp(-((Z - (.066 + .42 * ax - 2.6 * ax ** 2)) / .0135) ** 2) * np.exp(-(ax / .078) ** 4)
    H += .014 * g(0, .066, .013, .022)
    for k in range(4):
        H += .0055 * np.sin((Z - .09 + .5 * ax * (1 - ax * 6)) * 330 + k * 0) * np.exp(-((Z - .098) / .017) ** 2) * np.exp(-(ax / .06) ** 4) / 4 * 3.2
    for q in (-1, 1):
        H -= .040 * g(q * ex, ez, .021, .0125, q * .35)
        H += .024 * g(q * .066, -.004, .024, .015, q * .5)
        H -= .020 * g(q * .058, -.058, .018, .030, -q * .3)
        for t in np.linspace(0, 1, 12):
            H += .0052 * g(q * (.022 + .036 * t + .010 * math.sin(t * 3)), -.012 - .062 * t, .0065, .0085)
        H += .010 * g(q * .017, -.013, .0085, .008)
        H -= .010 * g(q * .010, -.022, .005, .004)
    if not snout:
        t = np.clip((ez + .012 - Z) / .058, 0, 1)
        nose = (.010 + kind.get("nose", .052) * t ** 1.25) * (Z > -.018 - .012 * long) * (Z < ez + .03)
        H += nose * np.exp(-(X / (.0085 + .010 * t)) ** 2)
        H += .012 * g(0, .024, .009, .010)
    else:
        w = np.clip((ez + .02 - Z) / .16, 0, 1)
        H += .155 * snout * np.sin(np.clip(w, 0, 1) * math.pi * .62) * np.exp(-(X / (.050 - .010 * w)) ** 4)
        for q in (-1, 1):
            H -= .03 * g(q * .014, -.105, .008, .016, q * .3)
    mz, rx, ry = (-.074 - .012 * long, kind.get("grin", .046), kind.get("gape", .019))
    if snout:
        mz, rx, ry = -.165, .034, .014
    bend = kind.get("curl", 5.0) * ax ** 2
    D = np.sqrt((X / rx) ** 2 + ((Z - mz - bend) / ry) ** 2)
    H += .015 * np.exp(-((D - 1.28) / .22) ** 2)
    H -= .052 * np.clip((1.05 - D) / .3, 0, 1)
    H += (.036 + .02 * long) * g(0, -.137 - .035 * long - .03 * snout, .022, .024)
    # knife work: flat facets and a few deep cuts
    pts = rng.uniform((-.12, -.24), (.12, .18), (520, 2))
    tilt = rng.normal(0, .11, (520, 2))
    d2 = (X[..., None] - pts[:, 0]) ** 2 + (Z[..., None] - pts[:, 1]) ** 2
    c = d2.argmin(-1)
    H += (X - pts[c, 0]) * tilt[c, 0] + (Z - pts[c, 1]) * tilt[c, 1]
    nx, nz = np.sin(A) * .55, V * .25
    ny = -np.sqrt(np.clip(1 - nx ** 2 - nz ** 2, .1, 1))
    P = np.stack([X + H * nx * .5, Y + H * ny, Z + H * nz * .3], -1)

    def blur(a, k):
        for _ in range(k):
            q = np.pad(a, 1, mode="edge")
            a = (q[:-2, 1:-1] + q[2:, 1:-1] + q[1:-1, :-2] + q[1:-1, 2:] + 4 * a) / 8
        return a
    hollow = np.clip((blur(H, 40) - H) * 95, -1, 1)
    base = np.array(paint) * (1 + .35 * blur(rng.normal(0, 1, H.shape), 6) * 2.2)[..., None]
    wood = np.array([.42, .28, .16]) if not metal else np.array([.55, .53, .5])
    worn = np.clip(-hollow * 1.5 - .25, 0, 1) * np.clip(.55 + blur(rng.normal(0, 1, H.shape), 5) * 4, 0, 1)
    C = base * (1 - worn[..., None]) + wood * worn[..., None]
    lip = np.exp(-((D - 1.25) / .24) ** 2)[..., None] * (0 if metal or snout else .85)
    C = C * (1 - lip) + np.array([.26, .015, .012]) * lip
    dark = np.clip(np.maximum(np.clip(hollow, 0, 1) * 1.15, np.clip((1.12 - D) / .15, 0, 1)), 0, .97)[..., None]
    C = np.clip(C * (1 - dark) + np.array([.010, .008, .007]) * dark, 0, 1)
    off = np.array([0, tip[1] + (.040 if not snout else .03), tip[2] + .004])
    # the shell must clear the face under it
    verts = (P.reshape(-1, 3) * size) + off
    faces = [(j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i) for j in range(m - 1) for i in range(n - 1)]
    uv = [(v[0] * 4.2 + .5, v[2] * 4.2) for v in P.reshape(-1, 3)]
    src = skel.TOOLS / "src" / "materials" / ("Metal032" if metal else "Wood049")
    col = bpy.data.images.load(str(next(src.glob("*_Color.jpg"))))
    a = fit(pixels(col), 512)[..., :3]
    a = np.dstack([np.clip(a / a.mean((0, 1)) * .72, 0, 1), np.ones(a.shape[:2])])
    nim = picture("mask_n", fit(pixels(bpy.data.images.load(str(next(src.glob("*_NormalGL.jpg"))))), 512))
    o = new_mesh(name, verts, faces, rig, [material("maskmetal" if metal else "mask", picture("mask_c", a), nim, .42 if metal else .6, .9 if metal else 0)], uv)
    at = o.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    at.data.foreach_set("color", np.dstack([np.clip(C * 1.4, 0, 1), np.ones(H.shape)]).astype("f4").ravel())
    dec = o.modifiers.new("d", "DECIMATE")
    dec.ratio = .5
    with bpy.context.temp_override(object=o, active_object=o):
        bpy.ops.object.modifier_move_to_index(modifier="d", index=0)
        bpy.ops.object.modifier_apply(modifier="d")
    rigid(o, "head")
    at = lambda x, z: P[np.unravel_index(np.argmin((X - x) ** 2 + (Z - z) ** 2), X.shape)]
    # Teeth and tusks around the mouth
    TV, TF = [], []

    def cone(p, d, L, r):
        i = len(TV)
        d = Vector(d).normalized()
        q = d.to_track_quat("Z", "Y").to_matrix()
        for f, w in ((0, 1), (.55, .72)):
            for k in range(7):
                a = k / 7 * math.tau
                TV.append(Vector(p) + d * L * f + q @ Vector((math.cos(a) * r * w, math.sin(a) * r * w, 0)))
        TV.append(Vector(p) + d * L + Vector((0, -L * .18, 0)))
        for k in range(7):
            TF.extend([(i + k, i + (k + 1) % 7, i + 7 + (k + 1) % 7, i + 7 + k), (i + 7 + k, i + 7 + (k + 1) % 7, i + 14)])
    for up in (1, -1):
        for x in np.linspace(-rx * .82, rx * .82, 9):
            big = abs(abs(x) - rx * .62) < rx * .12
            ed = ry * math.sqrt(max(0, 1 - (x / rx) ** 2)) * 1.05
            p = at(x, mz + kind.get("curl", 5.0) * x * x + up * (ed + .004)) + np.array([0, .010, 0])
            cone(p, (x * 1.2, -.25, -up), (.030 if big else .013) * rng.uniform(.8, 1.2), .0052 if big else .0042)
    if kind.get("tusks"):
        for q in (-1, 1):
            cone(at(q * rx * .9, mz - ry * .6) + np.array([0, .006, 0]), (q * .55, -.7, 1.1), .075, .0085)
    TV = [Vector(v) * size + Vector(off) for v in TV]
    rigid(new_mesh(name + "_teeth", TV, TF, rig, [material("bone", color=(.60, .50, .33), rough=.38)]), "head")
    if kind.get("tongue"):
        L, k = kind["tongue"], 14
        TV, TF = [], []
        p = at(0, mz)
        for i in range(k + 1):
            t = i / k
            y = p[1] - .012 - .050 * math.sin(min(1, t * 1.7) * 1.5)
            z = p[2] - .006 - L * max(0, t - .12) ** 1.15
            w = .017 * (1 - .75 * t ** 2.5)
            TV += [(-w, y + .006, z), (-w * .5, y - .002, z), (0, y + .002, z), (w * .5, y - .002, z), (w, y + .006, z)]
        TF = [(i * 5 + j, i * 5 + j + 1, i * 5 + j + 6, i * 5 + j + 5) for i in range(k) for j in range(4)]
        rigid(new_mesh(name + "_tongue", [Vector(v) * size + Vector(off) for v in TV], TF, rig, [material("cloth_tongue", color=(.30, .02, .02), rough=.4)]), "head")
    for q in (-1, 1):
        e = at(q * ex, ez) * size + off
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=.0085 * size, location=(e[0], e[1] - .004, e[2]))
        o = bpy.context.object
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        o.data.materials.append(bpy.data.materials.get("ember") or material("ember", color=(1, .35, .06)))
        o.parent = rig
        o.modifiers.new("Armature", "ARMATURE").object = rig
        rigid(o, "head")


def blur2(a, k):
    for _ in range(k):
        q = np.pad(a, ((1, 1), (1, 1), (0, 0)), mode="edge")
        a = (q[:-2, 1:-1] + q[2:, 1:-1] + q[1:-1, :-2] + q[1:-1, 2:]) / 4
    return a


def beak(name, rig, b, long, pale=0):
    """Strips of linen wound round a head until nothing is left of the face, and two boards that open and close in front of it."""
    rng = np.random.default_rng(sum(map(ord, name)))
    z0 = rig.data.bones["head"].head_local.z
    co = np.array([v.co for v in b.data.vertices])
    top = co[co[:, 2] > z0 + .01]
    lo, hi = top.min(0), top.max(0)
    # Down over the chin and the top of the neck
    lo[2] = z0 - .062
    mid, half = (lo + hi) / 2, (hi - lo) / 2 + .012
    V, F, C = [], [], []

    def sheet(P, col, ring):
        m, n = P.shape[:2]
        k = len(V)
        V.extend(P.reshape(-1, 3).tolist())
        C.extend(np.clip(col, 0, 1).reshape(-1, 3).tolist())
        F.extend((k + j * n + i, k + j * n + (i + 1) % n, k + (j + 1) * n + (i + 1) % n, k + (j + 1) * n + i) for j in range(m - 1) for i in range(n if ring else n - 1))
    A, T = np.meshgrid(np.linspace(-math.pi, math.pi, 121), np.linspace(-1.45, 1.569, 100))
    n = np.stack([np.cos(T) * np.sin(A), -np.cos(T) * np.cos(A), np.sin(T)], -1)
    # Fuller than an egg, so that jaw and brow stay inside
    P = np.sign(n) * np.abs(n) ** .80 * half
    # Three windings, each at its own slant; the upper edge of every strip stands proud and lies in its own shadow
    H, shade = np.zeros(A.shape), np.ones(A.shape)
    for slant, wide, by in ((.30, .037, 0.0), (-.42, .046, .4), (.05, .041, .7)):
        q = (P[..., 2] + slant * P[..., 0] + .12 * P[..., 1] + .0035 * np.sin(A * 5 + by * 9)) / wide + by
        s = q % 1
        over = np.sin(np.floor(q) * 12.9 + by * 40) > -.1
        H = np.maximum(H, over * (.003 + .0085 * s))
        shade *= 1 - over * (.72 * np.exp(-(s / .11) ** 2) + .30 * np.exp(-((1 - s) / .05) ** 2))
    front = np.clip(-n[..., 1], 0, 1)
    stain = np.zeros(A.shape)
    for side in (-1, 1):
        ex, ez = side * .046, z0 + .088
        d2 = ((P[..., 0] - ex) / .021) ** 2 + ((P[..., 2] - ez) / .015) ** 2
        H -= .017 * np.exp(-d2) * (front > 0)
        stain = np.maximum(stain, np.exp(-d2 * .55) * (front > .2))
        # What has run down from there over the years
        stain = np.maximum(stain, .75 * np.exp(-((P[..., 0] - ex - .004 * np.sin(P[..., 2] * 90)) / .008) ** 2) * np.clip((ez - P[..., 2]) / .02, 0, 1) * np.clip(1 - (ez - P[..., 2]) / .085, 0, 1) * (front > .2))
    linen_ = np.array([.60, .56, .48]) if pale else np.array([.40, .345, .27])
    dirt = .9 + .26 * np.sin(A * 3 + T * 7) * np.sin(T * 11) + rng.normal(0, .05, A.shape)
    col = linen_ * (shade * dirt)[..., None]
    col = col * (1 - stain[..., None] * .9) + np.array([.055, .018, .012]) * stain[..., None] * .9
    sheet(P + n * H[..., None] + mid, col, False)

    def mesh(part, mat, uv):
        o = new_mesh(name + part, V, F, rig, [mat], uv)
        at = o.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        at.data.foreach_set("color", np.dstack([np.array(C)[None] if part == "_mask" else np.ones((1, len(C), 3)), np.ones((1, len(C)))]).astype("f4").ravel())
        rigid(o, "head")
        V.clear(), F.clear(), C.clear()
    sheet_ = np.repeat(np.repeat(col, 5, 0), 5, 1)
    sheet_ = np.clip(blur2(sheet_, 6) * (1 + rng.normal(0, .06, sheet_.shape[:2]))[..., None], 0, 1)
    wrap = material("cloth_wrap", picture("wrap_c", np.dstack([sheet_, np.ones(sheet_.shape[:2])]).astype("f4")), rough=.95)
    mesh("_linen", wrap, [((i % 121 + .5) / 121, (i // 121 + .5) / 100) for i in range(len(V))])
    # The two boards
    root = np.array([0, lo[1] + .026, z0 + .006])
    for up, L in ((1, long), (-1, long * .90)):
        t = np.linspace(0, 1, 34)[:, None]
        a = np.linspace(0, math.tau, 26, endpoint=False)[None]
        w = .052 * (1 - t) ** .75 + .0045
        h = (.050 if up > 0 else .026) * (1 - t) ** .8 + .004
        crown = np.sin(a) * up
        x = np.cos(a) * w
        z = np.where(crown > 0, crown * h, crown * .006) * up
        y = -t * L
        gape = (.055 if up > 0 else -.16) * t * L
        droop = -(.15 if up > 0 else .10) * t ** 2.2 * L
        z = z + gape + droop + up * .005
        P = np.stack(np.broadcast_arrays(x, y, z), -1) + root
        grain = 1 + .16 * np.sin(np.cos(a) * 34 + t * 5) + .10 * np.sin(np.cos(a) * 81 + t * 11) + rng.normal(0, .04, x.shape)
        wood = (np.array([.56, .49, .37]) if pale else np.array([.34, .235, .14])) * grain[..., None]
        inside = np.clip(-crown * 6, 0, 1)[..., None] * np.ones((34, 1, 1))
        wood = wood * (1 - inside) + np.array([.17, .018, .014]) * inside
        tip = np.clip((t - .72) / .28, 0, 1)[..., None] * .75
        wood = wood * (1 - tip) + np.array([.05, .03, .025]) * tip
        sheet(P, np.broadcast_to(wood, P.shape), True)
        k = len(V)
        F.append(tuple(range(k - 26, k)) if up < 0 else tuple(range(k - 1, k - 27, -1)))
    src = skel.TOOLS / "src" / "materials" / "Wood049"
    a = fit(pixels(bpy.data.images.load(str(next(src.glob("*_Color.jpg"))))), 512)[..., :3]
    a = np.dstack([np.clip(a / a.mean((0, 1)) * .72, 0, 1), np.ones(a.shape[:2])])
    nim = picture("mask_n", fit(pixels(bpy.data.images.load(str(next(src.glob("*_NormalGL.jpg"))))), 512))
    mesh("_mask", material("mask", picture("mask_c", a), nim, .75, 0), [(v[1] * 1.6, v[0] * 4.2 + v[2] * 2.0) for v in V])


def drop(b):
    rig = b.parent
    for o in ([*rig.children_recursive] if rig else [b]):
        bpy.data.objects.remove(o, do_unlink=True)
    if rig:
        bpy.data.objects.remove(rig, do_unlink=True)


def make_body(name, macro, face, skin):
    m = TargetService.get_default_macro_info_dict()
    m.update(macro)
    m["race"] = {"asian": 0, "caucasian": 1, "african": 0}
    b = HumanService.create_human(macro_detail_dict=m)
    b.name = name
    for t, w in (face or {}).items():
        p = TargetService.target_full_path(t)
        if not p:
            p = next((str(q) for q in DATA.glob(f"targets/*/{t}.target")), None)
        if not p:
            print("no target", t)
            continue
        TargetService.load_target(b, p, weight=w, name=t)
    HumanService.add_builtin_rig(b, "game_engine")
    TargetService.bake_targets(b)  # the chosen shape becomes the base shape
    if skin:
        HumanService.set_character_skin(str(find("skins", skin, "mhmat")), b, skin_type="MAKESKIN")
    return b


def lathe(prof, seg):
    V = [(r * math.cos(a), r * math.sin(a), z) for r, z in prof for a in (k / seg * math.tau for k in range(seg))]
    F = [(i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k) for i in range(len(prof) - 1) for k in range(seg)]
    return V, F


BONES = {}
WHO = [""]


def build(name):
    c = CAST[name]
    WHO[0] = name
    bpy.ops.wm.read_homefile(use_empty=True)
    rng = np.random.default_rng(abs(hash(name)) % 2 ** 32 if False else sum(map(ord, name)))
    percht = c.get("percht")
    fair = {} if percht or name in PLAIN else FAIR_M if c["body"]["gender"] else FAIR_W
    if c["body"]["age"] < .3:
        fair = {k: w * .45 for k, w in fair.items() if "chin" not in k and "cheek" not in k}
    b = make_body(name, c["body"], {**fair, **c.get("face", {})}, c.get("skin", "middleage_caucasian_male"))
    rig = b.parent
    BONES.clear()
    BONES.update({x.name: 1 for x in rig.data.bones})
    if not percht:
        FaceService.load_targets(b, load_microsoft_visemes=False, load_meta_visemes=True, load_arkit_faceunits=True)
        for k in list(b.data.shape_keys.key_blocks)[1:]:
            if TargetService.decode_shapekey_name(k.name) not in KEEP_FACE and k.name not in KEEP_FACE:
                b.shape_key_remove(k)
    add = lambda kind, n, t: HumanService.add_mhclo_asset(str(find(kind, n, "mhclo")), b, asset_type=t, subdiv_levels=0, material_type="MAKESKIN")
    brow = None
    if not percht:
        o = add("eyes", "low-poly", "Eyes")
        im = bpy.data.images.load(str(DATA / "eyes/materials" / f"{c.get('eyes', 'brown')}_eye.png"))
        o.data.materials.clear()
        o.data.materials.append(material("eye_glow" if c.get("glow") else "eye", picture(name + "_eye", fit(pixels(im), 512)), rough=.12))
        teeth = add("teeth", "teeth_base", "Teeth")
        restyle(teeth, "teeth", (.75, .70, .62), .6, 512, rough=.35)
        restyle(add("eyelashes", "eyelashes01", "Eyelashes"), "hair_lash", (.06, .05, .04), 0, 256, True)
        if c.get("brow"):
            brow = add("eyebrows", c["brow"][0], "Eyebrows")
    # Hair is grown further below; the ready-made pieces only show where
    guides = [(n, t, add("clothes", n, "Clothes")) for n, t in c.get("beard", [])]
    cap = add("hair", "short04", "Hair") if not percht else None
    if c.get("horns"):
        n, s = c["horns"]
        o = add("clothes", n, "Clothes")
        restyle(o, "horn", c.get("horn_tint", (.20, .155, .115)), .1, 1024, rough=.55)
        if o.data.shape_keys:
            o.shape_key_clear()
        # Horns grow from their roots
        for side in (-1, 1):
            vs = [v for v in o.data.vertices if v.co.x * side > 0]
            if not vs:
                continue
            hc = Vector((0, rig.data.bones["head"].head_local.y, rig.data.bones["head"].head_local.z + .08))
            root = min(vs, key=lambda v: (v.co - hc).length).co.copy()
            for v in vs:
                v.co = root + (v.co - root) * s
    wear = []
    for i, (n, t, k) in enumerate(c.get("wear", [])):
        o = add("clothes", n, "Clothes")
        wear.append((LAYER.index(next(q for q in LAYER if q in n)), n, o))
        sheer = n in ("lace_up_blouse", "charity_veil1", "winter_coat", "long_full_skirt")
        restyle(o, f"cloth_{n}", t, k, 2048, sheer)
    if FaceService and not percht:
        FaceService.interpolate_targets(b)
    closed = [m.vertex_group for m in b.modifiers if m.type == "MASK" and any(q in m.vertex_group.lower() for q in ("boot", "glove"))]
    for m in list(b.modifiers):
        if m.type == "MASK":
            b.modifiers.remove(m)
    ExportService.bake_modifiers_remove_helpers(b, bake_masks=False, remove_helpers=True)
    for o in rig.children:
        if o is not b and o.type == "MESH":
            for m in list(o.modifiers):
                if m.type in ("MASK", "SUBSURF"):
                    o.modifiers.remove(m)
    # Skin: one material, one texture
    tint = c.get("skin_tint", (1, 1, 1))
    if percht:
        b.data.materials.clear()
        b.data.materials.append(material("cloth_hide", color=tuple(v * .5 for v in c["fur"][0]), rough=.95))
        for p in b.data.polygons:
            p.material_index = 0
    else:
        img = next((n.image for m in b.data.materials if m for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image and "normal" not in (n.label + n.name).lower()), None)
        nim = next((n.image for m in b.data.materials if m for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image and "normal" in (n.label + n.name).lower()), None)
        a = fit(pixels(img), 2048)
        a[..., :3] = np.clip(a[..., :3] * np.array(tint), 0, 1)
        m = material("skin", picture(f"{name}_skin", a), picture(f"{name}_skin_n", fit(pixels(nim), 2048)) if nim else None, .5)
        b.data.materials.clear()
        b.data.materials.append(m)
        for p in b.data.polygons:
            p.material_index = 0
    long = [o for _, n, o in wear if any(q in n for q in ("skirt", "monk_robe", "kimono", "medieval_dress", "wizard_robe", "f_dress")) and "hood" not in n]
    for _, n, o in wear:
        if n == "sherpa_hat": # its cords would hang through the cape
            low = rig.data.bones["neck_01"].tail_local.z + .012
            e = bmesh.new()
            e.from_mesh(o.data)
            bmesh.ops.delete(e, geom=[v for v in e.verts if (o.matrix_world @ v.co).z < low], context="VERTS")
            e.to_mesh(o.data)
            e.free()
    wear = [o for _, _, o in sorted(wear, key=lambda q: q[0])]
    stains = {}
    if c.get("mitre"):
        mitre(rig, b)
    if not percht:
        # The teeth a little further in, or one shows at the corner of a closed mouth
        for l in [teeth.data.vertices] + [k.data for k in (teeth.data.shape_keys.key_blocks if teeth.data.shape_keys else [])]:
            for v in l:
                v.co = (v.co.x * .93, v.co.y + .0025, v.co.z)
        groom(c, b, rig, cap, guides, brow, wear, rng, stains)
    if wear:
        keep = b.data.attributes.new("was", "INT", "POINT")
        keep.data.foreach_set("value", np.arange(len(b.data.vertices), dtype="i4"))
        dress.layers(b, wear, closed, long)
        was = np.empty(len(b.data.vertices), "i4")
        b.data.attributes["was"].data.foreach_get("value", was)
        b.data.attributes.remove(b.data.attributes["was"])
        if b in stains:
            stains[b] = stains[b][was]
    for o in wear:
        dress.metric(o)
    over = overclothes(c, b, rig, wear, rng)
    for o in over:
        dress.metric(o)
    dress.shade([b] + wear + over, [b] + wear + over, stains, body=b)
    W = weights(b)
    if c.get("hooves") or percht and not c.get("beak"):
        hoof(name, rig, b, W, split=bool(c.get("hooves")))
        W = weights(b)
    if c.get("beak"):
        beak(name, rig, b, **c["beak"])
    if c.get("fur") and c["fur"][1]:
        t, n, L = c["fur"]
        fur("fur_coat", b, rig, t, n, L, c.get("fur_parts", ("pelvis", "spine", "clavicle", "upperarm", "lowerarm", "thigh", "calf", "neck") if not c.get("wear") else ("spine_03", "clavicle", "upperarm", "neck")), W, rng)
    if c.get("mantle"):
        t, n, L = c["mantle"]
        whole = make_body(name + "_w", c["body"], None, None)
        ExportService.bake_modifiers_remove_helpers(whole, bake_masks=True, remove_helpers=True)
        fur("fur_mantle", whole, rig, t, n, L, ("clavicle", "neck", "spine_03", "upperarm"), weights(whole), rng, .045, rig.data.bones["upperarm_l"].head_local.z - .035)
        drop(whole)
    if c.get("mask"):
        carve(name + "_mask", rig, b, c["mask"], c["paint"], c.get("metal"))
        # A shaggy hood behind the mask
        whole = make_body(name + "_w", c["body"], None, None)
        ExportService.bake_modifiers_remove_helpers(whole, bake_masks=True, remove_helpers=True)
        co = np.array([v.co for v in whole.data.vertices])
        hy = rig.data.bones["head"].head_local.y
        brow = co[:, 2].max() - .075  # above the mask the hood comes forward over the forehead
        ww = [w if co[i][1] > hy - .045 or co[i][2] > brow else [("Root", 1)] for i, w in enumerate(weights(whole))]
        fur("fur_hood", whole, rig, c["fur"][0], 520, .16, ("head", "neck"), ww, rng, .018, comb=(0, 1.1, .2))
        drop(whole)
    if c.get("bells"):
        bells(rig, c["bells"], b)
    if c.get("chain"):
        chain(rig)
    if c.get("claws"):
        claws(rig, b)
    finish(name, rig)


def woven(name, tint, stripe=None, n=512):
    """Wool or linen in one tone, with a few woven stripes along the hem."""
    a = np.ones((n, n, 4), "f4")
    a[..., :3] = np.array(tint)
    if stripe:
        y = np.arange(n) / n
        for at, w in ((.30, .014), (.335, .005), (.265, .005)):
            a[np.abs(y - at) < w, ..., :3] = np.array(stripe)
    return material(f"cloth_{name}", picture(f"{name}_c", a), rough=.95)


def linen(tint, n=512):
    """An apron: its shape, a worked border above the hem, and the marks of the kitchen."""
    y, x = np.mgrid[0:n, 0:n] / n
    a = np.ones((n, n, 4), "f4")
    a[..., :3] = np.array(tint)
    t, u = 1 - y, np.abs(x - .5) * 3
    edge = .92 - .10 * np.clip((t - .66) / .10, 0, 1) ** 3
    a[..., 3] = (u < edge) & (t < .76)
    for at, w in ((.665, .004), (.70, .004)):
        a[np.abs(t - at) < w, :3] *= .55
    a[(np.abs(t - .6825) < .010) & ((x * 60) % 1 < .5), :3] *= .62
    rng = np.random.default_rng(4)
    for _ in range(26):
        cx, cy, r = rng.uniform(.25, .75), rng.uniform(.4, .95), rng.uniform(.01, .06)
        a[..., :3] *= (1 - .16 * np.exp(-(((x - cx) ** 2 + (y - cy) ** 2) / r ** 2)))[..., None]
    return material("cloth_apron", picture("apron_c", a, True), rough=.95, alpha=True)


def overclothes(c, b, rig, wear, rng):
    """What people put on over everything else when they go out into the snow."""
    out = []
    if c.get("apron"):
        out += dress.apron(next(o for o in wear if "skirt" in o.name), rig, new_mesh, linen(c["apron"]), woven("band", c["apron"]))
    if c.get("scarf"):
        out.append(dress.scarf(b, wear, rig, new_mesh, woven("scarf", *c["scarf"]), rng))
    if c.get("shawl"):
        tint, stripe, low = c["shawl"]
        whole = make_body(WHO[0] + "_w", c["body"], None, None)
        ExportService.bake_modifiers_remove_helpers(whole, bake_masks=True, remove_helpers=True)
        o, V = dress.drape("shawl", whole, wear, rig, new_mesh, woven("shawl", tint, stripe), rng, low, W=weights(whole))
        drop(whole)
        sheet = bpy.data.images.get(f"{WHO[0]}_strands")
        a = pixels(sheet).copy()
        a[..., :3] = np.clip(a[..., :3] * np.array(tint) * 1.2, 0, 1)
        dress.fringe(V[-2], o, rig, material("fur_fringe", picture("fringe_c", a, True), rough=.8, alpha=True), new_mesh, rng)
        out.append(o)
    return out


# From the skin outwards
LAYER = ["pants", "trousers", "blouse", "dress", "sweater", "boots", "skirt", "tunic", "kimono", "robe_hood", "robe", "gloves", "coat", "veil", "beanie", "cap", "hat"]


def groom(c, b, rig, cap, guides, brow, wear, rng, stains):
    """Hair and beard, and the shadow of their roots on the skin."""
    n = len(b.data.vertices)
    stain = np.ones((n, 4), "f4")
    base = np.array([.62, .45, .36])
    solid = dress.tree([b] + wear)
    scalp = dress.region(b, cap)
    ears = np.zeros(n, bool)
    for s in "lr":
        with gzip.open(TargetService.target_full_path(f"{s}-ear-scale-incr"), "rt") as f:
            for l in f:
                q = l.split()
                if len(q) == 4 and q[0].isdigit() and int(q[0]) < n and max(abs(float(v)) for v in q[1:]) > .03:
                    ears[int(q[0])] = True
    head = rig.data.bones["head"].head_local
    co = np.array([v.co for v in b.data.vertices])
    scalp &= co[:, 2] > head.z - .03
    # The ready-made cap leaves a high forehead: the hair starts one step of the mesh lower, in front and at the temples
    uv = layout(b)
    front = (co[:, 1] < head.y + .01) & ((co[:, 2] > head.z + .075) | (c.get("hair", ("",))[0] not in ("long", "braids")) & (np.abs(co[:, 0]) > .058) & (co[:, 2] > head.z + .035)) & ~near_uv(uv, (.838, .482), (.030, .036)) & ~near_uv(uv, (.838, .554), (.030, .036))
    e = np.array([x.vertices[:] for x in b.data.edges])
    grown = scalp.copy()
    grown[e[scalp[e[:, 1]], 0]] = True
    grown[e[scalp[e[:, 0]], 1]] = True
    scalp |= grown & front
    if not c["body"]["gender"]:
        # Women's foreheads are lower still
        g = scalp.copy()
        g[e[scalp[e[:, 1]], 0]] = True
        g[e[scalp[e[:, 0]], 1]] = True
        scalp |= g & front & (co[:, 2] > head.z + .10 * min(1, (co[scalp, 2].max() - head.z) / .185))
    # No bare spots in the middle of it
    for _ in range(3):
        k, h = np.zeros(n), np.zeros(n)
        for i, j in ((0, 1), (1, 0)):
            np.add.at(k, e[:, i], 1)
            np.add.at(h, e[:, i], scalp[e[:, j]])
        scalp |= (h / np.maximum(k, 1) > .6) & (co[:, 2] > head.z + .10)
    # None on the ears themselves, and no patch of it apart from the rest
    skull = dress.skull(b, ears)
    out = np.linalg.norm(skull - co, axis=1)
    ear = out > min(.012, out.max() * .6)
    at = co[ear & (co[:, 0] > 0)]
    lo, hi = at.min(0), at.max(0)
    m = (hi + lo) / 2
    rise, back = (co[:, 2] - m[2]) / (hi[2] - lo[2]), (co[:, 1] - m[1]) / (hi[1] - lo[1])
    scalp |= (np.abs(co[:, 0]) > lo[0] - .03) & (rise > .1) & (rise < 2) & (back > -.5 - .5 * np.maximum(rise - .6, 0)) & (back < 2) & (rise + back > .45)
    scalp &= ~ear
    burns = c["body"]["gender"] and c["body"]["age"] > .3
    if not burns:
        # Women and children have none in front of the ear, only what is combed back over its top
        scalp &= (co[:, 1] > m[1]) | (rise > .25)
    whole = np.zeros(n, bool)
    whole[np.where(scalp)[0][np.argmax(co[scalp, 2])]] = True
    for _ in range(120):
        for i, j in ((0, 1), (1, 0)):
            whole[e[whole[e[:, i]] & scalp[e[:, j]], j]] = True
    scalp = whole
    inside = scalp.copy()
    lips = near_uv(uv, (.910, .515), (.0125, .026)) | near_uv(uv, (.877, .515), (.007, .018))
    bpy.data.objects.remove(cap, do_unlink=True)
    sheet = pixels(dress.strands(picture, rng))
    def mat(name, t):
        a = sheet.copy()
        a[..., :3] = np.clip(a[..., :3] * np.array(t) * 1.7, 0, 1)
        return material(name, picture(name + "_c", a, True), rough=.6, alpha=True)
    if c.get("hat"):
        wear.append(dress.felt_hat(b, rig, scalp, new_mesh, material("cloth_hat", picture("hat_c", np.ones((8, 8, 4)) * np.array([*c["hat"], 1])), rough=.95), rng, c.get("hat_back", 0.0)))
        solid = dress.tree([b] + wear)
    if c.get("hair"):
        style, t = c["hair"]
        cover = [o for o in wear if any(q in o.name.lower() for q in ("hat", "cap", "beanie", "veil"))] + [o for o in rig.children if o.name in ("mitre", "band")]
        over = [o for o in wear if o not in cover]
        made = dress.grow(style, t, b, rig, scalp, dress.tree([b] + over) if style == "long" else dress.around(b, skull, over), dress.tree(cover) if cover else None, rng, mat("hair_strands", t), new_mesh, burn=(hi[2] - .012, m[1], burns))
        # The roots darken the scalp, but not the skin that can be seen in front of them
        deep = inside.copy()
        deep[e[~inside[e[:, 1]], 0]] = False
        deep[e[~inside[e[:, 0]], 1]] = False
        stain[deep] = [*np.clip(np.array(t) ** 2.2 * 2, 0, 1), 0]
    if brow:
        im = next(n.image for m in brow.data.materials if m for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image and n.image.size[0])
        dress.brows(brow, pixels(im)[..., 3], b, rig, rng, mat("hair_arch", c["brow"][1]), new_mesh)
        bpy.data.objects.remove(brow, do_unlink=True)
    for k, (kind, t, g) in enumerate(guides):
        m = dress.region(b, g, .03) & (co[:, 2] > head.z - .09) & ~lips
        if "moustache" not in kind and any("moustache" in q[0] for q in guides):
            m &= ~((uv[:, 0] < .908) & near_uv(uv, (.895, .515), (.022, .036))) # the lip belongs to the moustache
        bpy.data.objects.remove(g, do_unlink=True)
        if m.sum() < 8:
            print("no room for", kind)
            continue
        dress.beard(kind, b, rig, m, rng, mat(f"hair_beard{k}", t), new_mesh, solid)
        stubble = np.ones((n, 3), "f4")
        stubble[m] = np.clip(np.array(t) / base, 0, 1) * .65 + .22
        stain[:, :3] *= soften(b, stubble, 3)
    stains[b] = soften(b, stain, 1)


def layout(b):
    """Where each point of the body lies in the picture of its skin (top left is 0, 0)."""
    me = b.data
    uv = np.empty(len(me.loops) * 2, "f4")
    me.uv_layers[0].data.foreach_get("uv", uv)
    vi = np.empty(len(me.loops), "i4")
    me.loops.foreach_get("vertex_index", vi)
    out = np.zeros((len(me.vertices), 2))
    out[vi] = uv.reshape(-1, 2)
    out[:, 1] = 1 - out[:, 1]
    return out


def near_uv(uv, c, r):
    return (((uv - np.array(c)) / np.array(r)) ** 2).sum(1) < 1


def soften(b, a, times):
    """Spread values over neighbouring points, so that no edge follows the mesh."""
    e = np.array([x.vertices[:] for x in b.data.edges])
    for _ in range(times):
        s, k = a.copy(), np.ones((len(a), 1), "f4")
        for i, j in ((0, 1), (1, 0)):
            np.add.at(s, e[:, i], a[e[:, j]])
            np.add.at(k, e[:, i], 1)
        a = s / k
    return a


def hoof(name, rig, b, W, split):
    """Take the bare feet off and put hooves (or bound hide boots) in their place."""
    gone = [i for i, w in enumerate(W) if w and max(w, key=lambda q: q[1])[0].startswith(("foot", "ball"))]
    zs = {s: rig.data.bones[f"foot_{s}"].head_local.copy() for s in "lr"}
    bpy.context.view_layer.objects.active = b
    bm = bmesh.new()
    bm.from_mesh(b.data)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.verts[i] for i in gone], context="VERTS")
    bm.to_mesh(b.data)
    bm.free()
    mat = material("horn_hoof", color=(.035, .03, .028), rough=.45) if split else material("cloth_boot", color=(.020, .014, .010), rough=.9)
    for s, sx in (("l", 1), ("r", -1)):
        a = zs[s]
        L = .13 if split else .2
        prof = [(.050, a.z + .03), (.056, a.z - .02), (.066 if split else .055, .03), (.072 if split else .058, .0)]
        V, F = lathe(prof, 14)
        V = [(a.x + x * (1.0 if split else .85), a.y - L * .28 + y * (1.25 if split else 2.1) - (.035 if z < .05 else 0), z) for x, y, z in V]
        if split:
            V = [(x + (.012 * (1 if x > a.x else -1) if y < a.y - .06 and z < .05 else 0), y, z) for x, y, z in V]
        i = len(V)
        V.append((a.x, a.y - L * .28, 0))
        F += [(3 * 14 + k, i, 3 * 14 + (k + 1) % 14) for k in range(14)]
        rigid(new_mesh(f"hoof_{s}", V, F, rig, [mat]), f"foot_{s}")


def bells(rig, n, b):
    p = rig.data.bones["pelvis"].head_local
    co = [v.co for v in b.data.vertices if abs(v.co.z - p.z) < .05]
    reach = p.z * .19
    co = [v for v in co if abs(v.x) < reach]
    back, wide = (max(v.y for v in co), max(v.x for v in co)) if co else (p.y + p.z * .13, p.z * .17)
    mat = material("brass", color=(.42, .27, .10), rough=.35, metal=1)
    strap = material("cloth_strap", color=(.05, .035, .025), rough=.8)
    V, F = lathe([(1, .025), (1.03, .0), (1, -.025)], 28)
    rigid(new_mesh("belt", [(x * (wide + .035), y * (back - p.y + .05) + p.y, z * 1.6 + p.z + .03) for x, y, z in V], F, rig, [strap]), "pelvis")
    for i in range(n):
        a = (i - (n - 1) / 2) * .55
        r = .062 if n < 4 else .05
        prof = [(.12, 1.0), (.45, .96), (.72, .7), (.80, .35), (1.0, .02), (1.04, .0), (.9, .03), (.7, .3)]
        V, F = lathe(prof, 16)
        x0, y0 = math.sin(a) * (wide + .07), p.y + math.cos(a) * (back - p.y + .085)
        rigid(new_mesh(f"bell_{i}", [(x0 + x * r, y0 + y * r, p.z - .13 + z * r * 1.9) for x, y, z in V], F, rig, [mat]), "pelvis")


def chain(rig):
    """Broken chain across the chest and hanging from the wrist."""
    mat = material("iron", color=(.17, .15, .14), rough=.5, metal=1)
    B = rig.data.bones

    def links(pts, bone, r=.021):
        for i, (p, q) in enumerate(zip(pts, pts[1:])):
            p, q = Vector(p), Vector(q)
            bpy.ops.mesh.primitive_torus_add(major_segments=10, minor_segments=5, major_radius=r, minor_radius=r * .26)
            o = bpy.context.object
            d = (q - p).normalized()
            m = d.to_track_quat("X", "Z").to_matrix().to_4x4() @ Matrix.Rotation(math.pi / 2 * (i % 2), 4, "X") @ Matrix.Diagonal((1.45, 1, 1, 1))
            m.translation = (p + q) / 2
            o.data.transform(m)
            o.data.materials.append(mat)
            o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
            o.parent = rig
            o.modifiers.new("Armature", "ARMATURE").object = rig
            rigid(o, bone)

    s, p = B["spine_03"].head_local, B["pelvis"].head_local
    n = 26
    links([(math.sin(t) * .245, s.y + .0 - math.cos(t) * .215, s.z + .10 + math.sin(t) * .17) for t in (i / n * math.tau for i in range(n + 1))], "spine_02", .024)
    h = B["lowerarm_l"].tail_local if False else B["hand_l"].head_local
    links([(h.x + math.cos(t) * .052, h.y + math.sin(t) * .052, h.z + .02) for t in (i / 8 * math.tau for i in range(9))], "lowerarm_l", .02)
    links([(h.x, h.y - .02, h.z - .03 - i * .047) for i in range(9)], "lowerarm_l", .02)


def mitre(rig, b):
    h = rig.data.bones["head"].head_local
    base = max(v.co.z for v in b.data.vertices) - .062
    n, rows, tall, low = 48, 10, .285, .115
    # Two stiff leaves, before and behind, each running up to its own point; from the side a deep notch stands open between them
    crown = lambda c: low + (tall - low) * (1 - abs(c) ** 1.35)

    def leaf(k, z, out=0.0):
        a = k / n * math.tau
        r = 1 + .10 * math.sin(min(z / tall, 1) * math.pi * .62)
        lean = 1 - .30 * max(z / tall - .25, 0) ** 1.5
        return (math.cos(a) * (.094 * r + out), h.y - .012 + math.sin(a) * (.114 * lean + out), base + z)
    V = [leaf(k, crown(math.cos(k / n * math.tau)) * i / (rows - 1)) for i in range(rows) for k in range(n)]
    F = [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k) for i in range(rows - 1) for k in range(n)]
    # The lining sags from one leaf to the other
    top, mid = (rows - 1) * n, len(V)
    for k in range(n // 2 + 1):
        x, _, _ = V[top + k]
        V.append((x * .97, h.y - .012, base + low - .012))
    for k in range(n // 2):
        F.append((top + k, top + k + 1, mid + k + 1, mid + k))
        F.append((mid + k, mid + k + 1, top + (n - k - 1) % n, top + (n - k) % n))
    rigid(new_mesh("mitre", V, F, rig, [material("cloth_mitre", color=(.15, .014, .022), rough=.7)]), "head")
    gold = material("brass_gold", color=(.52, .33, .12), rough=.48, metal=.7)
    V, F = [], []

    def strip(rail):
        m = len(V)
        for lo, hi in rail:
            V.extend((lo, hi))
        F.extend((m + 2 * i, m + 2 * i + 2, m + 2 * i + 3, m + 2 * i + 1) for i in range(len(rail) - 1))
    edge = lambda k: crown(math.cos(k / n * math.tau))
    strip([(leaf(k, .002, .003), leaf(k, .036, .003)) for k in range(n + 1)])
    strip([(leaf(k, edge(k) - .014, .003), leaf(k, edge(k) + .002, .003)) for k in range(n + 1)])
    for c in (n / 4, 3 * n / 4):
        strip([(leaf(c + 1.1, z, .003), leaf(c - 1.1, z, .003)) for z in (.036 + (tall - .05) * i / 9 for i in range(10))])
    rigid(new_mesh("band", V, F, rig, [gold]), "head")


def claws(rig, b):
    mat = material("horn_claw", color=(.045, .035, .03), rough=.35)
    for s in "lr":
        for f in ("thumb", "index", "middle", "ring", "pinky"):
            bone = rig.data.bones[f"{f}_03_{s}"]
            a, t = bone.head_local, bone.tail_local
            d = (t - a).normalized()
            q = d.to_track_quat("Z", "Y").to_matrix()
            V = [a + d * .012 + q @ Vector((math.cos(k / 6 * math.tau) * .0085, math.sin(k / 6 * math.tau) * .0085, 0)) for k in range(6)] + [a + d * .078 + Vector((0, 0, -.018))]
            rigid(new_mesh(f"claw_{f}_{s}", V, [(k, (k + 1) % 6, 6) for k in range(6)], rig, [mat]), bone.name)


def finish(name, rig):
    skel.canonical(rig)
    rig.name = "rig"
    # Meshes that share a material can be one surface
    by = {}
    for o in list(rig.children):
        if o.type != "MESH":
            continue
        for g in list(o.vertex_groups):
            if g.name not in BONES:
                o.vertex_groups.remove(g)
        key = "+".join(m.name.split(".")[0] for m in o.data.materials if m)
        by.setdefault((bool(o.data.shape_keys), key), []).append(o)
    for (keys, _), l in by.items():
        if keys or len(l) < 2:
            continue
        for o in l[1:]:
            o.data.materials[0] = l[0].data.materials[0]
        with bpy.context.temp_override(active_object=l[0], object=l[0], selected_objects=l, selected_editable_objects=l):
            bpy.ops.object.join()
    tris = 0
    for o in rig.children:
        if o.type == "MESH":
            for m in list(o.modifiers):
                if m.type != "ARMATURE":
                    o.modifiers.remove(m)
            if o.data.shape_keys:
                for k in o.data.shape_keys.key_blocks[1:]:
                    k.value = 0
                    k.name = TargetService.decode_shapekey_name(k.name)
            tris += sum(len(p.vertices) - 2 for p in o.data.polygons)
    for o in list(bpy.data.objects):
        if o is not rig and o.parent is not rig:
            bpy.data.objects.remove(o, do_unlink=True)
    f = OUT / f"{name}.gltf"
    for go in range(6):
        try:
            bpy.ops.export_scene.gltf(filepath=str(f), export_animations=False, export_yup=True, export_tangents=False, export_morph_normal=False, export_def_bones=False, export_format="GLTF_SEPARATE", export_texture_dir="tex", export_image_format="AUTO", export_vertex_color="ACTIVE", export_all_vertex_colors=False)
            break
        except RuntimeError:  # something else has the old file open for a moment
            if go == 5:
                raise
            time.sleep(3)
    print(f"PERSON {name}: {tris} tris, {f.stat().st_size / 1e6:.1f} MB, hips {rig.data.bones['pelvis'].head_local.z:.3f}, height {max((v.co.z for o in rig.children if o.type == 'MESH' for v in o.data.vertices)):.2f}, {len(rig.children)} meshes")
    if "blend" in sys.argv:
        bpy.ops.wm.save_as_mainfile(filepath=str(skel.TOOLS / "tmp" / f"{name}.blend"))


if __name__ == "__main__":
    want = [a for a in sys.argv[sys.argv.index("--") + 1:] if a in CAST] if "--" in sys.argv else []
    for n in want or CAST:
        build(n)
