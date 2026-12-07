#!/usr/bin/env python3
"""Draws the BattlePlan mark, Bubble Tank (SPEC §7.1), in every form it ships.

Bubble Tank is a team chat as a tank: a coral chat bubble, typing its three
dots, as the tank's body, its tail out behind, riding a track whose four
wheels are an orange basketball, a soccer ball, a volleyball and a baseball,
its straight, square-ended gun out of the bubble's shoulder, pointing up and
to the right, every part in a thick ink edge on a hard ink shadow, on Candy
Pop's royal blue tile under a dot grid (the owner's pick, 2026-12-07, option
44 of the third round of icon options: "make 44 the new icon on the site,
favorites, ios app store, and google play store app icons."; of the round's
first bubble tanks he had asked "can you make the cannon barrel straighter and
less bubbly? can you add variants that have 4 "wheels" instead of 3?"). No
letters: the bubble says chat, the tank says battle, and the four balls say
every sport. It follows BP Tank (option 26 of the second round, #172), the
same track and balls under a coral B and P, and All Sports (#119, #121).

Run from anywhere; it writes, all on the 1024 grid:

  assets/brand/icon.svg        the app icon: the tank on its square tile
  assets/brand/maskable.svg    the web app's maskable icon: the tank smaller,
                               inside the 80% circle any mask keeps
  assets/brand/foreground.svg  Android's adaptive icon foreground, no tile
                               (the icon tool insets it 16%)
  assets/brand/background.svg  Android's adaptive icon background: the tile
                               alone, drawn at two thirds, since Android
                               shows the middle two thirds of this layer
  assets/brand/monochrome.svg  Android's themed icon: the tank as one shape
  assets/brand/mark.svg        the splash screens' mark, no tile, inside the
                               circle Android 12 keeps
  website/logo.svg             the logo: the tank on no tile, see-through
                               around it, as wide as its square (the
                               website's header mark, the Play feature
                               graphic's and the link preview's)
  website/wordmark.svg         the name beside or under the logo: "BattlePlan"
                               in Lilita One's bubbly letters, white on a
                               navy drop, as Candy Pop's header titles were
  website/favicon.svg          the tank on the rounded tile: the web app's
                               and the website's 32 px favicon PNGs
  website/favicon-small.svg    the browser-tab icon, simplified for 16 px:
  web/favicon-small.svg        the bubble and its dots, the gun, the track and
                               the balls as plain discs, with heavy edges and
                               no shadow or tile
  web/index.html               the web app's loading mark, inline: the logo
                               and the name under it
  lib/core/widgets/brand_mark.dart  BrandMark and BrandWordmark, the logo and
                               the name painted in Flutter from the same
                               shapes (the sign-in screen's)

Only what has to be an app icon sits on the tile, and everything else is
see-through (the owner, of BP Tank: "transparent where possible but royal blue
background where not possible"): Apple refuses an app icon with any
transparency, and Android draws every icon on a background layer, so the iOS
and Android icons, the web app's icons and the PNG favicons are on the royal
blue tile; the website's logo, its landing page, the sign-in, splash and
loading screens are not. On the tile the track is black. Off it, the track is
Army green (OFF_TILE): the logo is mostly seen on black pages (the website's
header, the splash and loading screens, the sign-in screen in Black), where a
black track in a black edge would not be seen at all, and the owner didn't
want a thin light outline round the mark to show it.

tools/brand_icons.sh then renders the SVGs and makes every icon and splash
size from them. Only the standard library is needed: the tank is plain shapes,
and the name is Lilita One's outlines, copied in below.
"""
import math
import pathlib
import re
import shutil
import subprocess

ROOT = pathlib.Path(__file__).resolve().parent.parent

# ---- colors: the app's ink, coral and cream on Candy Pop's royal blue, and the four balls' own ----
INK = '#0B0B0A'          # every edge, and the hard shadow under the tank
WHITE = '#FFFFFF'        # the themed icon's one color, and the name's letters
ROYAL = '#1748D4'        # the tile: Candy Pop's royal blue (#172; Army green #4A5327 for All Sports)
GLOW = '#4A7BFF'         # a lighter blue behind the tank, GLOW_ALPHA at the tile's
GLOW_ALPHA = 0.70        # centre and gone by GLOW_R of its width
GLOW_R = 0.66
DOT = '#0B1640'          # the tile's dot grid, Candy Pop's navy, at DOT_ALPHA
DOT_ALPHA = 0.25
BUBBLE = ('#FF9480', '#F2644C')            # the chat bubble, from its top to its tail's tip: the app's coral (#FF7F66) between them
TYPING = ('#FFFFFF', '#EFE3C4')            # the three typing dots, each from top to foot: white into Army green's cream
BARREL = ('#FF9480', '#E9573F')            # the gun's barrel, across it
MUZZLE = '#F2644C'
TRACK = '#161612'                          # on the tile: the track
OFF_TILE = dict(track='#4A5327')           # off the tile: the track in Army green
# Each ball: its face, its shade, its markings. The basketball is a basketball's own orange (the
# owner's ask for BP Tank: "make the basketball orange"; All Sports had it yellow).
BASKETBALL = ('#FF9A3C', '#D9661A', '#2A1606')
SOCCER = ('#FFFFFF', '#D9DCE0', '#17181B')
BASEBALL = ('#FFF8EA', '#E6DAC0', '#D92B2B')
VOLLEYBALL = ('#FFFFFF', '#D6DCEA', '#1748D4')   # white panels, royal blue seams
NAVY = '#0B1640'         # the name's hard drop, and its edge on a light page

