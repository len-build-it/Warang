"""Warang category badges: 12 object-shaped stickers, drawn on a 240 grid.

Run: python3 badges.py <output folder>. Writes one SVG per badge.
Every sticker is: soft shadow, paper edge, then the art with an ink outline.
"""
import sys
from pathlib import Path

INK, PAPER, GOLD = "#2b1d14", "#fffdf6", "#e8a020"
LINE, EDGE = 5, 15
_n = 0


def O(d, fill, *inside, w=LINE):
    """An outlined shape. `inside` is drawn on it and clipped to it."""
    global _n
    _n += 1
    clip = (f'<clipPath id="k{_n}"><path d="{d}"/></clipPath><g clip-path="url(#k{_n})">'
            + "".join(inside) + "</g>") if inside else ""
    art = (f'<path d="{d}" fill="{fill}"/>{clip}<path d="{d}" fill="none" stroke="{INK}" '
           f'stroke-width="{w}" stroke-linejoin="round"/>')
    return art, lambda c, e: f'<path d="{d}" fill="{c}" stroke="{c}" stroke-width="{w + 2 * e}" stroke-linejoin="round"/>'


def R(d, colour, w):
    """A rope: a thick line with an ink outline."""
    a = 'fill="none" stroke-linecap="round" stroke-linejoin="round"'
    return (f'<path d="{d}" {a} stroke="{INK}" stroke-width="{w + 2 * LINE}"/><path d="{d}" {a} stroke="{colour}" stroke-width="{w}"/>',
            lambda c, e: f'<path d="{d}" {a} stroke="{c}" stroke-width="{w + 2 * LINE + 2 * e}"/>')


def T(d, w=5):
    """A thin string: one ink line."""
    a = 'fill="none" stroke-linecap="round" stroke-linejoin="round"'
    return (f'<path d="{d}" {a} stroke="{INK}" stroke-width="{w}"/>',
            lambda c, e: f'<path d="{d}" {a} stroke="{c}" stroke-width="{w + 2 * e}"/>')


def G(transform, *parts):
    return (f'<g transform="{transform}">' + "".join(p[0] for p in parts) + "</g>",
            lambda c, e: f'<g transform="{transform}">' + "".join(p[1](c, e) for p in parts) + "</g>")


def F(d, fill, o=1):
    return f'<path d="{d}" fill="{fill}"' + (f' opacity="{o}"' if o != 1 else "") + "/>"


def L(d, colour, w):
    return f'<path d="{d}" fill="none" stroke="{colour}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'


def D(*marks):
    """Marks on top of the art that do not change the outline."""
    return "".join(marks), lambda c, e: ""


def C(x, y, rx, ry=None):
    ry = ry or rx
    return f"M{x-rx} {y}a{rx} {ry} 0 1 0 {2*rx} 0a{rx} {ry} 0 1 0 {-2*rx} 0z"


def sticker(parts, edge=PAPER, box="0 0 240 240"):
    def back(colour, spread):
        return "".join(p[1](colour, spread) for p in parts)

    rim = back(edge, EDGE / 2 + 4) if edge != PAPER else ""
    paper = back(PAPER, EDGE / 2 - (2 if rim else 0))
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{box}">'
            f'<g transform="translate(0 4)" opacity=".2">{back(INK, EDGE / 2 + (4 if rim else 1))}</g>'
            + rim + paper + "".join(p[0] for p in parts) + "</svg>")


# ------------------------------------------------------------------- cafe
def mug():
    flower = "".join(f'<ellipse cx="103" cy="137" rx="9" ry="14" fill="#d8482f" transform="rotate({a} 103 151)"/>' for a in range(8, 360, 72))
    return [
        R("M88 64q-13-13-1-25t1-23", "#fffaf0", 7), R("M122 60q-12-12 0-24t2-19", "#fffaf0", 7),
        R("M152 114q42-13 43 24 0 38-49 40", "#d8482f", 11),
        O("M52 93q52 12 104 0l-6 96q-2 21-21 22-26 2-50 0-19-1-21-22z", "#fbf3e2",
          F("M128 80h40v140h-58q22-60 18-140z", "#e6d6ba"),
          flower, F(C(103, 151, 6), "#f2b84b"), F("M116 168q16-6 22 6-14 8-22-6z", "#4d7a3a")),
        O(C(104, 92, 53, 14), "#d8482f"),
        O(C(104, 93, 41, 8), "#5a2f1b", F("M70 94q30 12 68-3v14H70z", "#7d4527"), w=3),
    ]


