"""Bakes low-poly people: signed-distance bodies, clothes and heads -> small skinned meshes.

Run: python3 tools/bake/people.py assets/people
File layout (.mesh.bin, little endian): u32 vertex count, u32 index count, then
position f32x3, normal f32x3, colour u8x4, region f32, bones u8x4, weights f32x4, index u32.
Characters face -Z and stand on y = 0. The person's left side is -X.
"""
import struct, sys
from pathlib import Path
import numpy as np
from skimage.measure import marching_cubes
import fast_simplification

BONES = ["hips", "spine", "chest", "neck", "head",
         "arm_l", "fore_l", "hand_l", "arm_r", "fore_r", "hand_r",
         "leg_l", "shin_l", "foot_l", "leg_r", "shin_r", "foot_r"]
SKIN, TOP, BOTTOM, HAIR, SHOE, RAW = range(6)
J = {"hips": (0, .95, 0), "spine": (0, 1.08, 0), "chest": (0, 1.24, 0), "neck": (0, 1.48, .015), "head": (0, 1.56, 0)}
for s, k in ((-1, "l"), (1, "r")):
    # Arms are sculpted 45 degrees out so sleeves never fuse with the torso.
    J["arm_" + k] = (s * .172, 1.400, .01)
    J["fore_" + k] = (s * (.172 + .199), 1.400 - .199, .01)
    J["hand_" + k] = (s * (.172 + .376), 1.400 - .376, .01)
    J["leg_" + k] = (s * .092, .92, 0)
    J["shin_" + k] = (s * .100, .50, -.005)
    J["foot_" + k] = (s * .105, .085, .015)
J = {k: np.array(v, float) for k, v in J.items()}


def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def cone(p, a, b, ra, rb):
    a, b = np.asarray(a, float), np.asarray(b, float)
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)


def ell(p, c, r):
    r = np.asarray(r, float)
    q = (p - np.asarray(c, float)) / r
    n = np.linalg.norm(q, axis=-1)
    g = np.linalg.norm(q / r, axis=-1)
    return n * (n - 1) / np.maximum(g, 1e-6)


def loft(p, rows, sq=2.4):
    """Vertical stack of rounded cross-sections: y, half width, front, back depth."""
    r = np.array(rows, float)
    y = p[..., 1]
    w, f, b = (np.interp(y, r[:, 0], r[:, i]) for i in (1, 2, 3))
    d = np.where(p[..., 2] < 0, f, b)
    n = (np.abs(p[..., 0] / w) ** sq + np.abs(p[..., 2] / d) ** sq) ** (1 / sq)
    side = (n - 1) * np.minimum(w, d)
    return np.maximum(side, np.maximum(r[0, 0] - y, y - r[-1, 0]))


def torso(p, sex, fat):
    f = fat
    if sex == "m":
        rows = [(.80, .150, .105, .115), (.90, .168 + f * .3, .115 + f * .5, .125 + f * .2), (1.0, .160 + f * .5, .110 + f * 1.1, .105 + f * .3),
                (1.10, .152 + f * .5, .105 + f * 1.2, .098 + f * .3), (1.22, .168 + f * .3, .115 + f * .7, .108), (1.33, .172 + f * .2, .118 + f * .3, .110),
                (1.40, .150, .094, .098), (1.455, .092, .068, .080), (1.50, .055, .050, .060)]
    else:
        rows = [(.80, .160, .100, .122), (.90, .182 + f * .3, .108 + f * .4, .135 + f * .3), (1.0, .160 + f * .5, .100 + f * .9, .105 + f * .3),
                (1.09, .130 + f * .6, .090 + f * 1.0, .085 + f * .3), (1.19, .143 + f * .4, .100 + f * .6, .092), (1.31, .148 + f * .2, .103, .098),
                (1.385, .128, .083, .090), (1.445, .076, .058, .070), (1.50, .047, .045, .054)]
    d = loft(p, rows)
    if sex == "f":
        for s in (-1, 1):
            d = smin(d, ell(p, (s * .068, 1.275, -.085), (.066, .068, .058)), .035)
    return d


def arm(p, k, sex, fat):
    m = (1.0 if sex == "m" else .82) + fat
    a, b, c = J["arm_" + k], J["fore_" + k], J["hand_" + k]
    d = smin(cone(p, a, b, .056 * m, .041 * m), cone(p, b, c, .042 * m, .026 * m), .02)
    return smin(d, ell(p, a + [0, -.005, 0], np.array([.058, .058, .060]) * m), .03)