# ---- the name: Lilita One's letters for "BattlePlan" (SIL Open Font License 1.1, Juan Montoreano), ----
# the bubbly title font of the Candy Pop scheme's header before Boot Camp Mix (#85): font units, 1000 per
# em, y down from the baseline, each with its advance (Lilita One has no kerning between these letters).
LILITA = {
    'B': (594, 'M541 -519Q541 -415 451 -361Q500 -343 533 -299Q566 -255 566 -174Q566 -94 506 -47Q447 0 336 0L100 0Q83 0 72 -12Q61 -23 61 -42L61 -682Q61 -693 64 -696Q68 -700 79 -700L307 -700Q541 -700 541 -519ZM253 -538L253 -407L258 -407Q354 -407 354 -471Q354 -506 336 -522Q317 -538 274 -538ZM253 -289L253 -159L271 -159Q314 -159 334 -175Q354 -191 354 -226Q354 -261 336 -275Q317 -289 274 -289Z'),
    'a': (517, 'M108 -363Q80 -413 80 -444Q80 -476 97 -485Q154 -510 254 -510Q353 -510 394 -464Q435 -417 435 -326L435 -168L469 -168Q486 -168 496 -148Q505 -128 505 -93Q505 -58 488 -24Q470 10 440 10Q386 10 353 -19Q338 -31 330 -48Q284 10 187 10Q114 10 64 -42Q14 -94 14 -165Q14 -328 209 -328L264 -328L264 -338Q264 -364 256 -372Q247 -379 216 -379Q178 -379 108 -363ZM188 -179Q188 -157 200 -146Q212 -134 230 -134Q249 -134 264 -149L264 -226L236 -226Q188 -226 188 -179Z'),
    't': (368, 'M275 -6Q275 6 191 6Q91 2 91 -7L91 -361L40 -361Q20 -361 20 -430Q20 -448 24 -474Q27 -500 38 -500L91 -500L91 -588Q91 -608 176 -608Q260 -608 260 -592L260 -528L261 -500L346 -500Q363 -500 363 -430Q363 -360 346 -360L275 -360Z'),
    'l': (272, 'M227 -8Q227 1 125 1Q45 0 45 -7L45 -688Q45 -703 142 -703Q227 -700 227 -693Z'),
    'e': (486, 'M423 -27Q360 10 261 10Q162 10 94 -58Q26 -125 26 -244Q26 -364 92 -437Q157 -510 257 -510Q357 -510 412 -459Q466 -408 466 -335Q466 -173 280 -173L211 -173Q211 -143 228 -132Q244 -120 276 -120Q346 -120 409 -152Q410 -153 418 -138Q442 -95 442 -66Q442 -36 423 -27ZM298 -316Q298 -358 257 -358Q238 -358 224 -346Q211 -335 211 -313L211 -282L265 -282Q298 -282 298 -316Z'),
    'p': (555, 'M260 182Q260 189 174 189Q89 189 89 182L89 -333L55 -333Q31 -333 22 -377Q19 -391 19 -413Q19 -435 33 -465Q53 -509 97 -509Q126 -509 150 -496Q175 -482 184 -470Q194 -459 194 -457Q261 -509 339 -509Q417 -509 473 -448Q529 -388 529 -262Q529 -135 473 -66Q417 4 331 4Q292 4 260 0ZM301 -334Q284 -334 268 -323L268 -146Q285 -144 296 -144Q306 -144 312 -144Q353 -148 353 -249Q353 -334 301 -334Z'),
    'P': (570, 'M137 2Q46 2 46 -18L46 -666Q46 -700 77 -700L253 -700Q401 -700 466 -639Q532 -578 532 -462Q532 -366 470 -286Q439 -246 379 -222Q319 -198 239 -198L239 -19Q239 -7 202 -2Q164 2 137 2ZM239 -526L239 -368L252 -368Q287 -368 311 -390Q335 -412 335 -452Q335 -492 318 -509Q302 -526 260 -526Z'),
    'n': (551, 'M254 -6Q254 1 182 1Q82 -2 82 -10L82 -334L56 -334Q30 -334 22 -378Q20 -391 20 -404Q20 -435 32 -466Q50 -510 88 -510Q126 -510 156 -492Q186 -474 196 -456Q259 -510 346 -510Q433 -510 472 -463Q511 -416 511 -309L511 -9Q511 3 426 3Q340 3 340 -9L340 -298Q340 -348 305 -348Q295 -348 277 -340Q259 -331 254 -327Z'),
}
WORD = 'BattlePlan'
WORD_DROP = 70     # the hard drop straight down, 0.07 em, as Candy Pop's header titles had it
WORD_EDGE = 90     # the navy edge (stroke width) the name takes on a light page


def _tokens(d):
    out, num = [], ''
    for ch in d:
        if ch.isalpha():
            if num: out.append(float(num)); num = ''
            out.append(ch)
        elif ch in ' ,':
            if num: out.append(float(num)); num = ''
        elif ch == '-' and num:
            out.append(float(num)); num = ch
        else:
            num += ch
    if num: out.append(float(num))
    return out


def _num(v):
    """A short number for path data: one decimal at most."""
    out = ('%.1f' % v).rstrip('0').rstrip('.')
    return '0' if out in ('-0', '') else out


def _arc(cx, cy, r, a0, a1, steps=4):
    """A circle's arc from a0 to a1 degrees (clockwise on the page) as Q curves, `steps` of them: each
    one's control point is where the tangents at its ends meet. (The painter draws only M, L, Q and Z,
    and four curves to a quarter turn are within a hundredth of a pixel of the circle.)"""
    d, da = '', (a1 - a0) / steps
    for i in range(steps):
        mid = math.radians(a0 + da * (i + .5)); end = math.radians(a0 + da * (i + 1))
        rc = r / math.cos(math.radians(da) / 2)
        d += 'Q%s %s %s %s' % (_num(cx + rc * math.cos(mid)), _num(cy + rc * math.sin(mid)),
                               _num(cx + r * math.cos(end)), _num(cy + r * math.sin(end)))
    return d