def pandesal():
    return [O("M136 212q-7-46 36-47 46-1 47 40 0 9-10 9-32 2-64 1-8 0-9-3z", "#dc9a45",
              F("M190 160q22 30 6 60h30v-60z", "#b9722c"), L("M156 185q14-10 32-5", "#f9e3b4", 6),
              *[F(C(x, y, 1.8), "#f9e3b4") for x, y in ((160, 198), (175, 194), (189, 200), (170, 206))])]


# ------------------------------------------------------------------- food
def _stick(meat):
    cut = [("M103 {a}q17-9 35 1 6 16-2 31-17 8-33 0-7-16 0-32z"), ("M105 {a}q15-6 31-1 8 15 1 31-16 9-34 1-6-17 2-31z")]
    out = [R("M120 18V228", "#e2b878", 4)]
    for i, y in enumerate((34, 73, 112, 151)):
        fill = "#f4d9b0" if i == meat else "#b8431c"
        dark = "#dba868" if i == meat else "#8a2d12"
        out.append(O(cut[i % 2].format(a=y), fill, F(f"M127 {y-10}h20v50h-26q12-24 6-50z", dark),
                     L(f"M109 {y+10}l9-3M108 {y+21}l13-4", "#6b2410" if i != meat else "#b8431c", 3.5)))
    return out


def barbecue():
    leaf = O("M34 206Q6 92 84 34q56-34 122-14 18 84-30 138-54 58-142 48z", "#5f9a3c",
             F("M206 20Q126 90 34 206q92 14 142-48 48-54 30-138z", "#477a2b"),
             *[L(d, "#a9cf74", 3) for d in ("M36 204Q104 104 204 22", "M70 156Q58 110 66 74", "M104 116Q98 72 112 38", "M96 128q40 10 74 34", "M136 86q36 8 60 26")])
    return [leaf, G("translate(-16 2) rotate(-14 120 120)", *_stick(1)), G("translate(28 6) rotate(13 120 120)", *_stick(2))]


# ----------------------------------------------------------------- sweets
def halohalo():
    glass = "M66 92h104l-17 104q-2 10 6 17H77q8-7 6-17z"
    return [
        R("M160 82L190 18", "#d9dde0", 6),
        G("rotate(-20 84 50)", O("M74 14h17v66H74z", "#e2a24c", L("M74 26l17 8M74 40l17 8M74 54l17 8", "#a8652a", 3))),
        O("M88 84q-6-46 32-48 40 0 36 48z", "#9b6fd0", F("M126 34q26 22 14 52h26V34z", "#7a4fb3"), L("M102 62q3-12 14-15", "#d9c2f2", 6)),
        O("M58 88q2-19 25-19 15-8 25 4 14-8 28 1 22-7 32 4 14 0 13 13-60 9-123-3z", "#fdfbf5", F("M150 66q12 16 0 30h40V66z", "#dfe6ea"), F("M112 74l14-4 3 11-12 3z", "#d8482f"), F("M80 80l11-3 3 8-12 2z", "#6fa03c")),
        O(glass, "#f7ead2", F("M60 112h120v22H60z", "#f5b83d"), F("M60 134q60-9 120 0v20H60z", "#fdfbf5"), F("M60 154q60 8 120 0v21H60z", "#7fae3f"),
          F("M60 175h120v22H60z", "#a3283a"), *[F(C(x, 186, 6, 4.5), "#6e1524") for x in (95, 113, 131, 147)],
          *[F(C(x, 123, 5), "#e07b2a") for x in (88, 108, 130, 150)], F("M60 197h120v20H60z", "#cfdfe2"), F("M82 100l7 0 10 92h-6z", "#ffffff", .65)),
    ]


