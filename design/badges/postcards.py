"""The pictures on the News postcards, drawn with the badge art (860 x 400).

Run: python3 -B postcards.py <output folder>. Writes one SVG per postcard.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from badges import C, D, F, G, L, O, R, T, bell, cloud, falls, flower, house, mug, paraw, sun  # noqa: E402

W, H = 860, 400


def art(*parts):
    return "".join(p[0] for p in parts)


def card(sky, *parts):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}">'
            f'<rect width="{W}" height="{H}" fill="{sky}"/>' + art(*parts) + "</svg>")


def shell(x, y, k=1, r=0, c="#fdf6e4"):
    return G(f"translate({x} {y}) rotate({r}) scale({k})",
             O("M-22 14Q-28-16 0-22 28-16 22 14 0 24-22 14z", c, F("M6-26q20 20 6 50h20v-50z", "#e2d4b5"),
               L("M0-18V16M-10-14l-4 28M10-14l4 28", "#cfa06a", 3)))


def palm(x, y, k=1, flip=1):
    frond = lambda t: G(t, O("M0 0Q-26-26-58-6q24-5 30 6 12-7 28 0z", "#5f9a3c", L("M-4-2q-22-14-44-6", "#a9cf74", 2.5)))
    return G(f"translate({x} {y}) scale({k * flip} {k})", R("M0 0q22-60 6-150", "#a8703c", 10),
             *[frond(f"translate(6 -150) {t}") for t in ("", "rotate(48) scale(.95)", "scale(-1 1)", "rotate(-42) scale(-.95 .95)", "rotate(84) scale(.8)")],
             O(C(-2, -141, 7), "#7d4527", w=3.5), O(C(12, -140, 7), "#7d4527", w=3.5))


def puka():
    return card(
        "#bfe6f5", sun(660, 92, 44), cloud(210, 90, 1.3), cloud(388, 58, .8),
        O("M-10 214q90-54 210-46 70 6 170 80H-10z", "#6f9f3f", F("M150 160h190v90H120q50-40 30-90z", "#4b7a2c")),
        O(f"M-10 232h{W+20}v180H-10z", "#2fa7a0", F(f"M-10 288h{W+20}v120H-10z", "#5fc3bb"),
          L("M60 258h60M250 270h84M610 256h70M740 280h60M420 300h60", "#d5f3ef", 5)),
        G("translate(430 34) scale(1.02)", *paraw()[:-1]), D(L("M428 252q18-14 36 0t36 0 36 0 36 0 36 0 36 0 36 0", "#ffffff", 7)),
        O("M-10 330q130-36 290-8 210 34 590-14v110H-10z", "#f5dfae", F("M-10 372q300-30 880 10v40H-10z", "#e8c98c"), L("M-10 322q130-34 290-8 210 34 590-14", "#ffffff", 8)),
        palm(92, 356, 1.45), shell(300, 366, 1), shell(362, 378, .7, 24, "#f7c9b8"), shell(640, 366, .85, -16), shell(716, 376, .6, 18, "#f7c9b8"),
        flower(178, 372, "#f0577f", .8))


def jawili():
    rock = lambda x, y, w, h: O(f"M{x} {y+h}q-10-{h} {w*.3}-{h} {w*.4}-14 {w*.7} 6 {w*.2} 20 {w*.16} {h-6}z", "#b5ab9a", F(f"M{x+w*.6} {y-10}h{w}v{h+20}h-{w}q30-30 0-{h+20}z", "#8d8577"))
    pool = lambda x, y, w: O(f"M{x} {y}q{w/2}-22 {w} 0-6 26-{w*.2} 30h-{w*.6}q-{w*.18}-6-{w*.2}-30z", "#5fb7dc", F(f"M{x} {y+12}q{w/2}-14 {w} 0v24H{x}z", "#3a8fb8"), L(f"M{x+w*.3} {y+4}h{w*.24}", "#ffffff", 4))
    fall = lambda x, y, w, h: O(f"M{x} {y}q{w/2}-10 {w} 0l6 {h}q-{w/2+6} 10-{w+12} 0z", "#bfe6f5", L(f"M{x+w*.3} {y+8}v{h-18}M{x+w*.68} {y+8}v{h-24}", "#ffffff", 5))
    leaf = lambda x, y, k, r: G(f"translate({x} {y}) rotate({r}) scale({k})", O("M0 0Q-34-60 0-120 34-60 0 0z", "#5f9a3c", F("M0-124q40 60 0 128h40v-128z", "#477a2b"), L("M0-6v-100", "#a9cf74", 3)))
    return card(
        "#d3edda", sun(120, 76, 36), cloud(700, 66, 1.1),
        O("M-10 200Q80 70 210 130 330-10 470 60 600-20 700 110q90-40 180 60v240H-10z", "#6f9f3f",
          F("M470 -40q60 200 20 460h400V-40z", "#4b7a2c")),
        palm(120, 300, 1.05), palm(212, 258, .8, -1), palm(752, 292, 1.05, -1),
        O("M330 120q60-30 190 0l40 90 60 80 40 130H190l50-130 60-80z", "#c9c2b4", F("M470 100h200v320H470q50-150 0-320z", "#9c9484")),
        fall(385, 112, 62, 76), pool(330, 196, 176), rock(300, 188, 54, 34), rock(494, 190, 60, 34),
        fall(420, 222, 66, 56), pool(300, 288, 260), rock(262, 278, 66, 40), rock(548, 276, 70, 46),
        fall(350, 314, 84, 46), pool(150, 366, 560),
        *[leaf(x, y, k, r) for x, y, k, r in ((40, 410, 1.3, -24), (92, 416, 1.1, 14), (150, 420, .9, 42), (800, 412, 1.35, 20), (742, 418, 1.1, -16), (690, 422, .8, -40))],
        flower(196, 372, "#e0452f", 1), flower(676, 366, "#f0577f", .9))


def bakhawan():
    def mangrove(x, y, k=1, dark=False):
        a, b = ("#4b7a2c", "#355c1d") if dark else ("#6f9f3f", "#4b7a2c")
        return G(f"translate({x} {y}) scale({k})",
                 R("M0-60V-20M0-30q-34 6-40 52M0-30q34 6 40 52M0-34q-16 14-16 56M0-34q16 14 16 56", "#8d5528", 5),
                 O("M-66-62q-26-30 8-48 2-34 40-30 24-24 50 0 36-2 36 30 32 18 4 48-70 22-138 0z", a, F("M20-160q50 60 10 110h70v-110z", b), L("M-44-84q8-10 20-8M-8-116q10-10 22-6M18-76q10-8 20-4", "#c5e08e", 4)))
    planks = "".join(L(f"M{430 - (y-236)*1.05:.0f} {y}L{430 + (y-236)*1.05:.0f} {y}", "#8d5528", 3 + (y - 236) / 40) for y in (246, 256, 268, 282, 298, 318, 342, 370, 398))
    post = lambda x, y, k: G(f"translate({x} {y}) scale({k})", R("M0 0v-46", "#c98a3a", 7))
    return card(
        "#fbe3b0", sun(430, 128, 52), cloud(170, 70, 1.1), cloud(690, 60, .9),
        O("M-10 214q220-26 430-8 220-18 450 6v30H-10z", "#7fae3f"),
        O(f"M-10 226h{W+20}v190H-10z", "#5fb7ad", F(f"M-10 310h{W+20}v110H-10z", "#3f9a90"), L("M250 262h50M560 268h60M200 340h70M600 350h80", "#d5f3ef", 5)),
        *[mangrove(x, y, k, d) for x, y, k, d in ((300, 236, .55, True), (560, 236, .55, True), (210, 256, .8, False), (654, 256, .8, False))],
        O("M426 234h8L620 410H240z", "#e2b878", F("M432 234h20l190 180H470z", "#c98a3a", .45), planks),
        T("M418 226L236 372M442 226L624 372", 7),
        *[post(x, y, k) for x, y, k in ((396, 254, .55), (464, 254, .55), (350, 298, .85), (510, 298, .85), (276, 370, 1.35), (584, 370, 1.35))],
        mangrove(88, 330, 1.5), mangrove(778, 330, 1.5))


def notes():
    dot = lambda x, y, c: O(C(x, y, 9), c, w=4)
    snap = lambda x, y, r, c, inner: G(f"translate({x} {y}) rotate({r})", O("M-62-70h124v150h-124z", "#fffdf6"), O("M-50-58h100v96h-100z", c, *inner, w=4), D(L("M-36 60h54", "#8d8577", 5)))
    return card(
        "#f2b84b", O(f"M-10 262h{W+20}v160H-10z", "#a8703c", F(f"M-10 330h{W+20}v90H-10z", "#8d5528"), L("M40 292h180M320 306h120M600 290h200M120 366h240M520 370h260", "#7d4527", 4)),
        G("translate(300 0)", O("M0 120q60-24 130 4 70-28 130-4v196q-60-22-130 6-70-28-130-6z", "#fdf6e4", F("M130 100h140v230H130z", "#efe2c4"),
          L("M26 170q40-12 80 0M26 198q40-12 80 0M26 226q40-12 80 0", "#c9b48a", 5)),
          T("M130 124v196"), T("M160 270q14-60 40-54t36-60", 4), dot(160, 270, "#e0452f"), dot(200, 214, "#2fa7a0"), dot(236, 158, "#9b6fd0")),
        snap(180, 210, -10, "#7cc8e8", [F("M-60 0q50-18 110 0v50H-60z", "#2fa7a0"), F(C(24, -34, 12), "#fdf6e4")]),
        snap(232, 246, 8, "#f9d3cb", [F("M-60 20L-20-30 10 6l16-16 40 40v40H-60z", "#6f9f3f")]),
        G("translate(588 122) scale(.95)", *mug()), flower(130, 356, "#f0577f", 1.1), flower(548, 350, "#e0452f", 1))


CARDS = {"puka": puka, "jawili": jawili, "bakhawan": bakhawan, "notes": notes}

if __name__ == "__main__":
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for name, draw in CARDS.items():
        (out / f"{name}.svg").write_text(draw())