def bubble_path(x0, y0, x1, y1, r, tail):
    """A chat bubble as an absolute M/L/Q/Z path: a box with round corners and, on its bottom edge, a
    tail from `tail`'s first x to its second, down to its tip (the last two numbers)."""
    ta, tb, tx, ty = tail
    return ('M%s %sL%s %s' % (_num(x0 + r), _num(y0), _num(x1 - r), _num(y0)) + _arc(x1 - r, y0 + r, r, -90, 0)
            + 'L%s %s' % (_num(x1), _num(y1 - r)) + _arc(x1 - r, y1 - r, r, 0, 90)
            + 'L%s %sL%s %sL%s %sL%s %s' % tuple(_num(v) for v in (tb, y1, tx, ty, ta, y1, x0 + r, y1))
            + _arc(x0 + r, y1 - r, r, 90, 180) + 'L%s %s' % (_num(x0), _num(y0 + r))
            + _arc(x0 + r, y0 + r, r, 180, 270) + 'Z')


# ---- a tiny display list, so the SVGs and the Dart painter draw the same thing ----
# Shapes: ('rrect', x, y, w, h, r) · ('circle', cx, cy, r) · ('path', d)
# Ops:    ('draw', shape, fill, stroke, width, alpha): the fill, then the stroke over it, centred on
#             the shape's edge with round joins and ends; fill is a color or ('blend', x1, y1, x2, y2,
#             from, to), a color running into another between two points
#         ('push', transforms) · ('pop',): a group; a clip inside one ends with it
#         ('clip', shape) · ('glow', cx, cy, r, color, alpha) and ('dots', step, r, color, alpha),
#             the tile's soft light and its dot grid (SVG only)
# Transforms: ('t', dx, dy) · ('r', degrees, cx, cy) · ('s', k, cx, cy)

def draw(shape, fill=None, stroke=None, width=0, alpha=1.0):
    return ('draw', shape, fill, stroke, width, alpha)


def edged(shape, fill, edge, ink=INK):
    """A part of the tank: its face inside an ink edge `edge` wide all round it."""
    return [draw(shape, ink, ink, 2 * edge), draw(shape, fill)]


# ---- the tank, in the art's own grid: option 44 as the owner picked it, before ART_PLACE fits it to the tile ----
BUBBLE_BOX = (150, 190, 770, 596)         # the chat bubble's box
BUBBLE_R = 150                            # its corners
BUBBLE_TAIL = (230, 400, 122, 786)        # its tail, out behind: from 230 to 400 along the bubble's foot, down to (122, 786)
DOTS = ((304, 390), (460, 390), (616, 390))   # the three typing dots
DOT_R = 50
DOT_EDGE = 14                             # their ink edge, thinner than the tank's
TRACK_BOX = ('rrect', 228, 614, 728, 236, 118)   # the track: a long pill, in front of the tail
GUN_AT = [('t', 640, 310), ('r', -24, 0, 0)]     # the gun's own frame: out of the bubble's shoulder, 24 degrees up
# Straight and square-ended (the owner, of the first bubble tanks' round-ended gun: "can you make the
# cannon barrel straighter and less bubbly?"): a flat-sided barrel and a square muzzle block.
BARREL_BOX = ('rrect', 0, -30, 268, 60, 7)
MUZZLE_BOX = ('rrect', 246, -49, 72, 98, 9)
WHEELS = ((346, 732), (510, 732), (674, 732), (838, 732))   # where the four balls sit in the track
WHEEL_R = 66
EDGE = 22                                 # the ink edge round every part
SHADOW = (24, 24)                         # the hard shadow, down and to the right
# The art is drawn at the tile's own scale, a little right of the middle (the gun reaches further than
# the tail): this point of the art's grid goes to the tile's middle, where option 44 had it.
ART_PLACE = (1.0, (520.0, 512.0))

# What the art covers on the tile, shadow and all (measured from a render), and the smallest circle
# round it: the icons that are cropped to a circle place the art by these.
ART_BOX = (92, 116, 994, 896)
ART_CIRCLE = (546.0, 507.5, 536.0)


def _bubble():
    return ('path', bubble_path(*BUBBLE_BOX, BUBBLE_R, BUBBLE_TAIL))


def _dots():
    return [('circle', x, y, DOT_R) for x, y in DOTS]


def _polar(x, y, r, degrees):
    a = math.radians(degrees)
    return (x + r * math.cos(a), y + r * math.sin(a))


def _line(*pts):
    return 'M' + 'L'.join('%s %s' % (_num(px), _num(py)) for px, py in pts)


def ball(x, y, r, colors, turn, marks, edge=12):
    """A ball as a wheel: an ink disc, then, clipped to the ball, its shade, its face a little up and
    to the left of that (so the shade is a crescent at the lower right), and its markings, turned."""
    face, shade, _ = colors
    return ([draw(('circle', x, y, r), INK, INK, edge), ('push', []), ('clip', ('rrect', x - r, y - r, 2 * r, 2 * r, r)),
             draw(('circle', x, y, r), shade), draw(('circle', round(x - r * .09, 1), round(y - r * .10, 1), r), face),
             ('push', [('r', turn, x, y)])] + marks + [('pop',), ('pop',)])