# -------------------------------------------------------------- nightlife
def mic():
    mesh = [L(f"M{40+i*13} 0L{110+i*13} 110M{170-i*13} 0L{100-i*13} 110", "#7c828c", 2.5) for i in range(-3, 9)]
    return [
        R("M78 200q-2 26-28 22-30-8-26-36", "#4a3a78", 5),
        G("rotate(28 120 120)",
          O("M97 96h46l-9 104q-1 12-14 12t-14-12z", "#9b7fd6", F("M126 90h24l-10 126h-22q10-60 8-126z", "#6d4fb0"), F("M113 124h14v22h-14z", "#2b1d14"), F(C(120, 131, 3.5), "#f2b84b"), L("M104 112l5 70", "#cfbdf2", 5)),
          O(C(120, 58, 41, 43), "#dfe3e8", *mesh, F("M134 10q26 44-6 96h50V10z", "#7c828c", .45), F(C(103, 38, 10, 7), "#ffffff")),
          O("M80 84q40 12 80 0l-6 20q-34 9-68 0z", "#f2b84b", F("M132 80h34v32h-40z", "#c98516"))),
        O("M36 70l44-14v52q2 14-13 16-14 1-14-10 1-11 15-10V76l-20 6v38q1 14-13 15-14 0-13-11 2-11 14-10z", "#f0577f"),
    ]


# ------------------------------------------------------------------ beach
def paraw():
    return [
        O("M108 16q-58 56-76 140 40 8 76 1z", "#2f78c4", F("M96 10h20v160H84q14-80 12-160z", "#215a9a"), F("M54 100q26-6 60-4v20q-34-3-66 3z", "#fdf6e4"), F("M40 134q34-6 74-3v10q-38-4-76 3z", "#f2b84b")),
        O("M124 40q54 40 74 112-36 10-74 4z", "#fdf6e4", F("M160 30h50v130h-44q8-70-6-130z", "#e2d4b5"), F("M120 104q30-6 74-2v18q-40-6-74 0z", "#d8482f")),
        R("M116 12V172", "#b07a3f", 3),
        O("M14 168q100 14 212-4-10 38-46 40H64q-36-2-50-36z", "#fdf6e4", F("M10 190q110 12 222-6v30H20z", "#2fa7a0"), F("M150 160h90v50h-110q18-24 20-50z", "#000", .1)),
        O("M4 206q14-14 29 0 14 11 29 0 14-13 29 0 15 11 29 0 14-13 29 0 15 11 29 0 14-13 29 0 15 10 29 0v13q-116 13-232 0z", "#7cc8e8", L("M22 217q12 6 24 0M104 218q12 6 24 0M178 217q12 6 24 0", "#ffffff", 3.5)),
    ]


# ----------------------------------------------------------------- island
def island():
    frond = lambda t: G(t, O("M0 0Q-26-26-58-6q24-5 30 6 12-7 28 0z", "#5f9a3c", L("M-4-2q-22-14-44-6", "#a9cf74", 2.5)))
    return [
        R("M150 142q18-38 6-88", "#a8703c", 9),
        frond("translate(156 54)"), frond("translate(156 54) rotate(48) scale(.95)"), frond("translate(156 54) scale(-1 1)"), frond("translate(156 54) rotate(-42) scale(-.95 .95)"),
        O(C(149, 63, 7), "#7d4527", w=3.5), O(C(163, 64, 7), "#7d4527", w=3.5),
        O("M32 188q-4-44 10-62 0-34 22-46 20-20 40 4 18 12 16 40 14 8 13 30l8 34z", "#c9c2b4", F("M92 60q22 50 6 140h60V60z", "#9c9484"),
          F("M36 128q4-46 30-52 26-16 42 12 14 10 12 32-14-14-22 2-10-14-22 0-14-10-24 8-8-10-16-2z", "#5f9a3c"), L("M62 146v22M84 138v18M106 150v24", "#7d7566", 4)),
        O("M18 192q24-18 60-14 50-22 98-6 34 0 46 20z", "#f5dfae", F("M150 160h80v40h-96q18-14 16-40z", "#dfbf82")),
        O("M8 196q18-10 37 0t37 0 38 0 38 0 37 0 37 0q-6 32-60 34H76q-58-2-68-34z", "#2fa7a0", F("M8 214q110 14 224-2v24H8z", "#1f7d78"), L("M44 212q12 6 24 0M118 214q12 6 24 0M170 208q10 5 20 0", "#d5f3ef", 3.5)),
    ]