def hand(p, k):
    c = J["hand_" + k]
    s = np.sign(c[0])
    q, h = p - c, .5 ** .5
    p = np.stack([h * q[..., 0] + s * h * q[..., 1], -s * h * q[..., 0] + h * q[..., 1], q[..., 2]], -1) + c
    d = ell(p, c + [s * .004, -.045, -.004], (.019, .050, .038))
    for i, z in enumerate((-.030, -.011, .008, .025)):
        tip = (-.125, -.135, -.130, -.112)[i]
        d = smin(d, cone(p, c + [s * .004, -.075, z], c + [-s * .012, tip, z - .004], .0095, .0075), .006)
    return smin(d, cone(p, c + [0, -.025, -.028], c + [-s * .012, -.080, -.062], .012, .009), .012)


def leg(p, k, sex, fat):
    m = 1 + fat * 1.2
    a, b, c = J["leg_" + k], J["shin_" + k], J["foot_" + k]
    d = smin(cone(p, a, b, .088 * m, .052 * m), cone(p, b, c, .052 * m, .034), .03)
    return smin(d, ell(p, b + [0, -.13, .022], np.array([.050, .115, .048]) * m), .03)


def shoe(p, k):
    c = J["foot_" + k]
    d = smin(ell(p, c + [0, -.030, -.020], (.044, .055, .085)), ell(p, c + [0, -.048, -.120], (.045, .034, .085)), .03)
    return np.maximum(d, .004 - p[..., 1])


def bare_foot(p, k):
    c = J["foot_" + k]
    return smin(cone(p, c + [0, .06, 0], c + [0, -.03, .01], .034, .036), ell(p, c + [0, -.052, -.095], (.040, .026, .085)), .03)


def band(p, lo, hi):
    return np.maximum(lo - p[..., 1], p[..., 1] - hi)


def along(p, a, b):
    ab = b - a
    return ((p - a) @ ab) / (ab @ ab)


def folds(p, amount):
    y = p[..., 1]
    return amount * (np.sin(y * 61 + p[..., 0] * 23 + 2.2 * np.sin(y * 17)) * .6 + np.sin(p[..., 0] * 47 - y * 31 + p[..., 2] * 29) * .4)


