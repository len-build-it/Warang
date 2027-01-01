"""Traces Gala (tool/maya/source/gala_source.png) into layered vector parts.

Writes lib/features/maya/rig/maya_paths.g.dart, plus a JSON copy of the
same shapes at build/maya/maya_paths.json for previews.
Developer tool only; never shipped with the app.
Requirements: Python 3.10+ and tool/maya/requirements.txt.
Run from the repository root:
    python -I tool/maya/trace_gala.py

How it works:
1. Classify every source pixel to Gala's palette, with a 5x5 majority
   filter for anti-aliased edges, and flood the background from the border.
2. Split colour regions into rig parts with a few region polygons (wing
   roots, chin, camera) and seed points (feet, cap, tail, W, flash).
3. Give each outline pixel to its nearest part; a line shared by two parts
   goes at full width to the part painted in front.
4. Complete hidden areas (body under the head, wings, and feet; the arm
   and tail roots under the body; the camera under the fingers) so parts
   can move without opening holes.
5. Trace each mask with potrace into cubic paths in the 360 x 293 rig
   canvas, the same canvas as assets/maya/body.png.
Eyes other than the traced happy eyes, and all props, are drawn by hand
in drawn_parts.py in Gala's style.
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import cv2
import numpy as np
import potrace
from scipy import ndimage as ndi

SRC = Path(sys.argv[1] if len(sys.argv) > 1 else 'tool/maya/source/gala_source.png')
OUT = Path(sys.argv[2] if len(sys.argv) > 2 else 'lib/features/maya/rig/maya_paths.g.dart')

# Bird bounding box in the source maps onto the 360 x 293 rig canvas,
# the same canvas as assets/maya/body.png.
OX, OY, SCALE = 126.0, 168.0, 360.0 / 1001.0
CANVAS_W, CANVAS_H = 360.0, 293.0

PALETTE = {
    'bg': (0xF1, 0xA3, 0x1A),
    'amber': (0xE0, 0x97, 0x1B),
    'caramel': (0xAB, 0x6E, 0x3A),
    'cream': (0xEE, 0xDA, 0xBF),
    'brown': (0x77, 0x46, 0x2A),
    'cheek': (0x54, 0x36, 0x1F),
    'grey': (0x45, 0x44, 0x41),
    'silver': (0xCE, 0xCD, 0xCC),
    'midgrey': (0x7E, 0x7C, 0x7A),
    'mouth': (0x4B, 0x1C, 0x0B),
    'tongue': (0xDD, 0x64, 0x60),
    'white': (0xFF, 0xFF, 0xFF),
    'black': (0x05, 0x03, 0x02),
}
NAMES = list(PALETTE)
OUTLINE_HEX = 0xFF0A0705
OUTLINE_PX = 22  # source outline width is about 18 to 22 px


def argb(name):
    r, g, b = PALETTE[name]
    return 0xFF000000 | (r << 16) | (g << 8) | b


def disk(r):
    return cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * r + 1, 2 * r + 1))


def dilate(m, r):
    return cv2.dilate(m.astype(np.uint8), disk(r)).astype(bool)


def erode(m, r):
    return cv2.erode(m.astype(np.uint8), disk(r)).astype(bool)


def poly(points, shape):
    m = np.zeros(shape, np.uint8)
    cv2.fillPoly(m, [np.array(points, np.int32)], 1)
    return m.astype(bool)


def ellipse(cx, cy, rx, ry, shape, angle=0):
    m = np.zeros(shape, np.uint8)
    cv2.ellipse(m, (cx, cy), (rx, ry), angle, 0, 360, 1, -1)
    return m.astype(bool)


def components(mask, min_area=0):
    n, lab, st, _ = cv2.connectedComponentsWithStats(mask.astype(np.uint8), 8)
    return [(lab == i, st[i]) for i in range(1, n) if st[i][4] >= min_area]


def comp_at(mask, x, y):
    n, lab = cv2.connectedComponents(mask.astype(np.uint8), connectivity=8)
    i = lab[y, x]
    if i == 0:  # snap to the nearest pixel of the mask within 40 px
        ys, xs = np.nonzero(lab[max(0, y - 40):y + 41, max(0, x - 40):x + 41])
        assert len(xs), (x, y)
        k = np.argmin((xs - min(40, x)) ** 2 + (ys - min(40, y)) ** 2)
        i = lab[max(0, y - 40) + ys[k], max(0, x - 40) + xs[k]]
    return lab == i


def hull(mask):
    pts = cv2.findNonZero(mask.astype(np.uint8))
    h = cv2.convexHull(pts)
    out = np.zeros(mask.shape, np.uint8)
    cv2.fillPoly(out, [h], 1)
    return out.astype(bool)


def main():
    rgb = cv2.imread(str(SRC))[:, :, ::-1].astype(np.int32)
    H, W, _ = rgb.shape
    sh = (H, W)
    pal = np.array([PALETTE[n] for n in NAMES])
    dist = ((rgb[:, :, None, :] - pal[None, None]) ** 2).sum(-1)
    cls = dist.argmin(-1)
    raw_amber = cls == NAMES.index('amber')
    # Majority filter: anti-aliased edge pixels take their neighbours' colour.
    votes = np.stack([cv2.blur((cls == i).astype(np.float32), (5, 5)) for i in range(len(NAMES))])
    cls = votes.argmax(0)
    C = {n: cls == i for i, n in enumerate(NAMES)}

    dark = (rgb.max(-1) < 95) & ~C['cheek'] & ~C['mouth'] & ~C['grey']
    dark |= C['black']
    # Background: amber flood from the border, plus its anti-aliased halo.
    bgish = (C['bg'] | C['amber']) & ~dark
    bg = comp_at(bgish, 2, 2)
    bg = dilate(bg, 2) & ~dark
    ink = ~bg  # everything that is Gala
    black = dark & ink

    # ---- regions in source pixels -------------------------------------
    cam_box = poly([(125, 160), (440, 160), (440, 395), (240, 420), (125, 330)], sh)
    lw_poly = poly([(60, 230), (175, 300), (300, 330), (330, 380), (400, 450),
                    (420, 500), (410, 548), (385, 600), (362, 645), (330, 680),
                    (200, 580), (60, 470)], sh)
    rw_poly = poly([(765, 555), (805, 515), (850, 440), (885, 330), (1180, 180),
                    (1180, 660), (1000, 660), (822, 712)], sh)
    head_poly = poly([(380, 180), (920, 180), (920, 520), (820, 548), (765, 567),
                      (700, 585), (622, 594), (555, 586), (492, 563), (445, 541),
                      (380, 470)], sh)

    flash = comp_at(raw_amber, 214, 260)
    w_letter = comp_at(raw_amber, 540, 660)
    foot_l = comp_at(C['amber'], 305, 810)
    foot_r = comp_at(C['amber'], 672, 900)
    cap = comp_at(C['brown'], 650, 260)
    tail = comp_at(C['brown'], 900, 800)
    beak = comp_at(C['grey'], 600, 400)
    cheek_l = comp_at(C['cheek'], 450, 430)
    cheek_r = comp_at(C['cheek'], 760, 490)
    mouth = (C['mouth'] | C['tongue']) & poly([(560, 420), (670, 420), (670, 540), (560, 540)], sh)

    cam_fill = (C['grey'] | C['silver'] | C['midgrey'] | C['white'] | flash) & cam_box & ~beak
    arm = C['caramel'] & lw_poly
    wing_r = C['caramel'] & rw_poly
    body_car = C['caramel'] & ~lw_poly & ~rw_poly
    cream_head = C['cream'] & head_poly
    belly = (C['cream'] & ~head_poly) | w_letter

    # Small black islands that belong to one part.
    main_black = None
    islands = []
    for m, st in components(black, 30):
        if main_black is None or st[4] > main_black[1][4]:
            if main_black is not None:
                islands.append(main_black)
            main_black = (m, st)
        else:
            islands.append((m, st))
    main_black = main_black[0]
    eyes_black = np.zeros(sh, bool)
    beak_black = np.zeros(sh, bool)
    cam_black = np.zeros(sh, bool)
    for m, st in islands:
        x, y, w, h, a = st
        cx, cy = x + w / 2, y + h / 2
        if cam_box[int(cy), int(cx)]:
            cam_black |= m
        elif 520 < cx < 690 and 360 < cy < 560:
            beak_black |= m
        elif 460 < cx < 780 and 330 < cy < 440:
            eyes_black |= m
        else:
            print('unassigned black island', st, file=sys.stderr)

    # The face keeps everything inside it, so eyes, cheeks, and beak swap freely.
    head_full = cap | cream_head | cheek_l | cheek_r | mouth | beak | eyes_black | beak_black
    # Each outline pixel goes to the nearest part; a line shared by two
    # parts also goes, at full width, to the part painted in front.
    owner_fills = [  # paint order, back to front
        ('tail', tail),
        ('camera', (C['grey'] | C['silver'] | C['midgrey'] | C['white'] | flash) & cam_box & ~beak),
        ('leftWing', arm),
        ('body', body_car | belly),
        ('rightWing', wing_r),
        ('leftFoot', foot_l),
        ('rightFoot', foot_r),
        ('head', head_full),
    ]
    dists = np.stack([ndi.distance_transform_edt(~m) for _, m in owner_fills])
    d_bg = ndi.distance_transform_edt(~(bg & ~dark))
    owner = dists.argmin(0)
    black_of = {}
    for i, (pid, _) in enumerate(owner_fills):
        mine = main_black & (owner == i)
        front = main_black & (owner < i) & (dists[i] <= OUTLINE_PX + 2) & (dists[i] < d_bg)
        black_of[pid] = mine | front
        # A line the front part draws at full width is not drawn again
        # (as a half line) by the part behind it.
        for j in range(i):
            black_of[owner_fills[j][0]] &= ~front

    def own_black(fill, r=OUTLINE_PX):
        for pid, m in owner_fills:
            if m is fill:
                return black_of[pid]
        return dilate(fill, r) & main_black

    # Parts drawn later win the shared outline, which is fine: both draw it.
    parts = {}

    def silhouette(fill, extra_black=None, holes=True, pid=None):
        # Black never reaches a cut edge (where the fill meets another
        # part's fill with no outline): the fill stops 3 px short there,
        # and the colour layer, dilated 2 px, overlaps the neighbour.
        s = erode(fill, 3) | (black_of[pid] if pid else own_black(fill))
        if extra_black is not None:
            s |= extra_black
        s = s & ink
        return ndi.binary_fill_holes(s) if holes else s

    def layers(sil, fills, fill_holes, keep_black=None):
        """Partitions sil into colour layers with no gaps.

        Every non-black pixel of sil takes the nearest colour from fills.
        """
        names = list(fills)
        if not names:
            return []
        dists = []
        for n in names:
            m = fills[n]
            dists.append(ndi.distance_transform_edt(~m) if m.any() else np.full(sh, 1e9))
        nearest = np.argmin(np.stack(dists), 0)
        union = np.zeros(sh, bool)
        for n in names:
            union |= fills[n]
        # Only the part's own outline stays visible; other black (an eye or
        # the mouth line under a filled-in face) is painted over.
        keep = keep_black
        inner = (sil | union) & ~keep
        out = []
        for i, n in enumerate(names):
            m = inner & (nearest == i)
            m = dilate(m, 2) & (ink | sil) & ~keep  # overlap neighbours slightly
            if fill_holes:
                m = ndi.binary_fill_holes(m)
            out.append((n, m))
        out.sort(key=lambda t: -t[1].sum())
        return out

    def part(pid, pivot, sil, fills, fill_holes=True, extra=(), keep_black=None):
        shapes = [(OUTLINE_HEX, sil)]
        keep = black_of.get(pid, main_black)
        if keep_black is not None:
            keep = keep | keep_black
        for n, m in layers(sil, fills, fill_holes, keep):
            shapes.append((argb(n), m))
        shapes.extend(extra)
        parts[pid] = (pivot, shapes)

    # tail: behind the body; extend its root under the body.
    body_vis = body_car | belly
    tail_ext = ellipse(830, 790, 70, 55, sh) & dilate(body_vis, 0)
    tail_sil = silhouette(tail, pid='tail') | tail_ext
    part('tail', (845, 795), tail_sil, {'brown': tail | tail_ext})

    # camera: behind the hand; complete it under the fingers.
    cam_sil = silhouette(cam_fill, cam_black, holes=True, pid='camera')
    cam_ext = hull(cam_sil) & dilate(arm, 3)
    cam_sil |= cam_ext
    cam_fills = {
        'silver': C['silver'] & cam_box,
        'grey': C['grey'] & cam_box & ~beak,
        'midgrey': C['midgrey'] & cam_box,
        'white': comp_at(C['white'], 341, 294),
        'amber': flash,
    }
    part('camera', (215, 345), cam_sil, cam_fills, fill_holes=False, keep_black=cam_black)

    # left wing (holding the camera): behind the body; extend the shoulder.
    head_fill = head_full
    head_sil0 = silhouette(head_fill, pid='head')
    # The shoulder continues under the body and under the head's left side.
    lw_ext = (ellipse(440, 560, 70, 60, sh) & body_vis) | (ellipse(455, 505, 75, 60, sh) & head_sil0)
    lw_sil = silhouette(arm, holes=False, pid='leftWing') | lw_ext
    part('leftWing', (420, 555), lw_sil, {'caramel': arm | lw_ext})

    # body: complete it under the head and the right wing.
    wing_sil0 = silhouette(wing_r, pid='rightWing')
    body_ell = ellipse(630, 690, 285, 265, sh)
    body_sil = silhouette(body_car | belly, pid='body')
    feet_sil0 = silhouette(foot_l, pid='leftFoot') | silhouette(foot_r, pid='rightFoot')
    cover = head_sil0 | wing_sil0 | feet_sil0
    body_sil |= (body_ell & (head_sil0 | wing_sil0)) | (hull(body_sil) & feet_sil0)
    body_sil = ndi.binary_fill_holes(erode(dilate(body_sil, 8), 8) & (body_sil | ~bg))
    body_car_ext = body_car | (erode(body_sil, OUTLINE_PX) & cover)
    part('body', (632, 712), body_sil, {'caramel': body_car_ext | belly})

    # belly: the cream bib, continued under the head.
    belly_ext = ellipse(565, 600, 175, 140, sh) & head_sil0 & erode(body_sil, OUTLINE_PX)
    belly_all = belly | belly_ext
    parts['belly'] = ((545, 720), [(argb('cream'), ndi.binary_fill_holes(dilate(belly_all, 1) & body_sil))])
    parts['bellyW'] = ((540, 660), [(argb('amber'), dilate(w_letter, 1))])

    # right wing: in front; caramel reaches past its root with no outline.
    rw_root = ellipse(800, 640, 60, 70, sh, 20) & body_car
    part('rightWing', (800, 640), wing_sil0, {'caramel': wing_r},
         extra=[(argb('caramel'), rw_root & ~black)])

    # feet
    part('leftFoot', (345, 765), silhouette(foot_l, pid='leftFoot'), {'amber': foot_l})
    part('rightFoot', (655, 840), silhouette(foot_r, pid='rightFoot'), {'amber': foot_r})

    # head: cap and face, holes filled so eyes, cheeks, and beak can swap.
    part('head', (615, 575), head_sil0, {'brown': cap, 'cream': cream_head})

    parts['cheeks'] = ((610, 450), [(argb('cheek'), dilate(cheek_l | cheek_r, 1))])
    parts['eyesHappy'] = ((610, 375), [(OUTLINE_HEX, eyes_black)])

    beak_sil = ndi.binary_fill_holes(beak | (dilate(beak, OUTLINE_PX) & beak_black))
    mouth_sil = ndi.binary_fill_holes(mouth | (dilate(mouth, OUTLINE_PX) & beak_black)) | beak_sil
    tongue = C['tongue'] & mouth_sil
    parts['beakOpen'] = ((605, 410), [
        (OUTLINE_HEX, mouth_sil),
        (argb('mouth'), dilate(C['mouth'] & mouth_sil, 1) & ~beak_black),
        (argb('tongue'), dilate(tongue, 1) & ~beak_black),
        (OUTLINE_HEX, beak_sil),
        (argb('grey'), dilate(beak, 1) & beak_sil),
    ])
    parts['beakClosed'] = ((605, 410), [
        (OUTLINE_HEX, beak_sil),
        (argb('grey'), dilate(beak, 1) & beak_sil),
    ])

    write(parts, eyes_black)


# ---- potrace and Dart output -------------------------------------------

def to_canvas(x, y):
    return ((x - OX) * SCALE, (y - OY) * SCALE)


def trace(mask):
    bm = potrace.Bitmap(~mask.astype(bool))  # potracer traces falsy pixels
    plist = bm.trace(turdsize=16, alphamax=1.0, opticurve=True, opttolerance=0.6)
    cmds = []
    for curve in plist:
        sx, sy = to_canvas(curve.start_point.x, curve.start_point.y)
        cmds.append(('M', sx, sy))
        for seg in curve.segments:
            if seg.is_corner:
                cx, cy = to_canvas(seg.c.x, seg.c.y)
                ex, ey = to_canvas(seg.end_point.x, seg.end_point.y)
                cmds.append(('L', cx, cy))
                cmds.append(('L', ex, ey))
            else:
                a = to_canvas(seg.c1.x, seg.c1.y)
                b = to_canvas(seg.c2.x, seg.c2.y)
                e = to_canvas(seg.end_point.x, seg.end_point.y)
                cmds.append(('C', *a, *b, *e))
        cmds.append(('Z',))
    return cmds


def f(v):
    s = f'{v:.1f}'.rstrip('0').rstrip('.')
    return '0' if s in ('-0', '') else s


def dart_cmd(c):
    op = c[0]
    if op == 'M':
        return f'MayaPathCmd.moveTo({f(c[1])}, {f(c[2])})'
    if op == 'L':
        return f'MayaPathCmd.lineTo({f(c[1])}, {f(c[2])})'
    if op == 'C':
        return 'MayaPathCmd.cubicTo(' + ', '.join(f(v) for v in c[1:]) + ')'
    if op == 'Q':
        return 'MayaPathCmd.quadTo(' + ', '.join(f(v) for v in c[1:]) + ')'
    if op == 'O':
        return 'MayaPathCmd.oval(' + ', '.join(f(v) for v in c[1:]) + ')'
    if op == 'R':
        return 'MayaPathCmd.rrect(' + ', '.join(f(v) for v in c[1:]) + ')'
    return 'MayaPathCmd.close()'


ORDER = ['tail', 'camera', 'leftWing', 'wingRaised', 'body', 'belly', 'bellyW', 'rightWing',
         'leftFoot', 'rightFoot', 'head', 'cheeks', 'eyesHappy', 'eyesOpen',
         'eyesClosed', 'eyesSwirl', 'beakOpen', 'beakClosed', 'propBag',
         'propPostcard', 'propBinoculars',
         'propBinocularsHeld', 'propNightcap', 'propPartyHat']


def write(parts, eyes_black):
    from drawn_parts import drawn_parts  # eyes and props drawn in Gala's style
    specs = {}
    for pid, (pivot, shapes) in parts.items():
        out = []
        for hexv, m in shapes:
            cmds = trace(m)
            if cmds:
                out.append({'fill': hexv, 'stroke': None, 'width': 0, 'cmds': cmds})
        specs[pid] = (to_canvas(*pivot), out)
    specs.update(drawn_parts(eyes_black_center=to_canvas(610, 375)))
    missing = [p for p in ORDER if p not in specs]
    assert not missing, missing
    lines = [HEADER.format(src=SRC.as_posix())]
    lines.append('/// Every articulated body part, expression, and prop of Gala, in paint order.')
    lines.append('enum MayaPartId {')
    lines += [f'  {p},' for p in ORDER]
    lines.append('}')
    lines.append(CLASSES)
    lines.append('/// All traced Gala parts keyed by [MayaPartId].')
    lines.append('const Map<MayaPartId, MayaPartSpec> mayaPartSpecs = {')
    for pid in ORDER:
        (px, py), shapes = specs[pid]
        lines.append(f'  MayaPartId.{pid}: MayaPartSpec(')
        lines.append(f'    id: MayaPartId.{pid},')
        lines.append(f'    pivot: Offset({f(px)}, {f(py)}),')
        lines.append('    shapes: [')
        for s in shapes:
            lines.append('      MayaShapeSpec(')
            if s['fill'] is not None:
                lines.append(f"        fillHex: 0x{s['fill']:08X},")
            if s['stroke'] is not None:
                lines.append(f"        strokeHex: 0x{s['stroke']:08X},")
                lines.append(f"        strokeWidth: {f(s['width'])},")
            joined = ', '.join(dart_cmd(c) for c in s['cmds'])
            inline = f'        commands: [{joined}],'
            if len(inline) <= 80:
                lines.append(inline)  # the layout dart format picks
            else:
                lines.append('        commands: [')
                lines += [f'          {dart_cmd(c)},' for c in s['cmds']]
                lines.append('        ],')
            lines.append('      ),')
        lines.append('    ],')
        lines.append('  ),')
    lines.append('};')
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text('\n'.join(lines) + '\n', encoding='utf-8', newline='\n')
    print(f'Generated {OUT} ({OUT.stat().st_size} bytes, {len(ORDER)} parts).')
    preview = Path('build/maya/maya_paths.json')
    preview.parent.mkdir(parents=True, exist_ok=True)
    preview.write_text(json.dumps(
        {p: {'pivot': specs[p][0], 'shapes': specs[p][1]} for p in ORDER}))


HEADER = '''// GENERATED CODE - DO NOT MODIFY BY HAND
// Generated by: python -I tool/maya/trace_gala.py
// Source: {src}

import 'dart:ui';

/// Reference canvas dimensions of the traced Gala vector rig.
abstract final class MayaArtCanvas {{
  static const double width = 360.0;
  static const double height = 293.0;
}}
'''

CLASSES = '''
/// One path drawing instruction in [MayaArtCanvas] coordinates.
class MayaPathCmd {
  const MayaPathCmd._(
    this.op, [
    this.a = 0,
    this.b = 0,
    this.c = 0,
    this.d = 0,
    this.e = 0,
    this.f = 0,
  ]);
  const MayaPathCmd.moveTo(double x, double y) : this._(0, x, y);
  const MayaPathCmd.lineTo(double x, double y) : this._(1, x, y);
  const MayaPathCmd.cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) : this._(2, x1, y1, x2, y2, x3, y3);
  const MayaPathCmd.quadTo(double x1, double y1, double x2, double y2)
    : this._(3, x1, y1, x2, y2);
  const MayaPathCmd.oval(double cx, double cy, double rx, double ry)
    : this._(4, cx, cy, rx, ry);
  const MayaPathCmd.rrect(
    double left,
    double top,
    double width,
    double height,
    double radius,
  ) : this._(5, left, top, width, height, radius);
  const MayaPathCmd.close() : this._(6);

  final int op;
  final double a, b, c, d, e, f;
}

/// One styled vector shape inside a [MayaPartSpec].
class MayaShapeSpec {
  const MayaShapeSpec({
    required this.commands,
    this.fillHex,
    this.strokeHex,
    this.strokeWidth = 6.0,
  });

  final List<MayaPathCmd> commands;
  final int? fillHex;
  final int? strokeHex;
  final double strokeWidth;
}

/// Traced part geometry and pivot point in [MayaArtCanvas] space.
class MayaPartSpec {
  const MayaPartSpec({
    required this.id,
    required this.pivot,
    required this.shapes,
  });

  final MayaPartId id;
  final Offset pivot;
  final List<MayaShapeSpec> shapes;
}

/// Builds a Flutter [Path] from [commands].
///
/// Traced shapes keep their holes as separate contours, so the path uses
/// the even-odd rule.
Path buildMayaPath(List<MayaPathCmd> commands) {
  final path = Path()..fillType = PathFillType.evenOdd;
  for (final cmd in commands) {
    switch (cmd.op) {
      case 0:
        path.moveTo(cmd.a, cmd.b);
      case 1:
        path.lineTo(cmd.a, cmd.b);
      case 2:
        path.cubicTo(cmd.a, cmd.b, cmd.c, cmd.d, cmd.e, cmd.f);
      case 3:
        path.quadraticBezierTo(cmd.a, cmd.b, cmd.c, cmd.d);
      case 4:
        path.addOval(
          Rect.fromCenter(
            center: Offset(cmd.a, cmd.b),
            width: cmd.c * 2,
            height: cmd.d * 2,
          ),
        );
      case 5:
        path.addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(cmd.a, cmd.b, cmd.c, cmd.d),
            Radius.circular(cmd.e),
          ),
        );
      case 6:
        path.close();
    }
  }
  return path;
}
'''

if __name__ == '__main__':
    main()
