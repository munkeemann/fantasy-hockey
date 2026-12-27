"""Builds every Frostbreak skater look from the Spoken Realms characters (background Blender, below-normal priority,
three at a time), then the KayKit mannequin the clips are authored on.

  python tools/skaters/build_all.py [looks...] [--kaykit] [--sheet <clips>]

Writes assets/skaters_original/<look>.glb, or assets/skaters/<look>_lowpoly.glb (+ .json: height, stick length, clips): skater_files.py. Run Godot --import afterwards.
"""
import os, re, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
# Blender: $BLENDER, else on the PATH, else where it is on the first dev PC
BLENDER = os.environ.get("BLENDER") or shutil.which("blender") or r"E:\Blender\blender-5.2.2-windows-x64\blender.exe"
SR = os.path.join(ROOT, "assets", "characters")             # every character of the D&D game (see its README)
KAYKIT = os.path.join(SR, "kaykit", "Rig_Medium_General.glb")
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from skater_files import skater_file      # noqa: E402

# Both goalies are built one height (#102, Sean: "the greenskin team goalie is significantly larger than the realm goalie"):
# in their stance the top of the head stands about 1.2 times the crossbar, as in his photo (2.3 and 2.55 m before).
GOALIE_H = 2.05
# look -> (character in assets/characters, height on the ice in metres, goalie, recolor.py rule or "")
LOOKS = {
    "realm_heavy": ("hero_barbarian", 2.0, False, "green>skin"),   # a green half-orc: a human tan, not a greenskin
    "realm_medium": ("hero_fighter", 1.88, False, ""),
    "realm_light": ("hero_rogue", 1.78, False, "green>blue"),      # green cloak and hood: the Realm's blue
    "realm_goalie": ("mon_dark_knight", GOALIE_H, True, ""),   # the guard is too slight to fill a net (see docs/skaters)
    "greenskins_heavy": ("mon_orc_warlord", 2.2, False, ""),
    "greenskins_medium": ("mon_orc", 2.02, False, ""),
    "greenskins_light": ("mon_goblin", 1.3, False, ""),
    "greenskins_goalie": ("mon_troll", GOALIE_H, True, "blue>bog"),   # #486: a blue troll read as the blue side's
    # the Ranger (#115, the owner: "I want the Ranger to be an elf with a cloak"): the D&D game's wood elf ranger, hooded
    # cloak and quiver her own; her green cloak and leathers the Realm's blue
    "realm_ranger": ("hero_ranger", 1.92, False, "green>blue"),
    # its Greenskins counterpart: the lean orc huntress in a leather jerkin (not the bare-chested Sniper, hidden since #242, mon_orc, nor
    # the goblin Dangler), with a hooded cloak and a quiver modelled onto her (CLOAK)
    "greenskins_ranger": ("body_orc_f", 1.95, False, ""),
    # the Sorcerer (#126, the owner: "Next class is sorcerer, it's a light gnome", "Light goblin for greenskins"): both
    # sized as lights, the goblin Dangler's 1.3 m. The Realm's is a gnome sorceress in a blue hooded robe, a Meshy model
    # made for it (assets/characters/gnome_sorceress_anims.glb, rigged by Meshy like the D&D game's bodies; the owner's
    # pick, docs/concept/sorcerer_gnome_realm.jpg); the Greenskins' the D&D game's female goblin
    "realm_sorcerer": ("gnome_sorceress", 1.3, False, ""),
    "greenskins_sorcerer": ("body_goblin_f", 1.3, False, ""),
    # the Paladin (#123), a heavy. The Realm's is a Meshy knight made for it (assets/characters/paladin_knight_anims.glb,
    # rigged by Meshy like the D&D game's bodies; docs/concept/paladin_knight_realm.jpg): white-and-gold plate, a
    # helmet, a blue tabard with a gold sun
    "realm_paladin": ("paladin_knight", 1.98, False, ""),
    # the Greenskins': the orc berserker in spiked black plate, green arms bare (not the warlord's full plate and
    # horned helm, greenskins_heavy); a stand-in until the owner decides
    "greenskins_paladin": ("mon_orc_berserker", 2.2, False, ""),
    # the Druid (#141), a medium. The Realm's: the D&D game's male elf (body_elf_m), his tunic the uniform (team_shade),
    # under a hooded cloak of his own brown leather (CLOAK_CLOTH "earth"), no quiver: a hooded man in earth tones with an
    # antler-bladed birch staff, where the Realm Ranger is the female wood elf in a team-coloured cloak with a quiver
    # and a bow
    "realm_druid": ("body_elf_m", 1.95, False, "white>bark"),     # his white trim a pale bark tan
    # the Greenskins' (#468, the owner: "Let's make a new model for the greenskin Druid. He looks too much like a regular orc
    # right now"): a stout frog man in a hooded poncho of woven orange reed under a lily pad (the owner's pick,
    # docs/concept/druid_greenskins.jpg), modelled in code (make_greenskins_druid.py)
    "greenskins_druid": ("greenskins_druid", 2.09, False, ""),
    # the Rogue (#174), a light, sized as the lights (1.3 m). Meshy models made for it, rigged by Meshy like the knight
    # (the owner's pick, look 2 of docs/concept/rogue.jpg): the Realm's a halfling in a feathered cap, brown leathers
    # and a blue cloak; the Greenskins' a goblin cutpurse in a patched orange tunic hung with keys and coins. The
    # Realm's Dangler (realm_light) keeps the D&D game's hero_rogue: a different look
    "realm_rogue": ("realm_rogue", 1.3, False, ""),
    "greenskins_rogue": ("greenskins_rogue", 1.3, False, ""),
    # #361, the owner: "here's the new skin for goblin rogue ... size her to Rogue size, and give her the Rogue hockey
    # stick": a Meshy goblin lass (assets/characters/greenskins_rogue_lass_anims.glb, rigged by Meshy like the
    # cutpurse; paid, no more spending needed) in an off-shoulder blouse, corset, apron and ragged rust skirt, a black
    # braid; a second look for the Greenskins Rogue, the Rogue's 1.3 m
    "greenskins_rogue_lass": ("greenskins_rogue_lass", 1.3, False, ""),
    # the Druid's penguin (ticket 164, the owner: "Druid - shape shift into a penguin that has increased basic stats"):
    # Y with the puck turns him into it for a while (Skater.PENGUIN_TIME; skater_view.gd swaps the model). Meshy models
    # made for it (assets/characters/<look>_anims.glb, rigged by Meshy like the knight and the gnome; the owner's pick,
    # look 2 of docs/concept/druid_penguin.jpg): a stocky rockhopper with a feather crest and an antler-and-leaf crown,
    # the Realm's navy with a blue scarf, the Greenskins' grey with an orange tabard and mushrooms. Shorter than the
    # elf and the orc (a penguin), each carrying its Druid's own staff-stick (STICK_MODELS)
    "realm_penguin": ("realm_penguin", 1.6, False, ""),
    "greenskins_penguin": ("greenskins_penguin", 1.6, False, ""),
    # the Cleric (#175), a light. Both Meshy characters made for it (assets/characters/realm_cleric_anims.glb,
    # greenskins_cleric_anims.glb, rigged by Meshy like the Paladin's knight; docs/concept/cleric.jpg): the Realm's a
    # halfling cleric in a blue robe with a holy book, the Greenskins' a goblin temple monk in orange robes
    "realm_cleric": ("realm_cleric", 1.2, False, ""),
    "greenskins_cleric": ("greenskins_cleric", 1.3, False, ""),
    # the Monk (#173), a medium. Both Meshy models made for it (the owner's pick, look 1: docs/concept/monk.jpg; rigged
    # by Meshy like the D&D game's bodies, as the Paladin's knight): the Realm's a shaven-headed human in a cream gi with
    # a blue sash and tabard, wrapped forearms and shins; the Greenskins' a grey-green orc in an orange robe, prayer beads
    "realm_monk": ("realm_monk", 1.85, False, ""),
    "greenskins_monk": ("greenskins_monk", 2.0, False, ""),
    # the December classes (#386-#389): Meshy models made for them, rigged by Meshy like the Monks (the owner's picks:
    # docs/classes/<class>.md). The Dragon-Knight (#386), a heavy, one size on both sides (the owner: "make them the
    # same size"): the Realm's a blue dragonborn in plate under a blue lion tabard, the Greenskins' a green one in
    # spiked orange plate and a skull tabard, his tail out behind
    "realm_dragon": ("realm_dragon", 2.1, False, ""),
    "greenskins_dragon": ("greenskins_dragon", 2.1, False, ""),
    # the Bulwark (#387; #469, the owner: "Get rid of his armor and just make him a big fat mage"), a heavy, the widest
    # skater there is, his tall hat counted in his height: the Realm's a fat old wizard in a starred blue robe, the
    # Greenskins' a fat goblin warlock, his belly bare (docs/concept/bulwark_<faction>.jpg), both modelled in code
    # (make_realm_bulwark.py, make_greenskins_bulwark.py)
    "realm_bulwark": ("realm_bulwark", 2.2, False, ""),
    "greenskins_bulwark": ("greenskins_bulwark", 2.35, False, ""),
    # the Riftweaver (#389), a light: the Realm's a hooded human mage in white and pale blue; the Greenskins' a hooded
    # goblin in a brown cloak lit by violet rift light, the goblins' 1.3 m
    "realm_riftweaver": ("realm_riftweaver", 1.8, False, ""),
    "greenskins_riftweaver": ("greenskins_riftweaver", 1.3, False, ""),
    # the Bard (#388), a light: the Realm's a halfling in a blue doublet and feathered cap, the Greenskins' a goblin
    # jester in orange and green motley; both the small lights' 1.3 m
    "realm_bard": ("realm_bard", 1.3, False, ""),
    "greenskins_bard": ("greenskins_bard", 1.3, False, ""),
}
# look -> a modelled stick in assets/sticks used in place of the built wooden one (#27)
STICK_MODELS = {
    "realm_heavy": "war_cleaver_meshy.glb",     # the owner's pick of three concepts (docs/concept/heavy_stick_2.jpg)
    # #325, Sean: "Barbarian on greenskins should have barbarian weapon": the orc warlord is the Barbarian too (#254)
    "greenskins_heavy": "war_cleaver_meshy.glb",
    # #122: the owner's hunter's-yew bow-sticks, the stick itself the bow, strung under it (Meshy; fitted by
    # tools/skaters/prep_stick.py; docs/concept/ranger_bow_realm.jpg, ranger_bow_greenskins.jpg)
    "realm_ranger": "elf_bow_stick.glb",
    "greenskins_ranger": "orc_bow_stick.glb",
    # #126: the owner's staff-sticks, an ice blade on each (Meshy; fitted by tools/skaters/prep_stick.py;
    # docs/concept/sorcerer_stick_realm.jpg, sorcerer_stick_greenskins.jpg)
    "realm_sorcerer": "realm_sorcerer_stick.glb",
    "greenskins_sorcerer": "greenskins_sorcerer_stick.glb",
    # #123, the Paladins' hammer-sticks (Meshy, from docs/concept/paladin_stick_realm.jpg, paladin_stick_greenskins.jpg;
    # fitted by tools/skaters/prep_stick.py): the Realm's white steel and gold, a sun-marked warhammer head
    # above the blade; the Greenskins' a bronze-plated shaft with a war hammer on top
    "realm_paladin": "realm_paladin_stick.glb",
    "greenskins_paladin": "greenskins_paladin_stick.glb",
    # #141, the Druids' staff-sticks (Meshy, from docs/concept/druid_stick_<faction>.jpg; fitted by
    # tools/skaters/prep_stick.py): the Greenskins' gnarled swamp wood with moss, mushrooms and a glowing green
    # eye, its blade a tangle of roots (the owner's pick); the Realm's peeling birch with an antler blade (to go back
    # to the plain built stick, comment its line out and rebuild the look)
    "greenskins_druid": "greenskins_druid_stick.glb",
    "realm_druid": "realm_druid_stick.glb",
    # #174, the Rogues' sticks (Meshy, from docs/concept/rogue.jpg; fitted by tools/skaters/prep_stick.py): the
    # Realm's wooden shaft ending in a knife, its cutting edge the blade; the Greenskins' crooked branch ending in an
    # iron hook whose outer curve lies on the ice
    "realm_rogue": "realm_rogue_stick.glb",
    "greenskins_rogue": "greenskins_rogue_stick.glb",
    "greenskins_rogue_lass": "greenskins_rogue_stick.glb",     # #361: the cutpurse's crooked branch
    # ticket 164: the Druid's penguin keeps his staff-stick through the shift
    "greenskins_penguin": "greenskins_druid_stick.glb",
    "realm_penguin": "realm_druid_stick.glb",
    # #175, the Clerics' sticks (Meshy, made with the characters; fitted by tools/skaters/prep_stick.py): the
    # Realm's white staff-stick with a hanging censer, the Greenskins' wrapped in prayer cloth
    "realm_cleric": "realm_cleric_stick.glb",
    "greenskins_cleric": "greenskins_cleric_stick.glb",
    # #173, the Monks' sticks (Meshy, from docs/concept/monk.jpg; fitted by tools/skaters/prep_stick.py): the
    # Realm's a plain dark wooden stick with a rope-wrapped grip and heel; the Greenskins' green bamboo, leather-wrapped
    "realm_monk": "realm_monk_stick.glb",
    "greenskins_monk": "greenskins_monk_stick.glb",
    # the December classes' sticks (Meshy, look 1; fitted by tools/skaters/prep_stick.py); the
    # Dragon-Knights' are modelled in code (tools/skaters/make_dragon_sticks.py)
    "realm_dragon": "realm_dragon_stick.glb",              # #386: a gold dragon biting half a battle axe
    "greenskins_dragon": "greenskins_dragon_stick.glb",    # a horned dragon skull on a chipped iron one
    "realm_bulwark": "realm_bulwark_stick.glb",            # #387: a blue crystal in gold claws
    "greenskins_bulwark": "greenskins_bulwark_stick.glb",  # a green crystal on crooked wood, an iron-shod blade
    "realm_riftweaver": "realm_riftweaver_stick.glb",      # #389: a gold sun over a rune-written blue shaft
    "greenskins_riftweaver": "greenskins_riftweaver_stick.glb",    # a horned skull on black runed wood
    "realm_bard": "realm_bard_stick.glb",                  # #388: a lute whose body runs into the blade
    "greenskins_bard": "greenskins_bard_stick.glb",        # a patched lute hung with jester's bells
}
# looks whose stick is also a bow (#115): the string drawn by the fb_string bone, a nocked arrow on fb_arrow
BOW = {"realm_ranger", "greenskins_ranger"}
# looks given a hooded cloak and a quiver by the build (#115: the orc huntress has neither)
CLOAK = {"greenskins_ranger", "realm_druid"}
# look -> the cloak's cloth when not the uniform (#141): "earth", the body's own brown leather, so team_shade leaves it
CLOAK_CLOTH = {"realm_druid": "earth"}
# looks with a cloak but no quiver (#141: the Realm's Druid)
NO_QUIVER = {"realm_druid"}
# look -> degrees less forward lean (#31): the owner, "is hunched over while gliding" (the barbarian: his head sits low
# between big shoulders under a fur collar, so the lean every skater shares read as a hunch on him)
UPRIGHT = {
    "realm_heavy": 20,
    # #401, the owner: "stand the goblin lass more upright; she looks hunched next to the others"
    "greenskins_rogue_lass": 15,
}
# look -> how it carries the stick when not the default (#38): "low", the top hand down at the hip (the owner's photo:
# "I want them to hold the stick like this")
CARRY = {
    # ticket 245, the trial: "hip", the owner's second photo: the top hand at the butt out beside the hip, the bottom
    # hand a third of the way down the shaft (skate_poses.carry_body); the view adds the stickhandling (skater_view.gd)
    "realm_monk": "hip",
    # the owner, 21 Dec: "his arms aren't holding his stick": held at the sternum, the hands sank into the breastplates
    "realm_dragon": "hip",
    "greenskins_dragon": "hip",
}
# ... and since #463 everybody but the goalies (the owner, 22 Dec: "Their hands are way too close together ... one hand is near
# the top of the shaft and the dominant hand is about 1/3 of the way down")
CARRY.update({look: "hip" for look, it in LOOKS.items() if not it[2]})
# looks with the real skating (ticket 442); the others keep the stride and the stop from before it (skate_classic.py) until
# the owner is happy with the Monk's
REAL = {"realm_monk"}
# looks whose top hand holds the stick from beneath, the lower one over it (the owner, 21 Dec; hip carry only)
GRIP_UNDER = {"realm_dragon", "greenskins_dragon"}
# look -> its arms made longer by this much (#38): the barbarian's arms are a quarter of his height where a person's
# are a third, too short to hold the stick low with both hands
ARM_SCALE = {
    "realm_heavy": 1.30,
    # ticket 245: the Monk's arms are 26% of his height, a person's about 32%: 1.25 gives him a person's arms, which
    # reach a stick held at the hip with the hands a third of its length apart
    "realm_monk": 1.25,
    "realm_dragon": 1.25,
    "greenskins_dragon": 1.25,
    # #463: the others' as long for their height as the Monk's are now (a person's), at most 1.4 times
    "greenskins_bard": 1.35,
    "greenskins_cleric": 1.20,
    "greenskins_bulwark": 1.04,
    "greenskins_druid": 1.04,
    "realm_bulwark": 1.12,
    "greenskins_heavy": 1.10,
    "greenskins_light": 1.15,
    "greenskins_medium": 1.15,
    "greenskins_monk": 1.30,
    "greenskins_paladin": 1.10,
    "greenskins_penguin": 1.5,
    "greenskins_ranger": 1.15,
    "greenskins_riftweaver": 1.25,
    "greenskins_rogue": 1.25,
    "greenskins_rogue_lass": 1.25,
    "greenskins_sorcerer": 1.20,
    "realm_bard": 1.35,
    "realm_cleric": 1.40,
    "realm_druid": 1.20,
    "realm_light": 1.25,
    "realm_medium": 1.30,
    "realm_paladin": 1.10,
    "realm_penguin": 1.25,
    "realm_ranger": 1.15,
    "realm_riftweaver": 1.40,
    "realm_rogue": 1.35,
    "realm_sorcerer": 1.40,
}
# looks with a tail on bones of its own (#457, tools/skaters/dragon_tail.py): "cape", a new one that comes out below the
# cape's hem; "own", the model's own
TAIL = {"realm_dragon": "cape", "greenskins_dragon": "own"}