def basketball(x, y, r, turn):
    """A basketball: the two lines across it and the two curved ones either side."""
    col = BASKETBALL[2]
    lines = (_line((x, y - r), (x, y + r)) + _line((x - r, y), (x + r, y))
             + 'M%s %sQ%s %s %s %s' % tuple(_num(v) for v in (x - .66 * r, y - .8 * r, x - .2 * r, y, x - .66 * r, y + .8 * r))
             + 'M%s %sQ%s %s %s %s' % tuple(_num(v) for v in (x + .66 * r, y - .8 * r, x + .2 * r, y, x + .66 * r, y + .8 * r)))
    return ball(x, y, r, BASKETBALL, turn, [draw(('path', lines), None, col, 7)])


def soccer_ball(x, y, r, turn):
    """A soccer ball: a dark pentagon in the middle, a seam out from each of its corners to a dark
    patch at the edge, and a seam from each patch to the next."""
    col = SOCCER[2]
    patches = _line(*[_polar(x, y, .37 * r, -90 + 72 * i) for i in range(5)]) + 'Z'
    seams = ''
    for i in range(5):
        a = -90 + 72 * i
        patches += _line(_polar(x, y, .74 * r, a), _polar(x, y, .88 * r, a + 20), _polar(x, y, 1.25 * r, a + 22),
                         _polar(x, y, 1.25 * r, a - 22), _polar(x, y, .88 * r, a - 20)) + 'Z'
        seams += _line(_polar(x, y, .37 * r, a), _polar(x, y, .74 * r, a))
        seams += _line(_polar(x, y, .88 * r, a + 20), _polar(x, y, .88 * r, a + 52))
    return ball(x, y, r, SOCCER, turn, [draw(('path', patches), col), draw(('path', seams), None, col, 6)])


def _seam(cx, cy, r, side, bulge=.48, ang=38, reach=.82, count=7, lean=38):
    """One seam of a baseball seen face on: an arc near the right (side 1) or left (side -1) edge,
    bowed toward the middle, and the V stitches across it. Returns (the arc, the stitches) as paths."""
    a = math.radians(ang)
    ex, ey, mx = r * math.cos(a), r * math.sin(a), r * bulge
    c = (r * r - mx * mx) / (2 * (ex - mx))          # the seam's own circle: centre (c, 0), radius rs
    rs = c - mx
    a0 = math.atan2(ey, c - ex)
    tick, gap = r * .17, r * .03

    def pt(t):
        th = math.pi + t * a0
        return c + rs * math.cos(th), rs * math.sin(th), th
    arc = _line(*[(cx + side * pt(-1 + 2 * i / 40)[0], cy + pt(-1 + 2 * i / 40)[1]) for i in range(41)])
    stitches = ''
    for i in range(count):
        x, y, th = pt(-reach + 2 * reach * i / (count - 1))
        tx, ty, nx, ny = -math.sin(th), math.cos(th), math.cos(th), math.sin(th)
        for s in (1, -1):
            lean_r = math.radians(lean)
            x1, y1 = x + nx * gap * s, y + ny * gap * s
            x2 = x1 + (nx * s * math.cos(lean_r) - tx * math.sin(lean_r)) * tick
            y2 = y1 + (ny * s * math.cos(lean_r) - ty * math.sin(lean_r)) * tick
            stitches += _line((cx + side * x1, cy + y1), (cx + side * x2, cy + y2))
    return arc, stitches


def baseball(x, y, r, turn):
    """A baseball: its two seams, each with its red stitches."""
    col = BASEBALL[2]
    (arc1, stitches1), (arc2, stitches2) = _seam(x, y, r, 1), _seam(x, y, r, -1)
    return ball(x, y, r, BASEBALL, turn, [draw(('path', arc1 + arc2), None, col, 7), draw(('path', stitches1 + stitches2), None, col, 9)])


def volleyball(x, y, r, turn):
    """A volleyball: three seams curling out from the middle, each with a shorter one beside it."""
    col, d = VOLLEYBALL[2], ''
    for i in range(3):
        a = math.radians(turn + 120 * i)
        ca, sa = math.cos(a), math.sin(a)
        p = lambda u, v: (x + (u * ca - v * sa) * r, y + (u * sa + v * ca) * r)
        for (u0, v0), (u1, v1), (u2, v2) in (((0, 0), (.55, .35), (1.05, .1)), ((.3, .55), (.75, .55), (.85, .75))):
            d += 'M%s %sQ%s %s %s %s' % tuple(_num(c) for c in p(u0, v0) + p(u1, v1) + p(u2, v2))
    return ball(x, y, r, VOLLEYBALL, turn, [draw(('path', d), None, col, 8)])


def wheels(plain=False):
    """The tank's four wheels, one for each of four sports: a basketball, a soccer ball, a volleyball
    and a baseball. `plain` draws them for 16 px: just each ball's face in a heavy ink edge."""
    (x1, y1), (x2, y2), (x3, y3), (x4, y4) = WHEELS
    if plain:
        return [op for (x, y), colors in zip(WHEELS, (BASKETBALL, SOCCER, VOLLEYBALL, BASEBALL))
                for op in [draw(('circle', x, y, WHEEL_R), colors[0], INK, 22)]]
    return (basketball(x1, y1, WHEEL_R, -24) + soccer_ball(x2, y2, WHEEL_R, 14)
            + volleyball(x3, y3, WHEEL_R, 10) + baseball(x4, y4, WHEEL_R, 64))