# ----------------------------------------------------------------- nature
def falls():
    return [
        O("M12 194Q44 122 78 66q10-14 20 0l22 34 24-60q9-16 19 0 40 72 66 154-108 16-217 0z", "#6f9f3f",
          F("M88 60l-4 140h40V110zM152 32q-4 90 14 170h70V60z", "#4b7a2c"), F("M120 100l24-60q9-16 19 0l16 34-14-6-10 14-12-10-12 26z", "#9cc764"),
          F("M100 96q20-8 38 0-3 36 8 66l14 40H76l14-40q12-30 10-66z", "#8d8577"), F("M108 98q12-5 23 0-3 50 14 104H92q18-54 16-104z", "#bfe6f5"), L("M114 108q-1 44-10 78M125 112q0 40 9 70", "#ffffff", 4)),
        O("M46 196q-24-4-20-22 6-14 22-9 10-16 26-6 16-2 16 14 2 18-14 22z", "#3f6b26", F("M60 158q14 20 4 40h34v-40z", "#2f521b")),
        O("M150 198q-14-6-10-20 6-12 20-7 10-15 26-6 18-3 19 12 8 16-8 20z", "#3f6b26", F("M180 158q14 20 4 40h34v-40z", "#2f521b")),
        O("M22 198q98-14 196 0-8 26-60 28H80q-50-2-58-28z", "#5fb7dc", F("M22 212q90 12 198-2v20H40z", "#3a8fb8"), L("M88 207q14-6 28 0M130 212q12-5 24 0", "#ffffff", 4)),
    ]


# ------------------------------------------------------------------- park
def kite():
    bow = lambda x, y, r, c: G(f"translate({x} {y}) rotate({r})", O("M0 0L-17-11q-5 11 0 22zM0 0L17-11q5 11 0 22z", c, w=4))
    return [
        T("M92 158q-36 8-30 30t34 14 40 6-6 22"),
        bow(63, 176, 60, "#f2b84b"), bow(96, 203, -8, "#2fa7a0"), bow(137, 208, 30, "#f0577f"),
        G("rotate(24 130 90)",
          O("M130 6L198 78 130 182 62 78z", "#e8664f", F("M130 0h80v78h-80z", "#f2b84b"), F("M130 78h80v110h-80z", "#2fa7a0"), F("M50 78h80v110H50z", "#fdf6e4"),
            F("M130 0h80L160 200h-10z", "#000", .1), L("M130 6V182M62 78Q130 66 198 78", "#7d4527", 4.5)),
          O(C(130, 76, 15), "#fdf6e4", w=4),
          D(*[f'<path d="M130 76l-4-9 4-19 4 19z" fill="{GOLD}" transform="rotate({a} 130 76) translate(130 76) scale(.62) translate(-130 -76)"/>' for a in range(0, 360, 45)])),
    ]


# ----------------------------------------------------------------- church
def bell():
    return [
        R("M120 214q-3 14 2 20", "#e2b878", 3),
        O(C(120, 200, 17, 16), "#7d4527", F("M126 180h20v40h-26q10-20 6-40z", "#57301b")),
        O("M100 30h40v30h-40z", "#c98516"),
        O("M34 22q86-14 172 0v24q-86-10-172 0z", "#a8703c", L("M52 32q50-6 90-3M150 34q22 0 40 3", "#7d4b25", 3.5), F("M26 44q90-14 186 0v8H26z", "#7d4b25")),
        O("M34 182q22-20 24-66 2-60 62-61 60 1 62 61 2 46 24 66-86 20-172 0z", "#efab2c",
          F("M142 50h70v150h-86q26-60 16-150z", "#c27f14"), L("M84 86q-9 18-9 46", "#ffe2a0", 9), L("M54 148q66 16 132 0M50 160q70 17 140 0", "#8f5a0c", 3.5),
          F("M115 94h10v11h11v10h-11v24h-10v-24h-11v-10h11z", "#8f5a0c")),
        O("M28 176q92 24 184 0 8 4 5 14-96 26-194 0-3-10 5-14z", "#f7c65a", F("M150 176h80v36h-94q16-14 14-36z", "#c98516")),
    ]


# --------------------------------------------------------------- heritage
def house():
    capiz = lambda x: O(f"M{x} 104h40v36h-40z", "#fbf3e2", L(f"M{x+10} 104v36M{x+20} 104v36M{x+30} 104v36M{x} 116h40M{x} 128h40", "#c9b48a", 2.5), F(f"M{x} 104h40l-40 26z", "#ffffff", .6), w=4)
    return [
        O("M44 146h152v72H44z", "#d9c7a4", L("M44 164h30M60 146v18M52 182h22M44 200h30M166 164h30M180 146v18M168 182h28M166 200h30M184 182v18M60 182v18", "#ab9468", 3), F("M156 146h50v80h-56z", "#000", .1)),
        O("M100 218v-40q0-20 20-20t20 20v40z", "#7d4527", L("M120 160v58", INK, 3), F(C(128, 192, 3), "#f2b84b"), F("M126 150h20v70h-20z", "#000", .15)),
        O("M32 94h176v54H32z", "#a35a30", F("M166 90h50v60h-56z", "#7d4020"), F("M30 143h180v8H30z", "#6b3418")),
        capiz(48), capiz(100), capiz(152),
        O("M10 98Q50 78 70 34h100q20 44 60 64-110 14-220 0z", "#d2523a", F("M140 28h40q10 44 56 74l-70 6q-4-46-26-80z", "#a33a26"),
          L("M84 40Q72 78 44 100M104 38q-6 40-20 64M122 38v66M140 38q6 40 18 64M158 40q12 38 38 58", "#8a2d1b", 3)),
        O("M66 24h108v14H66z", "#e98a5b"),
    ]


