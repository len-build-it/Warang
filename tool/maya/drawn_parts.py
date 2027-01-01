"""Hand-drawn Gala parts in rig canvas units: alternate eyes and props.

Drawn in Gala's own style: a near-black outline about 6 units wide (the
traced outline is 18 to 22 source px, about 6.5 to 8 canvas units) and
Gala's palette plus the FEAT-003 keepsake accents.
"""
import math

INK = 0xFF0A0705
CREAM = 0xFFEEDABF
CARAMEL = 0xFFAB6E3A
BROWN = 0xFF77462A
GREY = 0xFF454441
MIDGREY = 0xFF7E7C7A
WHITE = 0xFFFFFFFF
AMBER = 0xFFD99430
DAGAT = 0xFF2D7A8A
DAGAT_DEEP = 0xFF1F5E6B
GUMAMELA = 0xFFC94A5A
OUT = 6.0

# Eye centres from the traced happy eyes (source px mapped to canvas).
EYE_L = (140.7, 72.6)
EYE_R = (213.9, 84.3)

# Three feather tips that grip the left lens from below, open at the wrist.
HAND = [('M', 98, 80), ('Q', 110, 72, 122, 76), ('Q', 132, 80, 127, 87),
        ('Q', 138, 88, 133, 97), ('Q', 140, 102, 130, 107),
        ('Q', 118, 116, 100, 113)]


def shape(cmds, fill=None, stroke=None, width=0.0):
    return {'fill': fill, 'stroke': stroke, 'width': width, 'cmds': cmds}


def oval(cx, cy, rx, ry):
    return [('O', cx, cy, rx, ry)]


def rrect(x, y, w, h, r):
    return [('R', x, y, w, h, r)]


def spiral(cx, cy, r, turns=1.75, n=48):
    pts = []
    for i in range(n + 1):
        t = i / n
        a = t * turns * 2 * math.pi
        rr = r * (0.15 + 0.85 * t)
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    return [('M', *pts[0])] + [('L', *p) for p in pts[1:]]