def tank(edge=EDGE, plain=False, track=TRACK):
    """The tank itself: the gun behind, the bubble and its dots, the track over the bubble's foot and
    its tail, and the wheels. `plain` leaves out what a 16 px drawing can't show: the dots' edges and
    the balls' markings."""
    ops = [('push', GUN_AT)]
    ops += edged(BARREL_BOX, ('blend', 0, -30, 0, 30) + BARREL, edge)
    ops += edged(MUZZLE_BOX, MUZZLE, edge) + [('pop',)]
    ops += edged(_bubble(), ('blend', 0, BUBBLE_BOX[1], 0, BUBBLE_TAIL[3]) + BUBBLE, edge)
    for dot in _dots():
        face = ('blend', 0, dot[2] - DOT_R, 0, dot[2] + DOT_R) + TYPING
        ops += [draw(('circle', dot[1], dot[2], DOT_R + 8), TYPING[0])] if plain else edged(dot, face, DOT_EDGE)
    ops += edged(TRACK_BOX, track, edge)
    return ops + wheels(plain)


def under(color, reach, shift=(0, 0)):
    """The tank's whole outline in one color, `reach` out from every part: shifted, its hard shadow."""
    return [('push', [('t',) + tuple(shift)]), draw(_bubble(), color, color, 2 * reach),
            draw(TRACK_BOX, color, color, 2 * reach),
            ('push', GUN_AT), draw(BARREL_BOX, color, color, 2 * reach), draw(MUZZLE_BOX, color, color, 2 * reach),
            ('pop',), ('pop',)]


def art(**kw):
    """Bubble Tank as it's seen everywhere: the tank in its thick ink edge, on its hard ink shadow,
    fitted to the tile."""
    k, centre = ART_PLACE
    return placed(under(INK, EDGE, SHADOW) + tank(**kw), k, centre)


def placed(ops, k, centre, to=(512, 512)):
    """The ops scaled by k about `centre`, a point in the art's grid, with that point moved to `to`."""
    return [('push', [('t', to[0] - centre[0], to[1] - centre[1]), ('s', k, centre[0], centre[1])])] + ops + [('pop',)]


def in_circle(ops, r):
    """The art made to fit a circle of radius r about the middle of the 1024 square."""
    return placed(ops, round(r / ART_CIRCLE[2], 4), ART_CIRCLE[:2])


def tile(rounded=False, box=(0, 0, 1024, 1024)):
    """The tile: royal blue, a lighter blue in the middle, and the dot grid over both."""
    x0, y0, x1, y1 = box
    shape = ('rrect', x0, y0, x1 - x0, y1 - y0, 224 if rounded else 0)
    return [('clip', shape), draw(shape, ROYAL), ('glow', 512, 512, round(GLOW_R * 1024, 1), GLOW, GLOW_ALPHA),
            ('dots', 64, 8, DOT, DOT_ALPHA, box)]


def background():
    """Android's adaptive icon background. Android shows only the middle two thirds of this layer
    (72 of its 108 dp; the rest is for the launcher's motion), so it's a tile half as wide again,
    drawn at two thirds: the part that shows is the tile at the icon's own scale, dots and all."""
    return [('clip', ('rrect', 0, 0, 1024, 1024, 0)), ('push', [('s', round(2 / 3, 5), 512, 512)])] + \
        tile(box=(-256, -256, 1280, 1280))[1:] + [('pop',)]


def logo():
    """The logo: the art on no tile, its track in Army green, as wide as the square it's drawn in
    and in its middle."""
    x0, y0, x1, y1 = ART_BOX
    return placed(art(**OFF_TILE), round(1016 / (x1 - x0), 4), ((x0 + x1) / 2, (y0 + y1) / 2))


def favicon_small():
    """For 16 px: the bubble and its dots, the gun, the track and the four balls as plain discs, with
    heavy edges and no shadow or markings, filling the square."""
    k, centre = SMALL_PLACE
    return placed(tank(edge=40, plain=True, **OFF_TILE), k, centre)


def monochrome():
    """Android's themed icon: one color. Every face of the tank is kept and every ink edge is cut
    away, so the gun, the bubble and the track read as parts of their own, with the typing dots as
    holes in the bubble and each ball a disc in a hole cut out of the track."""
    cut = '#000000'   # drawn into a mask: black is cut away, white is kept
    m = [('push', GUN_AT), draw(BARREL_BOX, WHITE), draw(MUZZLE_BOX, cut, cut, 2 * EDGE), draw(MUZZLE_BOX, WHITE), ('pop',)]
    m += [draw(_bubble(), cut, cut, 2 * EDGE), draw(_bubble(), WHITE)] + [draw(dot, cut) for dot in _dots()]
    m += [draw(TRACK_BOX, cut, cut, 2 * EDGE), draw(TRACK_BOX, WHITE)]
    for x, y in WHEELS:
        m += [draw(('circle', x, y, WHEEL_R - 2), cut), draw(('circle', x, y, WHEEL_R - 22), WHITE)]
    k, centre = ART_PLACE
    return in_circle(placed(m, k, centre), FOREGROUND_R)


# The 16 px drawing in the art's own grid, scaled about this point to fill the square (measured).
SMALL_PLACE = (1.1116, (539.0, 494.0))


# The circles the cropped icons keep, as radii on the 1024 square, each with a little room to spare:
# a maskable web icon's safe zone is the middle 80% (410); Android's adaptive icon, inset 16% by the
# icon tool, is safe within 460 and shown to 502; Android 12's splash keeps two thirds (341).
MASKABLE_R, FOREGROUND_R, SPLASH_R = 400, 452, 332


def word_path():
    """"BattlePlan" as one path, its pen starting at 0 on the baseline."""
    out, pen = [], 0
    for ch in WORD:
        advance, d = LILITA[ch]
        nums = 0
        for tok in _tokens(d):
            if isinstance(tok, str):
                out.append(tok); nums = 0
            else:
                out.append(('%g' % (tok + pen)) if nums % 2 == 0 else ('%g' % tok))
                out.append(' '); nums += 1
        pen += advance
    return ''.join(out).replace(' M', 'M').replace(' L', 'L').replace(' Q', 'Q').replace(' Z', 'Z').strip()