def body_parts(o):
    """Yields (region, tint, sdf, bounds, grid step, triangle target)."""
    sex, fat = o["sex"], o["fat"]
    T = lambda p: torso(p, sex, fat)
    legs = lambda p: np.minimum(leg(p, "l", sex, fat), leg(p, "r", sex, fat))
    parts = []
    top = o["top"]
    sleeve = {"tee": .72, "guayabera": .80, "suit": 1.0, "jacket": 1.0, "tank": 0, "dress": .55, "blouse": 1.0, "cop": .78, "track": 1.0, "coat": 1.0}[top]
    loose = {"tee": .012, "guayabera": .020, "suit": .024, "jacket": .028, "tank": .007, "dress": .009, "blouse": .012, "cop": .013, "track": .020, "coat": .026}[top]
    hem = {"tee": .89, "guayabera": .78, "suit": .76, "jacket": .90, "tank": .96, "dress": .52, "blouse": .93, "cop": .94, "track": .88, "coat": .55}[top]
    if hem < .75:  # skirts and long coats flare out instead of following each leg
        flare = [(hem, .215 + fat, .175, .175), (.70, .195 + fat, .145, .155), (.90, .180 + fat * .5, .115 + fat * .5, .135), (1.0, .150, .095, .10)]
    elif hem < .92:
        flare = [(hem, .185 + fat * .5, .130 + fat, .135), (.90, .178 + fat * .5, .122 + fat, .132), (1.05, .150, .10, .10)]
    else:
        flare = None

    def garment(p):
        d = T(p)
        if flare:
            d = smin(d, loft(p, flare), .03)
        if sleeve:
            for k in "lr":
                a, b, c = J["arm_" + k], J["fore_" + k], J["hand_" + k]
                x = arm(p, k, sex, fat)
                if sleeve < 1:
                    x = np.maximum(x, (along(p, a, b) - sleeve) * np.linalg.norm(b - a))
                else:
                    x = np.maximum(x, (along(p, b, c) - .97) * np.linalg.norm(c - b))
                d = smin(d, x, .035)
        d = d - loose + folds(p, .0022)
        neck = np.maximum(ell(p, (0, 1.515, -.045), (.066, .070 if top not in ("suit", "tank", "jacket") else .115, .10)), -10)
        d = np.maximum(d, -neck)
        if top in ("suit", "jacket"):  # open at the front, down to the first button
            d = np.maximum(d, -np.maximum(np.maximum(np.abs(p[..., 0]) - .072 * np.clip((p[..., 1] - 1.13) / .27, 0, 1), p[..., 2] + .02), 1.13 - p[..., 1]))
        if top == "tank":
            for k in "lr":
                d = np.maximum(d, -ell(p, J["arm_" + k] + [0, -.02, 0], (.060, .085, .15)))
        return np.maximum(d, hem - p[..., 1])
    parts.append((TOP, 1.0, garment, ((-.64, hem - .02, -.32), (.64, 1.54, .30)), .010, o.get("tris", 1250)))
    if top in ("suit", "jacket"):  # shirt front, and lapels as a darker rim
        parts.append((RAW, (.86, .85, .80), lambda p: np.maximum(T(p) - .012, np.maximum(np.abs(p[..., 0]) - .085 * np.clip((p[..., 1] - 1.10) / .3, 0, 1), np.maximum(p[..., 2], 1.12 - p[..., 1]))) , ((-.11, 1.08, -.25), (.11, 1.52, .02)), .010, 110))
    if top == "suit" and o.get("tie"):
        parts.append((RAW, o["tie"], lambda p: np.maximum(np.maximum(T(p) - .021, .006 - T(p)), np.maximum(np.maximum(np.abs(p[..., 0]) - np.interp(p[..., 1], [1.10, 1.16, 1.41, 1.42, 1.45], [.012, .024, .012, .017, .017]), p[..., 2] + .03), np.maximum(1.10 - p[..., 1], p[..., 1] - 1.45))), ((-.05, 1.08, -.26), (.05, 1.47, -.05)), .008, 50))
    if top == "cop":
        parts.append((RAW, (.80, .66, .28), lambda p: ell(p, (-.075, 1.32, -.140), (.020, .026, .010)), ((-.11, 1.28, -.17), (-.04, 1.36, -.12)), .006, 30))
    if top == "cop" or o.get("belt"):
        parts.append((RAW, (.07, .06, .06), lambda p: np.maximum(T(p) - .024, np.abs(p[..., 1] - .955) - .026), ((-.25, .91, -.22), (.25, 1.0, .22)), .012, 160))
    if top == "cop":
        parts.append((RAW, (.06, .05, .05), lambda p: np.minimum(ell(p, (.205, .89, .01), (.026, .085, .045)), ell(p, (-.20, .92, .02), (.022, .04, .03))), ((-.24, .78, -.06), (.25, 1.0, .08)), .011, 80))
    bottom = o["bottom"]
    cut = {"trousers": .055, "shorts": .56, "bare": 9, "flare": .045}[bottom]
    if bottom != "bare":
        def trousers(p):
            d = np.minimum(legs(p) - (.013 if bottom != "shorts" else .022), 9)
            if bottom in ("trousers", "flare"):
                for k in "lr":
                    d = smin(d, cone(p, J["shin_" + k] + [0, -.05, 0], J["foot_" + k] + [0, -.02, 0], .056, .058 if bottom == "trousers" else .075), .03)
            d = smin(d, np.maximum(T(p) - .008, p[..., 1] - .99), .03) + folds(p, .0025)
            return np.maximum(d, cut - p[..., 1])
        parts.append((BOTTOM, 1.0, trousers, ((-.27, cut - .02, -.24), (.27, 1.02, .22)), .012, o.get("ltris", 700)))
    leg_top = .60 if bottom == "shorts" else .16 if bottom != "bare" else .95
    if bottom in ("shorts", "bare"):
        parts.append((SKIN, 1.0, lambda p: np.maximum(np.maximum(legs(p), p[..., 1] - leg_top), .075 - p[..., 1]), ((-.22, .06, -.16), (.22, leg_top + .02, .16)), .012, 420))
    for k in "lr":
        x = J["foot_" + k][0]
        foot = lambda p, k=k: shoe(p, k)
        parts.append((SHOE, 1.0, foot, ((x - .07, -.01, -.24), (x + .07, .17, .13)), .010, 110))
        a, hx, sg = J["arm_" + k], J["hand_" + k][0], np.sign(x)
        if sleeve < 1:
            box = ((min(a[0], hx) - .08, .96, -.10), (max(a[0], hx) + .08, 1.48, .12))
            lo = max(sleeve - .10, -.25)
            parts.append((SKIN, 1.0, lambda p, k=k, lo=lo: np.maximum(arm(p, k, sex, fat), (lo - along(p, J["arm_" + k], J["fore_" + k])) * .28), box, .011, 230))
        parts.append((SKIN, 1.0, lambda p, k=k: hand(p, k), ((min(hx, hx + sg * .15) - .04, .86, -.09), (max(hx, hx + sg * .15) + .04, 1.07, .07)), .0055, 190))
    neck_box = ((-.17, 1.28, -.16), (.17, 1.56, .13))
    chest_skin = lambda p: np.maximum(smin(T(p), cone(p, J["neck"] + [0, -.03, 0], J["head"] + [0, .01, 0], .054 if sex == "m" else .045, .050 if sex == "m" else .043), .03), np.maximum(1.30 - p[..., 1], np.abs(p[..., 0]) - np.interp(p[..., 1], [1.30, 1.40, 1.44], [.075, .085, .12])))
    if top == "tank":
        neck_box = ((-.25, 1.10, -.20), (.25, 1.56, .16))
        chest_skin = lambda p: np.maximum(smin(T(p), cone(p, J["neck"] + [0, -.03, 0], J["head"] + [0, .01, 0], .054 if sex == "m" else .045, .050 if sex == "m" else .043), .03), 1.12 - p[..., 1])
    parts.append((SKIN, 1.0, chest_skin, neck_box, .011, 200))
    return parts


