"""Draws the app's icon: an open book with the sound rising out of it. Run: python3 tool/make_icon.py"""
import math
import cairocffi as cairo

S = 1024


def draw(path, size=S):
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, size, size)
    c = cairo.Context(surf)
    c.scale(size / S, size / S)
    # the ground: deep ink blue, lighter at the top
    g = cairo.LinearGradient(0, 0, 0, S)
    g.add_color_stop_rgb(0, 0x35 / 255, 0x6E / 255, 0xA3 / 255)
    g.add_color_stop_rgb(1, 0x17 / 255, 0x38 / 255, 0x5C / 255)
    c.rectangle(0, 0, S, S)
    c.set_source(g)
    c.fill()
    # a soft light behind the middle
    r = cairo.RadialGradient(512, 430, 40, 512, 430, 560)
    r.add_color_stop_rgba(0, 1, 1, 1, 0.16)
    r.add_color_stop_rgba(1, 1, 1, 1, 0)
    c.rectangle(0, 0, S, S)
    c.set_source(r)
    c.fill()

    cx = 512
    # the sound: five bars standing over the book
    hs = [112, 214, 300, 214, 112]
    w, gap, base = 62, 40, 560
    x0 = cx - (5 * w + 4 * gap) / 2
    for i, h in enumerate(hs):
        x = x0 + i * (w + gap)
        y = base - h
        rr = w / 2
        c.new_sub_path()
        c.arc(x + rr, y + rr, rr, math.pi, 0)
        c.arc(x + w - rr, base - rr, rr, 0, math.pi / 2)
        c.arc(x + rr, base - rr, rr, math.pi / 2, math.pi)
        c.close_path()
        gg = cairo.LinearGradient(0, y, 0, base)
        gg.add_color_stop_rgb(0, 0xF3 / 255, 0xDD / 255, 0xA6 / 255)
        gg.add_color_stop_rgb(1, 0xD9 / 255, 0xB8 / 255, 0x6C / 255)
        c.set_source(gg)
        c.fill()

    # the book: two pages opening from the middle
    def page(sign, lift, shade):
        top, bot, out = 640 + lift, 812 + lift, 318
        c.new_path()
        c.move_to(cx, top + 34)
        c.curve_to(cx + sign * 90, top - 30, cx + sign * 230, top - 34, cx + sign * out, top + 2)
        c.line_to(cx + sign * out, bot - 34)
        c.curve_to(cx + sign * 230, bot - 70, cx + sign * 90, bot - 64, cx, bot)
        c.close_path()
        c.set_source_rgba(*shade)
        c.fill()

    # the cover under the pages
    for s in (-1, 1):
        page(s, 26, (1, 1, 1, 0.28))
    for s in (-1, 1):
        page(s, 0, (0xFB / 255, 0xF6 / 255, 0xEA / 255, 1))
    # the fold in the middle
    c.set_source_rgba(0x17 / 255, 0x38 / 255, 0x5C / 255, 0.55)
    c.set_line_width(7)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.move_to(cx, 682)
    c.line_to(cx, 806)
    c.stroke()
    surf.write_to_png(path)


draw('assets/images/icon.png')
print('icon drawn')