def word_box():
    """The name's box (x, y, w, h): its letters, the drop under them, and room for the edge."""
    pad = WORD_EDGE // 2
    pen = sum(LILITA[ch][0] for ch in WORD[:-1])
    left = 61                                  # the B's left side
    right = pen + 511                          # the last n's right side
    # 189 is the room the small p's tail took under the baseline (the name was "Battleplan" until
    # #120): kept, so the letters sit where they did beside and under the logo.
    return (left - pad, -703 - pad, right - left + 2 * pad, 703 + 189 + WORD_DROP + 2 * pad)


def wordmark():
    """The name as the logo writes it: white letters on a navy hard drop (no edge: for dark grounds)."""
    d = word_path()
    return [('push', [('t', 0, WORD_DROP)]), draw(('path', d), NAVY), ('pop',)] + [draw(('path', d), WHITE)]


# ---- SVG ----
def _svg_transform(ts):
    out = []
    for t in ts:
        if t[0] == 't': out.append('translate(%g %g)' % t[1:])
        elif t[0] == 'r': out.append('rotate(%g %g %g)' % t[1:])
        elif t[0] == 's': out.append('translate(%g %g) scale(%g) translate(%g %g)' % (t[2], t[3], t[1], -t[2], -t[3]))
    return ' '.join(out)


def _svg_shape(s, attrs):
    if s[0] == 'rrect':
        _, x, y, w, h, r = s
        return '<rect x="%g" y="%g" width="%g" height="%g" rx="%g"%s/>' % (x, y, w, h, r, attrs)
    if s[0] == 'circle':
        return '<circle cx="%g" cy="%g" r="%g"%s/>' % (s[1], s[2], s[3], attrs)
    return '<path d="%s"%s/>' % (s[1], attrs)


def to_svg(ops, prefix, comment, box=(0, 0, 1024, 1024)):
    body, defs, groups = [], [], [0]     # groups: how many <g> each open push holds (the first is the page)
    for op in ops:
        kind = op[0]
        if kind == 'push':
            t = _svg_transform(op[1])
            body.append('<g transform="%s">' % t if t else '<g>'); groups.append(1)
        elif kind == 'pop':
            body += ['</g>'] * groups.pop()
        elif kind == 'clip':
            cid = '%s-clip%s' % (prefix, len([d for d in defs if d.startswith('<clipPath')]) or '')
            defs.append('<clipPath id="%s">%s</clipPath>' % (cid, _svg_shape(op[1], '')))
            body.append('<g clip-path="url(#%s)">' % cid); groups[-1] += 1
        elif kind == 'glow':
            _, cx, cy, r, col, a = op
            gid = '%s-glow' % prefix
            defs.append('<radialGradient id="%s" gradientUnits="userSpaceOnUse" cx="%g" cy="%g" r="%g">'
                        '<stop offset="0" stop-color="%s" stop-opacity="%g"/><stop offset="1" stop-color="%s" stop-opacity="0"/>'
                        '</radialGradient>' % (gid, cx, cy, r, col, a, col))
            body.append('<circle cx="%g" cy="%g" r="%g" fill="url(#%s)"/>' % (cx, cy, r, gid))
        elif kind == 'dots':
            _, step, r, col, a, (x0, y0, x1, y1) = op
            pid = '%s-dots' % prefix
            defs.append('<pattern id="%s" width="%g" height="%g" patternUnits="userSpaceOnUse"><circle cx="%g" cy="%g" r="%g" fill="%s" fill-opacity="%g"/></pattern>'
                        % (pid, step, step, step / 2, step / 2, r, col, a))
            body.append('<rect x="%g" y="%g" width="%g" height="%g" fill="url(#%s)"/>' % (x0, y0, x1 - x0, y1 - y0, pid))
        elif kind == 'draw':
            _, shape, fill, stroke, width, alpha = op
            if isinstance(fill, tuple):          # a blend: a linear gradient in the shape's own frame
                gid = '%s-blend%d' % (prefix, len([d for d in defs if d.startswith('<linearGradient')]))
                defs.append('<linearGradient id="%s" gradientUnits="userSpaceOnUse" x1="%g" y1="%g" x2="%g" y2="%g">'
                            '<stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>'
                            % ((gid,) + fill[1:]))
                fill = 'url(#%s)' % gid
            a = ' fill="%s"' % (fill or 'none')
            if alpha != 1.0 and fill: a += ' fill-opacity="%g"' % alpha
            if stroke:
                a += ' stroke="%s" stroke-width="%g" stroke-linejoin="round" stroke-linecap="round"' % (stroke, width)
                if alpha != 1.0: a += ' stroke-opacity="%g"' % alpha
            body.append(_svg_shape(shape, a))
    body += ['</g>'] * groups.pop()
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="%g %g %g %g" width="%g" height="%g">\n' % (box + box[2:])
            + '<!-- %s Made by tools/make_brand.py. -->\n' % comment
            + ('<defs>%s</defs>\n' % ''.join(defs) if defs else '') + '\n'.join(body) + '\n</svg>\n')


def mono_svg():
    """The themed icon as a white shape: the monochrome ops drawn into a mask over a white square."""
    inner = to_svg(monochrome(), 'bp-mono', '').split('\n')
    shapes = '\n'.join(l for l in inner if l and not l.startswith(('<svg', '<!--', '</svg', '<defs')))
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">\n'
            '<!-- BattlePlan\'s themed Android icon: the tank as one shape. Made by tools/make_brand.py. -->\n'
            '<defs><mask id="bp-mono-mask" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024">\n'
            + shapes + '\n</mask></defs>\n<rect width="1024" height="1024" fill="#FFFFFF" mask="url(#bp-mono-mask)"/>\n</svg>\n')


