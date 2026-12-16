"""Build a script-free test strip. Run from the repository root with Python 3."""
from sample import Path, pack, tag, rect, path, matrix, place


def gradient(symbol, kind):
    # Normal pad gradient, changing transform, color and middle stop.
    fills = bytes([1, kind]) + matrix(0, 0, .16) + matrix(5, 0, .13)
    fills += bytes([3, 0, 255, 0, 0, 255, 0, 0, 255, 0, 255,
                    96, 255, 200, 0, 255, 160, 0, 255, 255, 255,
                    255, 90, 0, 255, 255, 255, 0, 0, 255, 255])
    start = fills + bytes([0]) + path(True)
    bounds = rect(-2800, 2800, -2800, 2800)
    return tag(46, pack('H', symbol) + bounds * 2 + pack('I', len(start)) + start + path(False))


def filtered(depth, x, effect):
    return tag(70, pack('BBHH', 6, 1, depth, 1) + matrix(x, 250, .32) + bytes([1]) + effect)


def build():
    body = rect(0, 12000, 0, 7600) + pack('HH', 24*256, 3) + tag(69, bytes(4))
    body += tag(32, pack('H', 1) + rect(-2800, 2800, -2800, 2800)
                + bytes([1, 0, 255, 0, 0, 255, 0]) + path(True))
    for symbol, kind, mode in [(5, 19, 0), (6, 16, 1), (7, 16, 2)]:
        fill = bytes([1, kind]) + matrix(0, 0, .06) + bytes([mode*64+2, 0,255,0,0,255,255,0,0,255,255])
        if kind == 19:
            fill += pack('h', 128)
        body += tag(32, pack('H', symbol) + rect(-2800, 2800, -2800, 2800)
                    + fill + bytes([0]) + path(True))
    body += gradient(2, 16) + gradient(3, 18)
    body += tag(39, pack('HH', 4, 1) + place(1, 1, 0, 0) + tag(1) + tag(0))
    for depth, x in [(1, 75), (2, 225)]:
        body += tag(26, pack('BHH', 22, depth, depth+1) + matrix(x, 90, .46) + pack('H', 0))
    for depth, x in [(3, 390), (4, 440)]:
        body += tag(26, pack('BHH', 70, depth, 1) + matrix(x, 90, .42) + pack('H', 9-depth))
    body += place(5, 4, 415, 90, .6)
    body += filtered(7, 75, pack('B20f', 6, 0,0,0,0,0, 1,0,0,0,0, 0,0,0,0,32, 0,0,0,1,0))
    body += filtered(8, 225, pack('BIIB', 1, 24<<16, 24<<16, 8))
    for depth, x, flags in [(9, 375, 33), (10, 525, 161)]:
        body += filtered(depth, x, pack('B4BIIHB', 2, 0,180,255,255, 32<<16,32<<16, 512,flags))
    for symbol, x in [(5, 75), (6, 225), (7, 375)]:
        body += place(6+symbol, symbol, x, 335, .28)
    body += tag(1)
    for ratio in (32768, 65535):
        for depth in (1, 2):
            body += tag(26, pack('BHH', 17, depth, ratio))
        if ratio == 65535:
            body += tag(28, pack('H', 3)) + tag(28, pack('H', 4))
        body += tag(1)
    body += tag(0)
    return b'FWS' + bytes([9]) + pack('I', 8+len(body)) + body


if __name__ == '__main__':
    Path(__file__).with_suffix('.swf').write_bytes(build())