# m further out from the puck than a thin blade a fat one stands, or its near face is in the puck (#463; stick_hands.gd
# `wide`; the skater check's "goes over the puck, not through it" says when a look needs one)
BLADE_WIDE = {
    "realm_heavy": 0.025, "greenskins_heavy": 0.035, "realm_ranger": 0.015, "greenskins_ranger": 0.05,
    "realm_paladin": 0.02, "greenskins_paladin": 0.065, "greenskins_sorcerer": 0.03, "realm_druid": 0.025,
    "greenskins_druid": 0.02, "greenskins_bard": 0.01, "greenskins_penguin": 0.02, "greenskins_rogue": 0.01, "greenskins_rogue_lass": 0.015, "greenskins_monk": 0.07,
    "realm_dragon": 0.01, "greenskins_dragon": 0.01, "realm_bulwark": 0.025, "greenskins_bulwark": 0.02,
    "realm_riftweaver": 0.01, "greenskins_riftweaver": 0.015,
}

# the fat ones (#468, #469): the top hand further out to the side and ahead (of a 1.8 m body), the stick round the belly
HOLD_OUT = {"realm_bulwark": (0.08, 0.15), "greenskins_bulwark": (0.05, 0.11), "greenskins_druid": (-0.03, 0.10)}

# degrees a modelled stick's blade is bent at least (else -25): the root blade lies as flat bent back by 22, its toe then short
# of the puck
BEND_LEAST = {"greenskins_druid": -8, "greenskins_ranger": -18}
# ... and at most (else 40): #512, Sean: "a stick that is curled up at the end ... make their blade flat on the ice". A short blade with a
# rounded bottom also counts as flat folded up on its heel like a hook, which is what happened to these
BEND_MOST = {"greenskins_ranger": -14}      # (and to hers as the puck went further out, #511: the bow's foot stood on end)