# ---- Dart ----
def _hex(c, a=1.0):
    c = c.lstrip('#')
    return '0x%02X%s' % (round(a * 255), c.upper())


def to_dart(ops):
    """The painter's body: one cascade on the canvas, one step per op, in the SVG's order."""
    lines, paths = [], {}

    def path_name(d):
        assert 'C' not in d, 'the painter draws only M, L, Q and Z'
        return paths.setdefault(d, '_p%d' % len(paths))

    for op in ops:
        kind = op[0]
        if kind == 'push':
            lines.append('..save()')
            for t in op[1]:
                if t[0] == 't': lines.append('..translate(%g, %g)' % t[1:])
                elif t[0] == 'r': lines.append('..rotateAbout(%g, %g, %g)' % t[1:])
                elif t[0] == 's': lines.append('..scaleAbout(%g, %g, %g)' % t[1:])
        elif kind == 'pop':
            lines.append('..restore()')
        elif kind == 'clip':
            if op[1][0] == 'rrect':
                lines.append('..clipRRect(_rrect(%g, %g, %g, %g, %g))' % op[1][1:])
            else:
                lines.append('..clipPath(%s)' % path_name(op[1][1]))
        elif kind == 'draw':
            _, shape, fill, stroke, width, alpha = op
            if shape[0] == 'path':
                call = '..drawPath(%s, %%s)' % path_name(shape[1])
            elif shape[0] == 'rrect':
                call = '..drawRRect(_rrect(%g, %g, %g, %g, %g), %%s)' % shape[1:]
            else:
                call = '..drawCircle(const Offset(%g, %g), %g, %%s)' % shape[1:]
            if isinstance(fill, tuple):
                lines.append(call % ('_blend(const Offset(%g, %g), const Offset(%g, %g), const Color(%s), const Color(%s))'
                                     % (fill[1:5] + (_hex(fill[5]), _hex(fill[6])))))
            elif fill:
                lines.append(call % ('_fill(const Color(%s))' % _hex(fill, alpha)))
            if stroke:
                lines.append(call % ('_stroke(const Color(%s), %g)' % (_hex(stroke, alpha), width)))
        else:
            raise ValueError('the painter has no %s' % kind)
    return lines, paths


DART_HEAD = """// Made by tools/make_brand.py from the same shapes as website/logo.svg;
// change the mark there and run it again rather than editing this file.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// The BattlePlan mark (SPEC §7.1), Bubble Tank: a team chat as a tank, a
/// coral chat bubble typing its three dots on a track whose four wheels are a
/// basketball, a soccer ball, a volleyball and a baseball, its straight gun up
/// and to the right, every part in a thick ink edge on a hard ink shadow, on
/// no tile: the page shows around it, so the track is Army green here (it's
/// black on the app icon's royal blue tile), to be seen on a black page. The
/// same art as
/// `website/logo.svg`, painted from its shapes so it's sharp at any size and needs
/// no image to load.
/// Decorative: screen readers skip it, as the app's name is always written
/// next to it.
class BrandMark extends StatelessWidget {
  const new({this.size = 72, super.key});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _MarkPainter());
}

class _MarkPainter extends CustomPainter {
  const new();

  // The art is drawn in the SVGs' 1024 coordinates.
  static const _tile = 1024.0;
"""

DART_TAIL = """
  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => false;
}

/// A rounded rectangle from the SVG's x, y, width, height and corner radius.
RRect _rrect(double x, double y, double w, double h, double r) =>
    RRect.fromLTRBR(x, y, x + w, y + h, Radius.circular(r));

Paint _fill(Color color) => Paint()..color = color;

/// A fill that runs from one color at [from] into another at [to], as the
/// SVGs' linear gradients do: the bubble from its top to its tail, the barrel
/// across it.
Paint _blend(Offset from, Offset to, Color first, Color last) =>
    Paint()..shader = ui.Gradient.linear(from, to, [first, last]);

/// An outline centred on the shape's edge, with round joins and round ends
/// like the SVGs'.
Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round;

/// The SVGs' transforms, so the painter is one cascade.
extension on Canvas {
  /// SVG's rotate(degrees cx cy).
  void rotateAbout(double degrees, double cx, double cy) => this
    ..translate(cx, cy)
    ..rotate(degrees * math.pi / 180)
    ..translate(-cx, -cy);

  /// Scales by k about (cx, cy).
  void scaleAbout(double k, double cx, double cy) => this
    ..translate(cx, cy)
    ..scale(k)
    ..translate(-cx, -cy);
}

/// A path from SVG path data with absolute M, L, Q and Z commands only, which
/// is all the mark uses.
Path _svgPath(String d) {
  final path = Path();
  final tokens = RegExp('[MLQZ]|-?[0-9.]+').allMatches(d).map((m) => m[0]!);
  final it = tokens.iterator;
  double next() {
    it.moveNext();
    return double.parse(it.current);
  }

  while (it.moveNext()) {
    switch (it.current) {
      case 'M':
        path.moveTo(next(), next());
      case 'L':
        path.lineTo(next(), next());
      case 'Q':
        path.quadraticBezierTo(next(), next(), next(), next());
      case 'Z':
        path.close();
    }
  }
  return path;
}
"""