# --- heads -------------------------------------------------------------------------------------
HC = np.array([0, 1.665, -.012])


def skull(p, h):
    m = h["sex"] == "m"
    q = p - HC
    jaw = h.get("jaw", 1.0)
    d = ell(q, (0, .030, .018), (.076, .098, .096))                                   # cranium
    d = smin(d, ell(q, (0, -.030, -.028), (.063, .075, .066)), .03)                    # face
    d = smin(d, ell(q, (0, -.082, -.052), (.036 * jaw + .006, .026, .034)), .032)      # chin
    for s in (-1, 1):
        d = smin(d, ell(q, (s * .040 * jaw, -.062, -.012), (.022, .030, .040)), .030)  # jaw corner
        d = smin(d, ell(q, (s * .041, -.022, -.062), (.021, .017, .020)), .022)        # cheekbone
        d = -smin(-d, ell(q, (s * .031, .007, -.103), (.019, .0125, .018)), .012)      # eye socket
        d = smin(d, cone(q, (s * .012, .026, -.090), (s * .046, .026, -.074), .0085 if m else .006, .006), .012)  # brow ridge
        d = smin(d, np.maximum(ell(q, (s * .078, -.004, .012), (.009, .031, .019)), -ell(q, (s * .088, .0, .004), (.006, .018, .010))), .006)
    n = h.get("nose", 1.0)
    d = smin(d, cone(q, (0, .012, -.091), (0, -.028, -.100 - .012 * n), .0065, .0105 * n), .010)
    for s in (-1, 1):
        d = smin(d, ell(q, (s * .0105 * n, -.031, -.099), (.0075, .0065, .0095)), .006)
    lip = h.get("lips", 1.0)
    d = smin(d, ell(q, (0, -.053, -.088), (.024, .0062 * lip, .0115)), .006)
    d = smin(d, ell(q, (0, -.063, -.086), (.020, .0068 * lip, .0115)), .005)
    d = -smin(-d, ell(q, (0, -.0578, -.100), (.027, .0013, .010)), .004)
    if h.get("old"):
        for s in (-1, 1):
            d = -smin(-d, cone(q, (s * .020, -.030, -.092), (s * .031, -.060, -.082), .003, .003), .008)
            d = smin(d, ell(q, (s * .040, -.070, -.045), (.018, .020, .020)), .02)
    d = smin(d, cone(q, (0, -.085, .015), (0, -.150, .030), .050 if m else .043, .054 if m else .045), .028)
    return d


