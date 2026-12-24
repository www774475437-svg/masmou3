"""Draws the app's icon, one bold mark on a plain ground. Run: python3 tool/make_icon.py [a|b|c] [path]"""
import math
import sys
import cairocffi as cairo

S = 1024


def rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def ground(c, top, bottom):
    g = cairo.LinearGradient(0, 0, S * .25, S)
    g.add_color_stop_rgb(0, *rgb(top))
    g.add_color_stop_rgb(1, *rgb(bottom))
    c.set_source(g)
    c.paint()


def round_rect(c, x, y, w, h, r):
    c.new_sub_path()
    c.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    c.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    c.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    c.arc(x + r, y + r, r, math.pi, 1.5 * math.pi)
    c.close_path()


def headset(c, ink):
    """The band over the head and the two cups."""
    c.set_source_rgb(*ink)
    c.set_line_width(74)
    c.set_line_cap(cairo.LINE_CAP_BUTT)
    c.arc(512, 520, 290, math.pi, 2 * math.pi)
    c.stroke()
    c.rectangle(185, 515, 74, 110)
    c.rectangle(765, 515, 74, 110)
    c.fill()
    for x in (174, 710):
        round_rect(c, x, 560, 140, 236, 62)
        c.fill()


def mark_a(c):
    """Listening, with a ribbon marking the page."""
    ground(c, '2F7BC4', '12365F')
    headset(c, (1, 1, 1))
    c.set_source_rgb(*rgb('F2C35B'))
    r = 26
    c.new_path()
    c.arc(420 + r, 430 + r, r, math.pi, 1.5 * math.pi)
    c.arc(604 - r, 430 + r, r, 1.5 * math.pi, 0)
    c.line_to(604, 776)
    c.curve_to(604, 796, 584, 802, 570, 790)
    c.line_to(512, 738)
    c.line_to(454, 790)
    c.curve_to(440, 802, 420, 796, 420, 776)
    c.close_path()
    c.fill()


def leaf(c, sign, lift=0, out=350, top=330, bot=700):
    c.new_path()
    c.move_to(512 + sign * 16, top + 60 + lift)
    c.curve_to(512 + sign * 110, top - 14 + lift, 512 + sign * 240, top - 20 + lift, 512 + sign * (out - 34), top + 4 + lift)
    c.curve_to(512 + sign * (out - 8), top + 10 + lift, 512 + sign * out, top + 24 + lift, 512 + sign * out, top + 46 + lift)
    c.line_to(512 + sign * out, bot - 40 + lift)
    c.curve_to(512 + sign * out, bot - 14 + lift, 512 + sign * (out - 20), bot - 4 + lift, 512 + sign * (out - 44), bot - 8 + lift)
    c.curve_to(512 + sign * 220, bot - 26 + lift, 512 + sign * 110, bot - 10 + lift, 512 + sign * 16, bot + 62 + lift)
    c.close_path()


def mark_b(c):
    """An open book, and the voice standing in it as five bars."""
    ground(c, '2F7BC4', '12365F')
    c.set_source_rgb(1, 1, 1)
    for s in (-1, 1):
        leaf(c, s)
        c.fill()
    hs = [(-232, 110), (-124, 210), (124, 210), (232, 110)]
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.set_line_width(48)
    c.set_source_rgb(*rgb('1D4F86'))
    for x, h in hs:
        c.move_to(512 + x, 530 - h / 2)
        c.line_to(512 + x, 530 + h / 2)
        c.stroke()


def mark_c(c):
    """The book opens around the play mark."""
    ground(c, '1F6E5A', '0B3A31')
    c.set_source_rgb(1, 1, 1)
    for s in (-1, 1):
        leaf(c, s, lift=20, out=360, top=290, bot=720)
        c.fill()
    c.set_source_rgb(*rgb('0F4A3E'))
    c.arc(512, 540, 178, 0, 2 * math.pi)
    c.fill()
    c.set_source_rgb(*rgb('F2C35B'))
    c.set_line_join(cairo.LINE_JOIN_ROUND)
    c.set_line_width(34)
    c.move_to(472, 462)
    c.line_to(472, 618)
    c.line_to(602, 540)
    c.close_path()
    c.stroke_preserve()
    c.fill()


def draw(which, path, size=S):
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, size, size)
    c = cairo.Context(surf)
    c.scale(size / S, size / S)
    {'a': mark_a, 'b': mark_b, 'c': mark_c}[which](c)
    surf.write_to_png(path)


if __name__ == '__main__':
    draw(sys.argv[1] if len(sys.argv) > 1 else 'a', sys.argv[2] if len(sys.argv) > 2 else 'assets/images/icon.png')