# the stick's length, a share of the chart's (#509), at most: with a longer one the fat ones' hands pass so close by their
# shoulders in a deke and after a shot that the elbow has to snap round
STICK_MOST = {"greenskins_penguin": 0.925, "greenskins_bulwark": 0.87, "realm_bulwark": 0.90, "greenskins_druid": 0.88, "realm_light": 0.98}
# ... and where the top hand should be instead of skate_poses.TOP_LIKE: out, ahead, up, m (a 1.8 m body)
TOP_AT = {"greenskins_bulwark": "0.455,0.23,0.19"}

# m a modelled stick's blade is drawn out ahead along the ice (#509): the shovel is so wide that, held low, all of it lay behind
# the stick's heel, short of the puck
BLADE_AHEAD = {}

# #516, Sean: "flatten the rest of the blades ... except for the following characters that have more stylized sticks: Realm Dragon Knight,
# Greenskin Rogue, Greenskin Dragon Knight": their blades keep their shape; only the shaft is made longer where the puck is out of reach
STYLED = {"realm_dragon", "greenskins_dragon", "greenskins_rogue", "greenskins_rogue_lass"}
# look -> how far its blade comes out to a side at most, m: the root ball and the lute's foot were 10 cm and more, half in the puck
BLADE_THIN = {"greenskins_druid": 0.045, "greenskins_penguin": 0.045, "greenskins_bard": 0.06}
# look -> where its blade starts, m from the stick's heel, when something else on it hangs down to the ice (the Realm Paladin's ribbon)
BLADE_FROM = {"realm_paladin": -0.12}