def hair(p, h):
    q = p - HC
    x, y, z = q[..., 0], q[..., 1], q[..., 2]
    s = skull(p, h)
    style = h["hair"]
    # Hairline: above the forehead, in front of the ears, down to the nape.
    line = np.where(z < -.02, .062 + .25 * np.maximum(0, -z - .07) * 0 - .9 * np.maximum(0, np.abs(x) - .045), np.interp(z, [-.02, .02, .06, .12], [.035, .0, -.055, -.075]))
    strands = .0022 * np.sin(np.arctan2(x, z + .02) * 34 + y * 20)
    if style == "bald":
        return np.maximum(np.maximum(s - .005 + strands, y - .050), np.maximum(np.interp(z, [-.02, .02, .06, .12], [.02, .0, -.05, -.07]) - y, -.012 - z))
    if style == "short":
        return np.maximum(s - .011 - .010 * np.clip((y - .04) / .06, 0, 1) + strands, line - y)
    if style == "slick":
        return np.maximum(s - .010 - .008 * np.clip((y - .05) / .05, 0, 1) + strands * 1.4, np.minimum(line, .066) - y)
    if style == "mullet":
        d = np.maximum(s - .014 - .012 * np.clip((y - .03) / .06, 0, 1) + strands * 1.5, line - y)
        tail = np.maximum(ell(q, (0, -.075, .070), (.070, .115, .036)) + strands * 2, -(z - .028))
        return smin(d, tail, .02)
    if style == "afro":
        return np.maximum(ell(q, (0, .050, .020), (.112, .112, .112)) + .004 * np.sin(x * 160) * np.sin(y * 150) * np.sin(z * 155), line - y - .004)
    big = {"long": 0, "perm": .030, "bob": .010, "bun": 0}[style]
    face_open = np.maximum(ell(q, (0, -.020, -.110), (.056 + (.004 if style == "perm" else 0), .092, .085)), -9)
    cap = s - .014 - big * np.clip((y + .06) / .1, 0, 1) + strands * 1.6
    if style == "bun":
        d = np.maximum(cap + .005, line - y)
        return smin(d, ell(q, (0, .045, .125), (.036, .036, .032)), .01)
    lo = {"long": -.245, "perm": -.190, "bob": -.105}[style]
    drape = loft(q, [(lo, .078 + big * 1.3, .012, .085 + big * .5), (-.10, .088 + big * 1.6, .030, .098 + big), (.0, .090 + big * 1.3, .055, .110 + big), (.05, .080, .06, .10)], 2.2) + strands * 2.2
    if style == "perm":
        drape = drape + .006 * np.sin(x * 105 + y * 60) * np.sin(y * 120 + z * 40)
    d = smin(np.maximum(cap, -.03 - y), drape, .02)
    d = np.maximum(d, -face_open)
    d = np.maximum(d, -(cone(q, (0, -.09, .0), (0, -.27, .012), .050, .062)))
    return np.maximum(d, lo - y)


def head_parts(h):
    lo, hi = HC + [-.105, -.150, -.135], HC + [.105, .150, .140]
    parts = [(SKIN, 1.0, lambda p: np.maximum(skull(p, h), 1.535 - p[..., 1]), (lo, hi), .0042, 1500)]
    b = .16
    parts.append((HAIR, 1.0, lambda p: hair(p, h), (HC + [-b, -.26, -.16], HC + [b, .19, .19]), .0075, 750))
    for s in (-1, 1):
        parts.append((RAW, "eye", lambda p, s=s: ell(p - HC, (s * .031, .0045, -.0790), (.0128, .0128, .0128)), (HC + [s * .031 - .016, -.012, -.096], HC + [s * .031 + .016, .021, -.062]), .0026, 150))
    if h.get("mustache"):
        parts.append((HAIR, .8, lambda p: cone(np.abs(p - HC) * [1, 0, 0] + (p - HC) * [0, 1, 1], (0, -.0435, -.100), (.026, -.052, -.086), .0058, .0035), (HC + [-.04, -.065, -.115], HC + [.04, -.03, -.07]), .004, 90))
    if h.get("beard"):
        parts.append((HAIR, .7, lambda p: np.maximum(np.maximum(skull(p, h) - .006, (p - HC)[..., 1] + .046 - .55 * np.maximum(0, np.abs((p - HC)[..., 0]) - .035)), np.maximum(-ell(p - HC, (0, -.057, -.10), (.024, .012, .03)), np.maximum((p - HC)[..., 2] - .005, -.112 - (p - HC)[..., 1]))), (HC + [-.09, -.125, -.12], HC + [.09, .01, .02]), .0055, 260))
    if h.get("glasses"):
        def specs(p):
            q = p - HC
            d = 9
            for s in (-1, 1):
                c = q - [s * .031, .004, -.105]
                ring = np.abs(np.maximum(np.abs(c[..., 0]) - .016, np.abs(c[..., 1]) - .012)) - .0016
                d = np.minimum(d, np.maximum(ring, np.abs(c[..., 2]) - .0022))
                d = np.minimum(d, cone(q, (s * .050, .008, -.103), (s * .080, .006, .006), .0020, .0020))
            return np.minimum(d, cone(q, (-.014, .008, -.106), (.014, .008, -.106), .002, .002))
        parts.append((RAW, (.05, .04, .04), specs, (HC + [-.09, -.016, -.114], HC + [.09, .024, .012]), .0026, 420))
    if h.get("cap"):
        c = h["cap"]
        parts.append((RAW, c, lambda p: np.minimum(np.maximum(skull(p, h) - .026, .044 - (p - HC)[..., 1]), np.maximum(ell(p - HC, (0, .046, -.115), (.075, .007, .070)), (p - HC)[..., 2] + .06)), (HC + [-.13, .03, -.20], HC + [.13, .16, .15]), .008, 260))
    return parts