def drawn_parts(eyes_black_center):
    p = {}
    ecx, ecy = eyes_black_center
    p['eyesOpen'] = ((ecx, ecy), [
        shape(oval(*EYE_L, 7.2, 9.0), fill=INK),
        shape(oval(*EYE_R, 7.2, 9.0), fill=INK),
        shape(oval(EYE_L[0] - 2.2, EYE_L[1] - 3.2, 2.4, 2.4), fill=WHITE),
        shape(oval(EYE_R[0] - 2.2, EYE_R[1] - 3.2, 2.4, 2.4), fill=WHITE),
    ])
    p['eyesClosed'] = ((ecx, ecy), [
        shape([('M', x - 11, y - 1), ('Q', x, y + 7, x + 11, y - 1)], stroke=INK, width=4.4)
        for x, y in (EYE_L, EYE_R)
    ])
    p['eyesSwirl'] = ((ecx, ecy), [
        shape(spiral(x, y, 10), stroke=INK, width=3.4) for x, y in (EYE_L, EYE_R)
    ])
    # Bag: a small teal travel bag held where the camera is.
    p['propBag'] = ((58, 74), [
        shape([('M', 44, 34), ('Q', 58, 10, 72, 34)], stroke=INK, width=OUT),
        shape(rrect(28, 30, 60, 46, 12), fill=DAGAT, stroke=INK, width=OUT),
        shape(rrect(28, 30, 60, 18, 10), fill=DAGAT_DEEP, stroke=INK, width=OUT * 0.75),
        shape(rrect(51, 42, 14, 12, 3), fill=AMBER, stroke=INK, width=OUT * 0.6),
    ])
    # Postcard held in the same hand.
    p['propPostcard'] = ((60, 70), [
        shape(rrect(22, 26, 78, 54, 7), fill=CREAM, stroke=INK, width=OUT),
        shape(rrect(76, 33, 16, 19, 3), fill=GUMAMELA, stroke=INK, width=OUT * 0.55),
        shape([('M', 31, 46), ('L', 66, 46)], stroke=BROWN, width=3.2),
        shape([('M', 31, 56), ('L', 62, 56)], stroke=BROWN, width=3.2),
        shape([('M', 31, 66), ('L', 56, 66)], stroke=BROWN, width=3.2),
    ])
    # The left wing folded up to the binoculars. It hangs behind the body and
    # the head; its hand is drawn with the binoculars, in front of the face.
    p['wingRaised'] = ((104, 150), [
        shape([('M', 88, 184), ('Q', 50, 152, 62, 112), ('Q', 70, 86, 100, 80),
               ('L', 126, 112), ('L', 134, 160), ('Z',)],
              fill=CARAMEL, stroke=INK, width=OUT),
    ])
    # Binoculars over the eyes, and the hand that holds them.
    p['propBinoculars'] = ((177, 78), [
        shape([('M', *(EYE_L[0] + 8, EYE_L[1] - 7)), ('L', *(EYE_R[0] - 8, EYE_R[1] - 7)),
               ('L', *(EYE_R[0] - 8, EYE_R[1] + 6)), ('L', *(EYE_L[0] + 8, EYE_L[1] + 6)),
               ('Z',)], fill=GREY, stroke=INK, width=OUT),
        shape(oval(*EYE_L, 16, 16), fill=GREY, stroke=INK, width=OUT),
        shape(oval(*EYE_R, 16, 16), fill=GREY, stroke=INK, width=OUT),
        shape(oval(*EYE_L, 8.5, 8.5), fill=MIDGREY, stroke=INK, width=OUT * 0.5),
        shape(oval(*EYE_R, 8.5, 8.5), fill=MIDGREY, stroke=INK, width=OUT * 0.5),
        shape(oval(EYE_L[0] - 3, EYE_L[1] - 3, 2.6, 2.6), fill=WHITE),
        shape(oval(EYE_R[0] - 3, EYE_R[1] - 3, 2.6, 2.6), fill=WHITE),
        shape(HAND + [('L', 80, 120), ('L', 76, 98), ('Z',)], fill=CARAMEL),
        shape(HAND, stroke=INK, width=OUT),
    ])
    # The same binoculars, lowered into the raised hand.
    p['propBinocularsHeld'] = ((56, 70), [
        shape([('M', 48, 50), ('L', 74, 56), ('L', 72, 72), ('L', 46, 66), ('Z',)],
              fill=GREY, stroke=INK, width=OUT),
        shape(oval(40, 58, 17, 17), fill=GREY, stroke=INK, width=OUT),
        shape(oval(82, 68, 17, 17), fill=GREY, stroke=INK, width=OUT),
        shape(oval(40, 58, 9, 9), fill=MIDGREY, stroke=INK, width=OUT * 0.5),
        shape(oval(82, 68, 9, 9), fill=MIDGREY, stroke=INK, width=OUT * 0.5),
        shape(oval(37, 55, 2.6, 2.6), fill=WHITE),
        shape(oval(79, 65, 2.6, 2.6), fill=WHITE),
    ])
    # Nightcap drooping to the right with a pom, sitting on the head dome.
    p['propNightcap'] = ((190, 30), [
        shape([('M', 122, 52), ('Q', 150, -40, 236, -30), ('Q', 298, -22, 316, 40),
               ('Q', 288, 12, 262, 50), ('Q', 190, -4, 122, 52), ('Z',)],
              fill=DAGAT, stroke=INK, width=OUT),
        shape([('M', 114, 58), ('Q', 190, -6, 268, 52), ('L', 264, 66),
               ('Q', 190, 10, 118, 72), ('Z',)], fill=CREAM, stroke=INK, width=OUT),
        shape(oval(316, 46, 11, 11), fill=CREAM, stroke=INK, width=OUT),
    ])
    # Party hat: a striped cone with a pom.
    p['propPartyHat'] = ((196, 34), [
        shape([('M', 160, 38), ('L', 194, -34), ('L', 232, 34), ('Q', 196, 20, 160, 38), ('Z',)],
              fill=GUMAMELA, stroke=INK, width=OUT),
        shape([('M', 172, 14), ('Q', 196, 6, 218, 10)], stroke=CREAM, width=4.2),
        shape([('M', 182, -8), ('Q', 196, -13, 207, -10)], stroke=CREAM, width=4.0),
        shape(oval(194, -38, 9, 9), fill=AMBER, stroke=INK, width=OUT * 0.8),
    ])
    return p