# The low-poly models (#501, #503, Sean: "Start doing the same thing for all of the characters"; all drawn at once with the Developer
# page's "Character models"): <look>_lowpoly, a body modelled in code on the original's own skeleton (make_<look>_lowpoly.py), built
# just as the original is but for what the model brings itself (its cloak and quiver, its colours). Its stick is
# assets/sticks/<look>_lowpoly_stick.glb, one two looks share by LOW_STICK, or the original's.
LOW = "_lowpoly"
LOW_STICK = {"realm_penguin": "realm_druid_lowpoly_stick.glb"}
LOW_SET = {"greenskins_bulwark": {"STICK_MOST": 0.85}}      # (with 0.87 he came to rest on his stick, thrown, #509)
# (#511: with the original's arms the Barbarian's top hand passes behind his shoulder in a deke)
LOW_SET["realm_heavy"] = {"ARM_SCALE": 1.36}
LOW_SET["greenskins_druid"] = {"HOLD_OUT": (0.03, 0.10)}
LOW_SET["realm_penguin"] = {"HOLD_OUT": (0.10, 0.06)}
LOW_SET["greenskins_bulwark"]["BLADE_WIDE"] = 0.05     # (#512: his own flat blade is this much fatter)
LOW_SET["greenskins_ranger"] = {"BEND_MOST": None, "BEND_LEAST": None}
LOW_SET["realm_bard"] = {"BLADE_WIDE": 0.02}           # (and his)
for _look in ("realm_bulwark", "realm_bard", "greenskins_bulwark", "greenskins_riftweaver", "greenskins_cleric", "greenskins_sorcerer"):
    LOW_SET.setdefault(_look, {}).update(BEND_LEAST=-6, BEND_MOST=6)      # (#512: modelled flat already)