def mesh(sdf, box, step, target):
    lo, hi = np.array(box[0]) - step * 2, np.array(box[1]) + step * 2
    ax = [np.arange(lo[i], hi[i] + step, step) for i in range(3)]
    grid = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
    v = np.pad(sdf(grid).astype(np.float32)[1:-1, 1:-1, 1:-1], 1, constant_values=.05)
    if v.min() >= 0:
        raise ValueError("empty part")
    p, f, _, _ = marching_cubes(v, 0)
    p = p * step + lo
    f = f.astype(np.int64)
    if len(f) > target:
        p, f = fast_simplification.simplify(p.astype(np.float32), f.astype(np.int32), target_reduction=1 - target / len(f), agg=3)
    p = p.astype(float)
    # Marching cubes chews the edge of a collar into teeth: put every corner back on the true surface, sharp edges included.
    for _ in range(6):
        h = step * .25
        d = sdf(p)
        g = np.stack([sdf(p + np.eye(3)[i] * h) - sdf(p - np.eye(3)[i] * h) for i in range(3)], -1) / (2 * h)
        p -= np.clip(d, -step, step)[:, None] * g / np.maximum((g * g).sum(-1, keepdims=True), .25) * .8
    e = step * .8
    n = np.stack([sdf(p + np.eye(3)[i] * e) - sdf(p - np.eye(3)[i] * e) for i in range(3)], -1)
    n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)
    t = p[f]
    face = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    keep = np.linalg.norm(face, axis=1) > 1e-10
    f, face = f[keep], face[keep]
    flip = (face * n[f].mean(1)).sum(1) > 0   # Godot front faces wind clockwise
    f[flip] = f[flip][:, ::-1]
    return p, n, f


def weights(p, is_head):
    if is_head:
        w = np.zeros((len(p), 17))
        t = np.clip((p[:, 1] - 1.50) / .06, 0, 1)
        w[:, 4], w[:, 3] = t, 1 - t
        # Long hair follows the upper back a little instead of sweeping through the shoulders.
        d = np.clip((1.55 - p[:, 1]) / .12, 0, .7) * (p[:, 2] > .02)
        w *= (1 - d)[:, None]
        w[:, 2] += d
        return w
    st = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
    y = p[:, 1]
    d = {"t": torso(p, "m", 0)}
    for k in "lr":
        d["a" + k] = np.minimum(arm(p, k, "m", 0), hand(p, k))
        d["g" + k] = np.minimum(leg(p, k, "m", 0), shoe(p, k))
    share = {k: np.exp(-np.maximum(v, -.03) / .016) for k, v in d.items()}
    for k, s in (("l", -1), ("r", 1)):
        share["g" + k] *= st(.97, .84, y) * (st(-.05, .03, p[:, 0] * s) if True else 1)
        share["a" + k] *= st(.075, .235, p[:, 0] * s + (1.40 - y) * .15)
    share["t"] *= st(.76, .90, y) + 1e-6
    tot = sum(share.values())
    w = np.zeros((len(p), 17))
    ts = share["t"] / tot
    a, b, c = st(1.00, 1.14, y), st(1.14, 1.28, y), st(1.44, 1.52, y)
    w[:, 0] += ts * (1 - a); w[:, 1] += ts * a * (1 - b); w[:, 2] += ts * b * (1 - c); w[:, 3] += ts * c
    for k, i in (("l", 5), ("r", 8)):
        s = share["a" + k] / tot
        e = st(-.10, .10, along(p, J["fore_" + k], J["hand_" + k]))
        h = st(-.06, .10, along(p, J["hand_" + k], J["hand_" + k] + (J["hand_" + k] - J["fore_" + k])))
        w[:, i] += s * (1 - e); w[:, i + 1] += s * e * (1 - h); w[:, i + 2] += s * h
    for k, i in (("l", 11), ("r", 14)):
        s = share["g" + k] / tot
        e = st(.56, .44, y); h = st(.13, .07, y)
        w[:, i] += s * (1 - e); w[:, i + 1] += s * e * (1 - h); w[:, i + 2] += s * h
    return w


