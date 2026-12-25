#!/usr/bin/env python3
"""Draws the launcher icon: 'Sprout', a googly-eyed potted plant in a beanie. Original mascot."""
import cairocffi as C, math, os
OUT = "assets/icons"; os.makedirs(OUT, exist_ok=True)
def hx(h, a=1.0): h = h.lstrip('#'); return tuple(int(h[i:i+2], 16) / 255 for i in (0, 2, 4)) + (a,)
def surf(w, h): s = C.ImageSurface(C.FORMAT_ARGB32, w, h); return s, C.Context(s)
def ell(c, x, y, rx, ry, rot=0): c.save(); c.translate(x, y); c.rotate(rot); c.scale(rx, ry); c.new_sub_path(); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore()
def leaf(c, x, y, ang, L, W): c.save(); c.translate(x, y); c.rotate(ang); c.move_to(0, 0); c.curve_to(W, -L * .3, W * .8, -L * .75, 0, -L); c.curve_to(-W * .8, -L * .75, -W, -L * .3, 0, 0); c.close_path(); c.restore()
def bg(c, n):
    g = C.LinearGradient(0, 0, 0, n); g.add_color_stop_rgba(0, *hx('ff9a5c')); g.add_color_stop_rgba(.6, *hx('ffc98a')); g.add_color_stop_rgba(1, *hx('f2a06a')); c.set_source(g); c.paint()
    c.set_source_rgba(1, .95, .8, .55); ell(c, n * .72, n * .34, n * .13, n * .13); c.fill()
    for i, (x, h) in enumerate([(.02, .30), (.15, .42), (.29, .33), (.72, .36), (.86, .46), (.99, .34)]):
        c.set_source_rgba(*hx('3d6b52' if i % 2 else '335c49'))
        for t in range(4):
            y = n * (.86 - h * .24 * t); w = n * (.13 - .024 * t); c.move_to(n * x - w, y); c.line_to(n * x, y - n * h * .42); c.line_to(n * x + w, y); c.close_path(); c.fill()
    c.set_source_rgba(*hx('4a4c55')); c.rectangle(0, n * .8, n, n * .2); c.fill()
    c.set_source_rgba(*hx('e9e4d4'))
    for k in range(-1, 5): c.move_to(n * (.06 + k * .28), n * .89); c.line_to(n * (.2 + k * .28), n * .89); c.line_to(n * (.19 + k * .28), n * .915); c.line_to(n * (.045 + k * .28), n * .915); c.close_path(); c.fill()