# ----------------------------------------------------------------- market
def bayong():
    a, b = "#e6bd72", "#2f8f88"
    weave = [F(f"M{38+c*20} {110+r*18}h20v18h-20z", b if (r + c) % 2 else "#d8482f" if r == 2 else a) for r in range(7) for c in range(9)]
    return [
        G("rotate(-24 78 80)", O("M66 112q-20-52 2-84 12-14 24 0 20 34 2 84z", "#6b3f8f", F("M84 20h30v100H80q14-50 4-100z", "#4c2a6b"), L("M70 50q-4 20 0 40", "#b694d4", 5)), O("M66 34q4-22 14-24 14 4 16 24-14-8-30 0z", "#5f9a3c")),
        O("M112 108Q92 60 110 34q12-20 28-6 22-8 26 14 18 8 8 30l-22 38z", "#7fb24a", F("M146 20q22 40-6 92h46V20z", "#55852d"), L("M130 106q-4-34 8-62M134 82l-14-14M138 70l16-14", "#e4f3c4", 4)),
        O(C(178, 92, 24, 23), "#e0452f", F("M186 60h30v60h-40q18-24 10-60z", "#b32d1c"), F(C(168, 82, 6, 4), "#ffc9ba"), F("M166 72l12-5 12 5-8 3-3 7-5-7z", "#4d7a3a")),
        R("M84 118Q88 62 120 62t36 56", "#c98a3a", 7),
        O("M36 110q84 12 168 0l-12 100q-2 14-16 15H64q-14-1-16-15z", a, *weave, F("M160 104h50v130h-66q22-60 16-130z", "#000", .14)),
        O("M32 104q88 14 176 0v18q-88 14-176 0z", "#f3d59a"),
    ]


# ------------------------------------------------------------------- stay
def key():
    return [
        R("M92 66q52-30 78 24", "#d8482f", 4),
        G("rotate(14 176 146)",
          O("M150 104q26-26 52 0v88q0 12-12 12h-28q-12 0-12-12z", "#a8703c", F("M186 80h30v130h-40q16-60 10-130z", "#7d4b25"), L("M160 128q2 30 0 62", "#c98f56", 4)),
          O(C(176, 108, 7), "#fdf6e4", w=4),
          O("M160 134h32v44h-32z", "#fdf6e4", L("M167 146h18l-10 24", "#b3331f", 6), w=4)),
        G("rotate(-12 80 120)",
          O("M70 100h22v118q-11 8-22 0z", "#efab2c", F("M83 90h14v136H81z", "#c27f14")),
          O("M90 158h30v16h-10v10h10v18H90z", "#efab2c", F("M90 174h32v5H90z", "#c27f14")),
          O("M80 12q18-2 24 14 22 2 22 22t-22 24q-6 16-24 16t-24-16q-22-4-22-24t22-22q6-16 24-14zM80 34a16 16 0 1 0 .1 0z", "#f7c65a"),
          O("M64 86h34v15H64z", "#f7c65a")),
    ]


# ----------------------------------------------------------------- levels
# Level 1 is the object. Level 2 adds a companion, level 3 adds the scene, and
# level 4 is the full scene with a gold edge.
def cloud(x, y, k=1):
    return G(f"translate({x} {y}) scale({k})", O("M-34 14q-16-4-10-18 8-12 20-7 6-18 24-15 16 2 18 16 18-4 22 10 0 14-14 14z", "#fdfbf5", F("M10-26q18 20 4 44h40v-44z", "#d5e3ea")))


def sun(x, y, r=26):
    return O(C(x, y, r), "#f2b84b", F(f"M{x+2} {y-r-4}q{r*.8} {r*1.2} -4 {2*r+8}h{r*2}v-{2*r+8}z", "#dc9320"))