def paint(region, tint, p, n, spec, is_head):
    c = np.ones((len(p), 3))
    if isinstance(tint, tuple):
        c[:] = tint
    elif tint == "eye":
        q = p - HC
        r = np.hypot(np.abs(q[:, 0]) - .031, q[:, 1] - .0045)
        c[:] = (.80, .77, .72)
        c[r < .0068] = (.17, .11, .07)
        c[r < .0034] = (.02, .02, .02)
        c[q[:, 2] > -.080] = (.5, .4, .36)
        c *= np.where(q[:, 1] > .0110, .45, 1)[:, None]
    else:
        c *= tint
    # Painted shading, the way low-poly games of the period fake soft occlusion.
    if region == SKIN and is_head:
        q = p - HC
        ax = np.abs(q[:, 0])
        g = lambda cx, cy, sx, sy: np.exp(-((ax - cx) / sx) ** 2 - ((q[:, 1] - cy) / sy) ** 2) * (q[:, 2] < -.05)
        c *= (1 - .42 * g(.031, .008, .021, .012))[:, None]
        c *= (1 - .22 * g(.011, -.036, .009, .006))[:, None]
        m = g(0, -.058, .023, .0095)[:, None]
        lip = np.array([.80, .50, .47]) if spec["sex"] == "f" else np.array([.88, .70, .66])
        c = c * (1 - m) + c * lip * m
        c *= (1 - .55 * g(0, -.0578, .022, .0016))[:, None]
        k = g(.044, -.030, .020, .018)[:, None] * .5
        c = c * (1 - k) + c * np.array([1.05, .84, .80]) * k
        brow = np.exp(-((q[:, 1] - .0255 - .12 * np.maximum(0, .03 - np.abs(ax - .012))) / .0048) ** 2) * ((ax > .012) & (ax < .050) & (q[:, 2] < -.05))
        c *= (1 - (.70 if spec["sex"] == "m" else .60) * brow)[:, None]
        if spec["sex"] == "m":
            st = np.clip((-.040 - q[:, 1]) / .03, 0, 1) * (q[:, 2] < .0) * (q[:, 1] > -.11)
            c *= 1 - st[:, None] * np.array([.20, .17, .13])
        c *= (1 - .13 * np.clip((-.090 - q[:, 1]) / .05, 0, 1))[:, None]
    if region == SKIN and not is_head:  # the neck darkens towards the jaw by as much as the head's own neck does
        c *= (1 - .13 * np.clip((p[:, 1] - 1.44) / .07, 0, 1) * (np.abs(p[:, 0]) < .09))[:, None]
    if region in (TOP, BOTTOM):
        c *= (.90 + .10 * np.clip(n[:, 1] * 1.5 + .5, 0, 1))[:, None]
        under = np.exp(-((np.abs(p[:, 0]) - .19) / .035) ** 2 - ((p[:, 1] - 1.30) / .07) ** 2)
        c *= (1 - .35 * under)[:, None]
        if region == TOP and spec.get("placket"):
            c *= np.where((np.abs(p[:, 0]) < .010) & (n[:, 2] < -.3), .72, 1)[:, None]
    if region == BOTTOM:
        c *= (1 - .3 * np.exp(-(p[:, 0] / .025) ** 2) * (p[:, 1] < .9))[:, None]
    if region == HAIR:
        c *= (.72 + .28 * np.clip(n[:, 1] + .4, 0, 1))[:, None] * (.88 + .12 * np.sin(np.arctan2(p[:, 0], p[:, 2]) * 40))[:, None]
    if region == SHOE:
        c *= np.where(p[:, 1] < .018, .45, 1)[:, None]
    return np.clip(c, 0, 1)