def sprout(c, n, mono=False, k=1.0, cy=.5):
    c.save(); c.translate(n * .5, n * cy); c.scale(n * k, n * k)
    OL = hx('1d2a24'); lw = .016
    def draw(fill, stroke=True):
        if mono: c.set_source_rgba(1, 1, 1, 1); c.fill(); return
        c.set_source_rgba(*fill); (c.fill_preserve if stroke else c.fill)()
        if stroke: c.set_source_rgba(*OL); c.set_line_width(lw); c.set_line_join(C.LINE_JOIN_ROUND); c.stroke()
    for a, L, W, col in [(-1.75, .27, .072, '4d9a45'), (1.75, .27, .072, '4d9a45'), (-1.2, .33, .08, '5db04e'), (1.2, .33, .08, '5db04e'), (-.62, .33, .075, '6cc159'), (.62, .33, .075, '6cc159')]: leaf(c, 0, .06, a, L, W); draw(hx(col))
    # head bulb
    ell(c, 0, -.03, .185, .2); draw(hx('83d366'))
    # beanie
    c.new_path(); c.move_to(-.178, -.1); c.curve_to(-.17, -.33, .17, -.33, .178, -.1); c.close_path(); draw(hx('d8433c'))
    ell(c, 0, -.285, .04, .04); draw(hx('fff3e0'))
    c.new_path(); r = .034; x0, x1, y0, y1 = -.2, .2, -.145, -.077
    c.arc(x1 - r, y0 + r, r, -math.pi / 2, math.pi / 2); c.arc(x0 + r, y0 + r, r, math.pi / 2, 3 * math.pi / 2); c.close_path(); draw(hx('b02f30'))
    if mono: c.set_operator(C.OPERATOR_CLEAR); c.set_line_width(.018); c.move_to(-.19, -.07); c.line_to(.19, -.07); c.stroke(); c.set_operator(C.OPERATOR_OVER)
    # eyes: mismatched tall ovals
    if mono: c.set_operator(C.OPERATOR_CLEAR)
    for x, y, rx, ry in [(-.075, -.005, .062, .078), (.078, -.012, .07, .088)]: ell(c, x, y, rx, ry); (c.fill() if mono else draw(hx('ffffff')))
    if mono: c.set_operator(C.OPERATOR_OVER)
    for x, y in [(-.058, .012), (.054, -.03)]:
        ell(c, x, y, .026, .031); c.set_source_rgba(*(hx('ffffff') if mono else hx('14161a'))); c.fill()
        if not mono: ell(c, x - .009, y - .012, .008, .009); c.set_source_rgba(1, 1, 1, 1); c.fill()
    # nervous grin
    if mono: c.set_operator(C.OPERATOR_CLEAR)
    c.set_line_cap(C.LINE_CAP_ROUND); c.set_line_width(.017); c.set_source_rgba(*OL); c.move_to(-.055, .112); c.curve_to(-.03, .14, .0, .095, .03, .12); c.curve_to(.045, .13, .055, .12, .065, .105); c.stroke(); c.set_operator(C.OPERATOR_OVER)
    # pot
    c.new_path(); c.move_to(-.15, .2); c.line_to(.15, .2); c.line_to(.112, .365); c.line_to(-.112, .365); c.close_path(); draw(hx('c4673a'))
    c.new_path(); c.rectangle(-.178, .158, .356, .06); draw(hx('d97b48'))
    if not mono:
        c.set_source_rgba(1, 1, 1, .22); c.move_to(-.12, .23); c.line_to(-.09, .23); c.line_to(-.078, .35); c.line_to(-.1, .35); c.close_path(); c.fill()
        c.set_source_rgba(*hx('ffd24a')); c.select_font_face("DejaVu Sans", C.FONT_SLANT_NORMAL, C.FONT_WEIGHT_BOLD); c.set_font_size(.12); e = c.text_extents("$"); c.move_to(-e[2] / 2 - e[0], .333); c.show_text("$")
    else:
        c.set_operator(C.OPERATOR_CLEAR); c.set_line_width(.014); c.move_to(-.19, .226); c.line_to(.19, .226); c.stroke(); c.set_operator(C.OPERATOR_OVER)
    c.restore()
def rounded(c, n, r): c.new_path(); [c.arc(x, y, r, a, a + math.pi / 2) for x, y, a in [(n - r, r, -math.pi / 2), (n - r, n - r, 0), (r, n - r, math.pi / 2), (r, r, math.pi)]]; c.close_path()
def master(n):
    s, c = surf(n, n); rounded(c, n, n * .22); c.clip(); bg(c, n); sprout(c, n, k=1.22, cy=.52); return s
master(1024).write_to_png(f"{OUT}/icon.png")
for d, n in [("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)]: master(n).write_to_png(f"{OUT}/launcher_{d}_{n}.png")
s, c = surf(432, 432); bg(c, 432); s.write_to_png(f"{OUT}/adaptive_bg_432.png")
s, c = surf(432, 432); sprout(c, 432, k=.86, cy=.49); s.write_to_png(f"{OUT}/adaptive_fg_432.png")
s, c = surf(432, 432); sprout(c, 432, mono=True, k=.86, cy=.49); s.write_to_png(f"{OUT}/adaptive_mono_432.png")
s, c = surf(1212, 540); c.set_source_rgba(*hx('1b202a')); c.paint(); c.save(); c.translate(406, 20); sprout(c, 400, k=1.0, cy=.5); c.restore()
c.select_font_face("DejaVu Sans", C.FONT_SLANT_NORMAL, C.FONT_WEIGHT_BOLD); c.set_font_size(58); e = c.text_extents("SCHEDULE ZERO"); c.move_to(606 - e[2] / 2, 480); c.set_source_rgba(1, 1, 1, 1); c.show_text("SCHEDULE ZERO"); s.write_to_png(f"{OUT}/splash.png")