def ground(fill, shade, y=208, *inside):
    return O(f"M-8 {y}q64-14 130-4 70-12 126 4l-10 32q-118 14-236 0z", fill, F(f"M166 {y-14}h90v60h-124q34-20 34-60z", shade), *inside)


def tree(x, y, k=1):
    return G(f"translate({x} {y}) scale({k})", O("M-6 0h12v22h-12z", "#7d4527", w=4), O("M0-62l22 32h-9l16 32h-58l16-32h-9z", "#4b7a2c", F("M2-62l30 66h-26z", "#355c1d"), w=4))


def flower(x, y, c="#e0452f", k=1):
    return G(f"translate({x} {y}) scale({k})", *[G(f"rotate({a})", O("M0 0q-13-12 0-21 13 9 0 21z", c, w=3.5)) for a in range(0, 360, 72)], O(C(0, 0, 5), "#f2b84b", w=3))


def food_extra():
    bowl = [O("M2 176h74q-2 38-26 42H28q-24-4-26-42z", "#fdf6e4", F("M50 170h34v54H40q14-22 10-54z", "#dccdae"), F("M0 190h80v7H0z", "#2f78c4")),
            O(C(39, 176, 38, 11), "#7a3417"), O("M30 177q6-12 22-8-4 10-22 8z", "#e0452f", w=3)]
    rice = [O("M160 214q-2-48 40-48t42 48z", "#fffdf6", F("M206 160q18 26 4 60h40v-60z", "#e4dcc8"), L("M176 196l5-5M190 184l6 3M204 200l5-5M216 186l5 4M188 206l6 1", "#c9bea4", 3)), flower(200, 164, "#5f9a3c", .5)]
    return bowl, [], [ground("#b97a44", "#8d5528", 212, L("M10 222q60-8 110-2M130 230q50-6 90 0", "#8d5528", 3)), *rice]


def sweets_extra():
    bun = [O("M150 212q-10-36 34-38 48 0 44 38-36 8-78 0z", "#f0c56a", F("M196 168q24 24 6 52h40v-52z", "#cf9a3a"), L("M166 200q0-16 20-16 18 2 16 14-4 10-16 6", "#a8652a", 4.5)), O("M166 178q8-10 34-6 10 2 8 10-22 8-42-4z", "#fdfbf5", w=3.5)]
    cherry = [T("M34 192q4-24 24-34M60 196q4-24-2-38"), O(C(32, 200, 13), "#d8482f", F("M34 184h20v32H28q12-14 6-32z", "#a33a26")), O(C(60, 204, 13), "#d8482f", F("M62 188h20v32H56q12-14 6-32z", "#a33a26"))]
    cloth = ground("#fdf6e4", "#e2d4b5", 206, *[F(f"M{x} 190h12v60h-12z", "#9b6fd0", .75) for x in range(0, 250, 34)], F("M-10 218h260v8H-10z", "#9b6fd0", .5))
    return bun, [], [cloth, *bun, *cherry]


def nightlife_extra():
    grid = [L(f"M{150+i*15} 140v90M130 {146+i*15}h100", "#6f7d96", 2.5) for i in range(7)]
    ball = [T("M186 150v-34"), O(C(186, 186, 36), "#bcd3ee", *grid, F("M192 146q26 38-4 82h50v-82z", "#6f7d96", .5), F("M165 161h15v15h-15z", "#ffffff"), F("M195 191h15v15h-15z", "#f0577f"), F("M180 206h15v15h-15z", "#f2b84b"))]
    lights = [T("M-4 20q60 34 124 10t124-8")] + [O(f"M{x-8} {y}q-2 22 8 24 10-2 8-24z", c, w=4) for x, y, c in ((22, 32, "#f2b84b"), (62, 42, "#f0577f"), (170, 25, "#f2b84b"), (212, 26, "#2fa7a0"))]
    floor = ground("#4a3a78", "#33265a", 214, L("M20 226h40M90 232h50M170 226h40", "#9b7fd6", 4))
    return ball, lights, [floor]