for _look, _wide in {"greenskins_ranger": 0.02, "greenskins_sorcerer": 0.02, "greenskins_druid": 0.03, "greenskins_bard": 0.0, "greenskins_penguin": 0.02,
                     "greenskins_paladin": 0.03}.items():
    LOW_SET.setdefault(_look, {})["BLADE_WIDE"] = _wide     # (#516: their own blades are thinner than the originals')
# look -> {a table above: its own value}, where the low-poly body needs another than the original


def _low_poly():
    for look, (_, h, goalie, _) in list(LOOKS.items()):
        low = look + LOW
        if not os.path.exists(os.path.join(SR, low + "_anims.glb")):
            continue
        LOOKS[low] = (low, h, goalie, "")
        stick = LOW_STICK.get(look, low + "_stick.glb")
        if os.path.exists(os.path.join(ROOT, "assets", "sticks", stick)):
            STICK_MODELS[low] = stick
        elif look in STICK_MODELS:
            STICK_MODELS[low] = STICK_MODELS[look]
        for t in (BOW, REAL, GRIP_UNDER, STYLED):
            t |= {low} if look in t else set()
        for t in (UPRIGHT, CARRY, ARM_SCALE, TAIL, BLADE_WIDE, HOLD_OUT, BEND_LEAST, BEND_MOST, BLADE_AHEAD, STICK_MOST, TOP_AT):
            if look in t:
                t[low] = t[look]
        for name, v in LOW_SET.get(look, {}).items():
            if v is None:
                globals()[name].pop(low, None)
            else:
                globals()[name][low] = v


