"""Bitmap, stroke, screen and additive test strip. Regeneration needs Pillow."""
from io import BytesIO
import zlib
from PIL import Image
from sample import bits, matrix, pack, place, rect, stream, tag, Path


def square(stroke=False):
    s = '0001000' + str(int(stroke)) + ('001101' if stroke else '000101')
    s += bits(1, 5) + '00' + ('11' if stroke else '1')
    for dx, dy in [(1600, 0), (0, 1600), (-1600, 0), (0, -1600)]:
        s += '11' + bits(10, 4) + '1' + bits(dx, 12) + bits(dy, 12)
    return stream(s + '000000')


def shape(idx, fill, stroke=False):
    lines = pack('BH4B', 1, 120, 255, 255, 0, 255) if stroke else bytes(1)
    return tag(32, pack('H', idx) + rect(-60, 1660, -60, 1660)
               + bytes([1]) + fill + lines + square(stroke))


def bitmap(idx, kind, scale):
    # SWF bitmap matrices map source pixels into twips.
    v = scale * 65536
    m = stream('1' + bits(28, 5) + bits(v, 28)*2 + '000000')
    return bytes([kind]) + pack('H', idx) + m


def build():
    body = rect(0, 12000, 0, 7600) + pack('HH', 24*256, 2) + tag(69, bytes(4))
    buf = BytesIO()
    Image.new('RGB', (8, 8), (0, 255, 0)).save(buf, 'JPEG')
    jpeg = buf.getvalue()
    body += tag(21, pack('H', 1) + jpeg)
    body += tag(35, pack('HI', 2, len(jpeg)) + jpeg + zlib.compress(bytes([128])*64))
    # Palette indices are padded to a four-byte row boundary.
    pal = bytes([0, 0, 255, 255, 128, 0, 0, 128])
    body += tag(36, pack('HBHHB', 3, 3, 2, 1, 1) + zlib.compress(pal + bytes([0, 1, 0, 0])))
    body += tag(36, pack('HBHH', 4, 5, 1, 1) + zlib.compress(bytes([128, 0, 128, 128])))
    for i, (kind, scale) in enumerate([(65, 200), (67, 200), (66, 400), (64, 1600)], 1):
        body += shape(i+4, bitmap(i, kind, scale), i == 1)
        body += place(i, i+4, 20 + (i-1)*140, 20)
    body += shape(9, bytes([0, 128, 0, 0, 255]))
    body += shape(10, bytes([0, 128, 0, 255, 255]))
    for i, mode in enumerate((4, 8)):
        x = 20 + i*140
        body += place(5+i*2, 9, x, 160)
        body += tag(70, pack('BBHH', 6, 2, 6+i*2, 10) + matrix(x+20, 160) + bytes([mode]))
    body += tag(1) + tag(28, pack('H', 6)) + tag(28, pack('H', 8)) + tag(1) + tag(0)
    return b'FWS' + bytes([10]) + pack('I', 8+len(body)) + body


if __name__ == '__main__':
    Path(__file__).with_suffix('.swf').write_bytes(build())