def island_extra():
    boat = G("translate(66 206)", O("M-44-8q44 12 92-4-6 22-22 24h-50q-14-2-20-20z", "#e0452f", F("M8-14h50v40H-6q16-16 14-40z", "#a83020"), F("M-50-6h110v6H-50z", "#fdf6e4")), T("M-30 26h64M-22 14l-6 12M22 14l6 12", 4), R("M0-8v-28", "#b07a3f", 1), O("M4-34l28 22H4z", "#f2b84b", w=4))
    rock = G("translate(206 168)", O("M-24 26q-6-40 14-46 18-10 26 12 14 10 12 34z", "#c9c2b4", F("M4-26q12 26 0 56h30v-56z", "#9c9484"), F("M-26-2q4-30 28-24 14 6 18 18-22-6-46 6z", "#5f9a3c")))
    return [boat], [sun(70, 40, 24), cloud(214, 118, .55), rock], []


def nature_extra():
    return ([sun(110, 40, 27)], [cloud(26, 84, .7), cloud(212, 66, .55)],
            [tree(20, 200, .9), tree(46, 214, .75), G("translate(196 220)", O("M-34 14l32-48 34 48z", "#e8664f", F("M-2-40l40 60H8z", "#a83020"), F("M-10 16l10-28 10 28z", INK)))])


def park_extra():
    hill = O("M-8 218q60-34 126-12 60-26 130 4l-8 30q-120 14-240 0z", "#7fae3f", F("M160 190h100v60H128q34-22 32-60z", "#5a8429"), L("M26 224l4-9M36 226l0-10M200 222l4-9M210 224l0-10", "#4b7a2c", 4))
    bench = G("translate(186 192)", O("M-34-20h68v11h-68zM-38-2h76v11h-76z", "#a8703c", w=4), T("M-26 10v16M26 10v16M-26-9v8M26-9v8"))
    return [cloud(44, 74, .85)], [cloud(214, 152, .55)], [hill, bench, flower(30, 214, "#f0577f", .55), flower(120, 220, "#f2b84b", .5)]


def church_extra():
    dove = G("translate(200 78)", O("M-40 16q18-2 26-14 2-30 24-40 2 20-2 30 12-6 20 2l10 2-10 6q-6 22-32 20-20 2-36-6z", "#fffdf6", F("M-20 14q30 4 46-10v24h-50z", "#d5dbe2"), L("M20-1h.1", INK, 5), F("M28-4l12 2-11 5z", "#f2b84b")))
    candle = lambda x, h: G(f"translate({x} 214)", O(f"M-9 0v-{h}h18v{h}z", "#fdf6e4", F(f"M2-{h}h10v{h}H2z", "#dccdae"), w=4), O(f"M0-{h+4}q-11-10 0-26 11 16 0 26z", "#f2b84b", w=3.5))
    ledge = O("M-8 210h256v28q-126 8-256 0z", "#c9c2b4", F("M150 206h100v40H138z", "#9c9484"), L("M40 212v24M110 212v26M182 212v26M-6 223h250", "#7d7566", 3))
    return [dove], [], [candle(22, 34), candle(44, 22), candle(204, 24), candle(226, 38), ledge]


def heritage_extra():
    frond = lambda t: G(t, O("M0 0Q-22-20-46-4q18-4 24 4 10-6 22 0z", "#5f9a3c", w=4))
    palm = [R("M18 214q-10-100 18-176", "#a8703c", 7)] + [frond(f"translate(38 38) scale(.8) {t}") for t in ("", "rotate(46)", "scale(-1 1)", "rotate(-46) scale(-1 1)", "rotate(80) scale(.8)")]
    lamp = [R("M220 212v-84", "#4f544a", 3), O("M206 98h28l-5 30h-18z", "#ffe2a0", F("M220 98h14l-5 30h-9z", "#f2b84b"), w=4), O("M202 98q18-22 36 0z", "#4f544a", w=4)]
    street = ground("#c9c2b4", "#9c9484", 214, *[L(f"M{x} {y}h18", "#7d7566", 4) for x, y in ((14, 224), (50, 230), (88, 222), (124, 232), (160, 224), (198, 230))])
    return palm, [], [*lamp, street, flower(52, 212, "#f0577f", .6), flower(188, 214, "#f0577f", .6)]