_low_poly()


def carry_z(look):
    """How far ahead the sim has this look's puck: Skater.CARRY_Z by its class's size, read from skater.gd."""
    src = open(os.path.join(ROOT, "scripts", "sim", "skater.gd"), encoding="utf-8").read()
    z = dict(re.findall(r'"(\w+)": ([\d.]+)', re.search(r"const CARRY_Z := \{(.*?)\}", src).group(1)))
    role = look.split("_")[1]
    role = {"penguin": "druid"}.get(role, role)           # (the Druid's other shape)
    size = re.search(r'\n\s*"%s":\s*\{.*?"size": (\d)' % role, src[src.index("const ROLES"):], re.S)
    return float(z[["light", "medium", "heavy", "goalie"][int(size.group(1))]])


def build(look):
    name, h, goalie, rule = LOOKS[look]
    src = os.path.join(SR, name + "_anims.glb")
    out = skater_file(look)
    cmd = [BLENDER, "-b", "--factory-startup", "--python", os.path.join(HERE, "build_skater.py"), "--", src, out,
           "--height", str(h), "--carry-z", str(carry_z(look))] + (["--goalie", "--goalie-style", look.split("_")[0]] if goalie else []) + (["--recolor", rule] if rule else []) + \
        (["--stick-model", os.path.join(ROOT, "assets", "sticks", STICK_MODELS[look])] if look in STICK_MODELS else []) + \
        (["--like", skater_file(look[:-len(LOW)], ".json")] if look.endswith(LOW) else []) + \
        (["--upright", str(UPRIGHT[look])] if look in UPRIGHT else []) + \
        (["--carry", CARRY[look]] if look in CARRY else []) + \
        (["--arm-scale", str(ARM_SCALE[look])] if look in ARM_SCALE else []) + \
        (["--blade-wide", str(BLADE_WIDE[look])] if look in BLADE_WIDE else []) + \
        (["--bend-least", str(BEND_LEAST[look])] if look in BEND_LEAST else []) + \
        (["--bend-most", str(BEND_MOST[look])] if look in BEND_MOST else []) + \
        (["--top-at", TOP_AT[look]] if look in TOP_AT else []) + \
        (["--stick-most", str(STICK_MOST[look])] if look in STICK_MOST else []) + \
        (["--blade-ahead", str(BLADE_AHEAD[look])] if look in BLADE_AHEAD else []) + \
        ((["--blade-reach"] if look in STYLED else ["--blade-flat"]) if look in STICK_MODELS and not goalie else []) + \
        (["--blade-from", str(BLADE_FROM[look])] if look in BLADE_FROM else []) + \
        (["--blade-thin", str(BLADE_THIN[look])] if look in BLADE_THIN else []) + \
        (["--hold-out", "%s,%s" % HOLD_OUT[look]] if look in HOLD_OUT else []) + \
        (["--grip-under"] if look in GRIP_UNDER else []) + (["--classic"] if look not in REAL and not goalie else []) + \
        (["--bow"] if look in BOW else []) + (["--cloak"] if look in CLOAK else []) + \
        (["--cloak-cloth", CLOAK_CLOTH[look]] if look in CLOAK_CLOTH else []) + \
        (["--no-quiver"] if look in NO_QUIVER else []) + (["--tail", TAIL[look]] if look in TAIL else [])
    p = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", creationflags=0x00004000)
    ok = "SKATER saved" in p.stdout
    if ok:      # Blender 5.3 puts a colour profile in the JPEGs Godot 4.7 can't read (#102): make them comments
        import glb_jpeg_fix
        glb_jpeg_fix.fix(out)
    lines = [l for l in p.stdout.splitlines() if l.startswith(("ARMS", "BODY", "STICK", "GEAR", "HEEL", "RECOLOR", "REACH", "GLOVE", "GRIP", "CARRY", "INSIDE", "LETGO", "TAIL", "BOW", "CLOAK", "QUIVER"))]
    print(("OK   " if ok else "FAIL ") + look, "\n   " + "\n   ".join(lines) if ok else (p.stdout + p.stderr)[-2500:],
          flush=True)
    return ok


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    looks = args or list(LOOKS)
    if "--kaykit" in sys.argv:
        out = os.path.join(HERE, "Rig_Medium_Skate.glb")
        p = subprocess.run([BLENDER, "-b", "--factory-startup", "--python", os.path.join(HERE, "build_skater.py"), "--",
                            KAYKIT, out, "--height", "1.8", "--rig", "kaykit"], capture_output=True, text=True,
                           encoding="utf-8", errors="replace", creationflags=0x00004000)
        print("KAYKIT", "OK" if "SKATER saved" in p.stdout else "FAIL\n" + (p.stdout + p.stderr)[-2500:])
        looks = args
    with ThreadPoolExecutor(3) as pool:
        done = sum(pool.map(build, looks))
    print("%d/%d looks built" % (done, len(looks)))
    # each side's uniform texture from the new bodies (team colour as shading on the uniforms)
    subprocess.run([sys.executable, os.path.join(HERE, "team_shade.py")] + looks)
    sys.exit(0 if done == len(looks) else 1)