WORD_DART = """
/// The app's name as the logo writes it (SPEC §7.1): "BattlePlan" in Lilita
/// One's bubbly letters, white on a navy hard drop straight down, the look of
/// the Candy Pop scheme's header titles. [outlined] gives the letters a navy
/// edge as well, for a light page. Painted from the same outlines as
/// `website/wordmark.svg`; screen readers hear [label].
class BrandWordmark extends StatelessWidget {
  const new({
    required this.label,
    this.height = 44,
    this.outlined = false,
    super.key,
  });

  final String label;

  /// The box's height: the letters' cap height is two thirds of it.
  final double height;

  final bool outlined;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: CustomPaint(
      size: Size(height * _WordmarkPainter.aspect, height),
      painter: _WordmarkPainter(outlined: outlined),
    ),
  );
}

class _WordmarkPainter extends CustomPainter {
  const new({required this.outlined});

  final bool outlined;

  /// The box round the letters, their drop and their edge, in font units.
  static const _box = Rect.fromLTWH(%(x)g, %(y)g, %(w)g, %(h)g);

  static double get aspect => _box.width / _box.height;

  static final Path _letters = _svgPath(
    '%(d)s',
  );

  @override
  void paint(Canvas canvas, Size size) {
    final drop = _letters.shift(const Offset(0, %(drop)g));
    canvas
      ..save()
      ..scale(size.width / _box.width, size.height / _box.height)
      ..translate(-_box.left, -_box.top);
    if (outlined) {
      canvas
        ..drawPath(drop, _stroke(const Color(%(ink)s), %(edge)g))
        ..drawPath(_letters, _stroke(const Color(%(ink)s), %(edge)g));
    }
    canvas
      ..drawPath(drop, _fill(const Color(%(ink)s)))
      ..drawPath(_letters, _fill(const Color(%(white)s)))
      ..restore();
  }

  @override
  bool shouldRepaint(_WordmarkPainter oldDelegate) =>
      oldDelegate.outlined != outlined;
}
"""


def write_dart(ops):
    lines, paths = to_dart(ops)
    out = [DART_HEAD]
    for d, name in paths.items():
        out.append("  static final Path %s = _svgPath(\n    '%s',\n  );\n" % (name, d))
    out.append("""
  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / _tile, size.height / _tile)""")
    out += ['      %s' % l for l in lines]
    out.append('      ..restore();\n  }\n')
    out.append(DART_TAIL)
    x, y, w, h = word_box()
    out.append(WORD_DART % dict(x=x, y=y, w=w, h=h, d=word_path(), drop=WORD_DROP, edge=WORD_EDGE,
                                ink=_hex(NAVY), white=_hex(WHITE)))
    dart = ROOT / 'lib/core/widgets/brand_mark.dart'
    dart.write_text('\n'.join(out))
    # CI checks the formatting; format it the way dart format would, when Dart is here.
    if shutil.which('dart'):
        subprocess.run(['dart', 'format', str(dart)], check=False, capture_output=True)


def main():
    files = {
        'assets/brand/icon.svg': (tile() + art(), 'bp-icon', "BattlePlan's app icon, Bubble Tank on its square tile."),
        'assets/brand/maskable.svg': (tile() + in_circle(art(), MASKABLE_R), 'bp-mask',
                                      "BattlePlan's maskable web icon: Bubble Tank inside the 80% circle."),
        'assets/brand/foreground.svg': (in_circle(art(), FOREGROUND_R), 'bp-fg',
                                        "BattlePlan's adaptive Android icon foreground, on no tile."),
        'assets/brand/background.svg': (background(), 'bp-bg',
                                        "BattlePlan's adaptive Android icon background: the tile, at two thirds."),
        'assets/brand/mark.svg': (in_circle(art(**OFF_TILE), SPLASH_R), 'bp-mark',
                                  "BattlePlan's splash mark: Bubble Tank on no tile, inside Android 12's circle."),
        'website/logo.svg': (logo(), 'bp-logo', "BattlePlan's logo, Bubble Tank, on no tile."),
        'website/wordmark.svg': (wordmark(), 'bp-word', "BattlePlan's name as the logo writes it, in Lilita One (OFL).", word_box()),
        'website/favicon.svg': (tile(True) + art(), 'bp-fav', "BattlePlan's mark, Bubble Tank, on its rounded tile."),
        'website/favicon-small.svg': (favicon_small(), 'bp-small', "BattlePlan's browser-tab icon, drawn for 16 px."),
        'web/favicon-small.svg': (favicon_small(), 'bp-small', "BattlePlan's browser-tab icon, drawn for 16 px."),
    }
    for path, (ops, prefix, comment, *box) in files.items():
        (ROOT / path).write_text(to_svg(ops, prefix, comment, *box))
    (ROOT / 'assets/brand/monochrome.svg').write_text(mono_svg())
    # The web app's loading screen draws the logo inline, so it shows before anything loads.
    inline = to_svg(logo(), 'bp-splash', '').split('\n', 2)[2].rstrip('\n')
    inline = '<svg class="mark" viewBox="0 0 1024 1024" aria-hidden="true">' + inline
    # ...and the name under it, as the logo writes it.
    x, y, w, h = word_box()
    name = to_svg(wordmark(), 'bp-splash-word', '', word_box()).split('\n', 2)[2].rstrip('\n')
    inline += '<svg class="name" viewBox="%g %g %g %g" aria-hidden="true">' % (x, y, w, h) + name
    index = ROOT / 'web/index.html'
    html, n = re.subn(r'<svg class="mark".*?</svg>(?:<svg class="name".*?</svg>|BattlePlan)', lambda m: inline,
                      index.read_text(), count=1, flags=re.S)
    assert n == 1, 'web/index.html has no <svg class="mark"> and name to replace'
    index.write_text(html)
    write_dart(logo())


if __name__ == '__main__':
    main()