def bake(path, parts, spec, is_head, scale=1.0):
    P, N, C, R, W, F = [], [], [], [], [], []
    base = 0
    for region, tint, sdf, box, step, tris in parts:
        p, n, f = mesh(sdf, box, step / min(1, scale ** .5), int(tris * scale))
        P.append(p); N.append(n); C.append(paint(region, tint, p, n, spec, is_head)); R.append(np.full(len(p), region, float))
        W.append(weights(p, is_head)); F.append(f + base)
        base += len(p)
    p, n, c, r, w, f = map(np.concatenate, (P, N, C, R, W, F))
    top = np.argsort(-w, axis=1)[:, :4]
    tw = np.take_along_axis(w, top, 1)
    tw /= np.maximum(tw.sum(1, keepdims=True), 1e-9)
    with open(path, "wb") as o:
        o.write(struct.pack("<II", len(p), f.size))
        for a, t in ((p, "<f4"), (n, "<f4"), (np.c_[c * 255, np.full(len(c), 255)], "u1"), (r, "<f4"), (top, "u1"), (tw, "<f4"), (f, "<u4")):
            o.write(np.ascontiguousarray(a).astype(t).tobytes())
    return len(f)


BODIES = {
    "m_guayabera": dict(sex="m", fat=.02, top="guayabera", bottom="trousers", placket=1),
    "m_tee": dict(sex="m", fat=0, top="tee", bottom="trousers"),
    "m_tank": dict(sex="m", fat=0, top="tank", bottom="shorts"),
    "m_suit": dict(sex="m", fat=.01, top="suit", bottom="trousers", tie=(.36, .10, .12)),
    "m_jacket": dict(sex="m", fat=0, top="jacket", bottom="trousers"),
    "m_heavy": dict(sex="m", fat=.075, top="guayabera", bottom="trousers", placket=1),
    "m_track": dict(sex="m", fat=.02, top="track", bottom="flare"),
    "m_cop": dict(sex="m", fat=.03, top="cop", bottom="trousers"),
    "f_dress": dict(sex="f", fat=0, top="dress", bottom="bare"),
    "f_blouse": dict(sex="f", fat=0, top="blouse", bottom="trousers", belt=1),
    "f_tank": dict(sex="f", fat=0, top="tank", bottom="shorts"),
    "f_heavy": dict(sex="f", fat=.06, top="dress", bottom="bare"),
    "f_jacket": dict(sex="f", fat=0, top="jacket", bottom="trousers"),
    "f_tee": dict(sex="f", fat=.01, top="tee", bottom="flare"),
}
HEADS = {
    "m_short": dict(sex="m", hair="short"), "m_slick": dict(sex="m", hair="slick", mustache=1, jaw=1.1),
    "m_mullet": dict(sex="m", hair="mullet", jaw=1.15, nose=1.1), "m_afro": dict(sex="m", hair="afro", nose=1.25, lips=1.4, jaw=1.05),
    "m_bald": dict(sex="m", hair="bald", old=1, nose=1.2, glasses=1), "m_beard": dict(sex="m", hair="short", beard=1, mustache=1, jaw=1.05),
    "m_glasses": dict(sex="m", hair="short", glasses=1, jaw=.9), "m_cap": dict(sex="m", hair="short", cap=(.14, .20, .36), jaw=1.05),
    "m_cop": dict(sex="m", hair="short", cap=(.05, .06, .10), mustache=1, jaw=1.15),
    "f_long": dict(sex="f", hair="long", jaw=.8, nose=.8, lips=1.2), "f_perm": dict(sex="f", hair="perm", jaw=.8, nose=.85, lips=1.2),
    "f_bob": dict(sex="f", hair="bob", jaw=.85, nose=.8, lips=1.1), "f_bun": dict(sex="f", hair="bun", jaw=.85, nose=.95, old=1, glasses=1),
    "f_afro": dict(sex="f", hair="afro", jaw=.85, nose=1.05, lips=1.5),
}


def job(a):
    kind, name, out = a
    spec = (BODIES if kind == "body" else HEADS)[name]
    make = body_parts if kind == "body" else head_parts
    n = [bake(f"{out}/{kind}_{name}{sfx}.mesh.bin", make(spec), spec, kind == "head", s) for sfx, s in (("", 1.0), ("_far", .28))]
    return f"{kind}_{name}: {n[0]} / {n[1]} tris"


if __name__ == "__main__":
    from multiprocessing import Pool
    out = sys.argv[1]
    Path(out).mkdir(parents=True, exist_ok=True)
    jobs = [("body", n, out) for n in BODIES] + [("head", n, out) for n in HEADS]
    if len(sys.argv) > 2:
        jobs = [j for j in jobs if j[1] in sys.argv[2:]]
    with Pool(4) as pool:
        for line in pool.imap_unordered(job, jobs):
            print(line)