def market_extra():
    fish = G("translate(64 204) rotate(-6)", O("M-58 2q30-34 72-18 14 6 20 14l26-18q-6 24 0 42l-26-14q-14 22-46 22-30-2-46-28z", "#9fc3dc", F("M-60 8q50 10 100 0v40H-60z", "#eef4f6"), L("M-24-14q8 14 0 28M-2-8q5 8 0 16M12-8q5 8 0 16", "#5a86a3", 3.5), F(C(-38, -1, 4), INK)))
    awning = [R("M6 44v176M234 44v176", "#a8703c", 5), O("M4 4h232l14 42q-10 16-30 2-18 16-40 0-18 16-40 0-20 16-40 0-20 16-40 0-20 14-40 0-20 12-30-2z", "#fdf6e4", *[F(f"M{20+i*80} 0h40l{(i-1)*10} 70h-40z", "#d8482f") for i in range(3)], F("M0 30h260v34H0z", "#000", .1))]
    table = ground("#a8703c", "#7d4b25", 214, L("M10 226q60-6 100 0M130 232q50-6 90 0", "#7d4b25", 3))
    return [fish], awning, [table, G("translate(0 -4)", fish), G("translate(204 214) scale(.8)", O(C(0, -14, 19, 18), "#f2902a", F("M4-36h30v44H-4q16-16 8-44z", "#c4661a")), O("M0-32q6-12 18-10-2 12-18 10z", "#5f9a3c", w=3.5))]


def stay_extra():
    slip = lambda t: G(t, O("M-15-34q0-16 16-16t16 18q-2 18-1 34 1 24-15 24t-16-24q1-20 0-36z", "#2fa7a0", F("M6-56h20v90H2q14-40 4-90z", "#1f7d78"), w=4.5), D(L("M1-34q-14 8-13 22M1-34q14 8 13 22", "#fdf6e4", 6)))
    pair = [slip("translate(182 40) rotate(14) scale(.72)"), slip("translate(216 50) rotate(24) scale(.72)")]
    mat = ground("#d8482f", "#a33a26", 212, *[F(f"M{x} 200l14 12-14 12-14-12z", "#f2b84b") for x in range(12, 250, 36)], F("M-10 230h260v4H-10z", "#fdf6e4"))
    return pair, [], [mat]


def cafe_extra():
    bean = lambda t, c: G(t, O("M-16 8q-6-24 14-28 20-2 18 20-10 18-32 8z", c, L("M-10 2q12-2 14-16", "#3d1f10", 4)))
    beans = [bean("translate(18 210)", "#7d4527"), bean("translate(42 196)", "#8f5230")]
    cloth = ground("#fdf6e4", "#e6d6ba", 208, *[F(f"M{x} 190h16v66h-16z", "#d8482f", .8) for x in range(-6, 250, 32)], F("M-10 220h270v9H-10z", "#d8482f", .55))
    return pandesal(), [cloth], beans


def beach_extra():
    crab = G("translate(50 224)", R("M-20-2l-14-14M20-2l14-14", "#e0452f", 4), O("M-24 4q0-20 24-20t24 20q-4 16-24 16T-24 4z", "#e0452f", F("M8-20q12 20 0 42h26v-42z", "#b32d1c"), F(C(-8, -4, 3.5), INK), F(C(8, -4, 3.5), INK)))
    star = G("translate(196 236) rotate(12)", O("M0-17l5 11 12 1-9 8 3 12-11-6-11 6 3-12-9-8 12-1z", "#f0577f", w=4))
    return [sun(196, 52, 28)], [], [ground("#f5dfae", "#dfbf82", 226), crab, star]


# category: (object, extras, True when the companion stands behind the object)
BADGES = {
    "cafe": (mug, cafe_extra, False), "food": (barbecue, food_extra, False),
    "sweets": (halohalo, sweets_extra, False), "nightlife": (mic, nightlife_extra, False),
    "beach": (paraw, beach_extra, True), "island": (island, island_extra, False),
    "nature": (falls, nature_extra, True), "park": (kite, park_extra, True),
    "church": (bell, church_extra, False), "heritage": (house, heritage_extra, True),
    "market": (bayong, market_extra, False), "stay": (key, stay_extra, False),
}


def levels(name):
    """The parts of a category's four levels."""
    draw, extra, behind = BADGES[name]
    companion, back, front = extra()
    pair = companion + draw() if behind else draw() + companion
    scene = [G("translate(19 10) scale(.84)", *back, *pair, *front)]
    return [draw(), pair, scene, scene]


if __name__ == "__main__":
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for name in BADGES:
        for level, art in enumerate(levels(name), 1):
            _n = 0
            svg = sticker(art, GOLD if level == 4 else PAPER, "-15 -11 270 270")
            (out / (f"{name}.svg" if level == 1 else f"{name}-level-{level}.svg")).write_text(svg)
