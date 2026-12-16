"""Offline SWF triage. Never executes ActionScript or follows a descriptor URL."""
import argparse
from collections import Counter
import json
from pathlib import Path
import xml.etree.ElementTree as ET
import zlib

LIMIT = 16 * 1024 * 1024
SCRIPTS = {12: 'DoAction', 59: 'DoInitAction', 72: 'DoABC (legacy)', 82: 'DoABC'}
HINTS = ('flash.desktop', 'NativeApplication', 'flash.filesystem', 'NativeWindow',
         'ExtensionContext', 'flash.data', 'SQLConnection', 'app:/', 'app-storage:/')
KNOWN = {0, 1, 2, 9, 21, 22, 26, 28, 32, 35, 36, 39, 41, 43, 46, 64, 65, 69, 70, 77, 83, 84, 86}


def read(path, limit):
    with Path(path).open('rb') as stream:
        data = stream.read(limit + 1)
    if len(data) > limit:
        raise ValueError('File exceeds inspection limit')
    return data


def descriptor(data):
    root = ET.fromstring(data)
    if root.tag.split('}')[-1] != 'application':
        raise ValueError('Expected an AIR application descriptor')
    entry = root.findtext('./{*}initialWindow/{*}content')
    if not entry or not entry.strip():
        raise ValueError('Missing initialWindow/content')
    return {'entry': entry.strip(), 'extensions': [
        (node.text or '').strip() for node in root.findall('./{*}extensions/{*}extensionID')]}


def inspect(data):
    if len(data) < 12 or data[:3] not in (b'FWS', b'CWS'):
        raise ValueError('Expected FWS or CWS, not a package or ZWS')
    size = int.from_bytes(data[4:8], 'little') - 8
    if not 6 <= size <= LIMIT or len(data) > LIMIT:
        raise ValueError('Invalid size or exceeds inspection limit')
    raw = data[8:]
    if data[:3] == b'CWS':
        codec = zlib.decompressobj()
        raw = codec.decompress(raw, size + 1)
        if not codec.eof or codec.unused_data:
            raise ValueError('Invalid compressed stream')
    if len(raw) != size:
        raise ValueError('Length mismatch')
    width = raw[0] >> 3
    header = (5 + width * 4 + 7) // 8
    if not width or header + 4 > size:
        raise ValueError('Truncated stage header')
    val = int.from_bytes(raw[:header], 'big')

    def coord(i):
        x = (val >> (header*8 - 5 - width*(i+1))) & ((1 << width)-1)
        return x - (1 << width) if x >> (width-1) else x

    counts, scripts, hints = Counter(), Counter(), set()
    budget = 200000

    def scan(pos, end, level):
        nonlocal budget
        if level > 16:
            raise ValueError('Sprite nesting limit')
        while pos + 2 <= end:
            budget -= 1
            if budget < 0:
                raise ValueError('Tag limit')
            h = int.from_bytes(raw[pos:pos+2], 'little')
            pos += 2
            tag, length = h >> 6, h & 63
            if length == 63:
                if pos + 4 > end:
                    raise ValueError('Missing length')
                length = int.from_bytes(raw[pos:pos+4], 'little')
                pos += 4
            stop = pos + length
            if stop > end:
                raise ValueError('Truncated tag')
            counts[tag] += 1
            if tag == 0:
                return
            if tag == 39:
                scan(pos + 4, stop, level + 1)
            if tag in SCRIPTS:
                scripts[SCRIPTS[tag]] += 1
                hints.update(s for s in HINTS if raw.find(s.encode(), pos, stop) >= 0)
            if tag in (26, 70) and length and raw[pos] & 128:
                scripts['ClipActions flag'] += 1
            pos = stop
        raise ValueError('Missing End tag')

    scan(header + 4, size, 0)
    return {'version': data[3], 'stage_px': [(coord(1)-coord(0))/20, (coord(3)-coord(2))/20],
            'frames': int.from_bytes(raw[header+2:header+4], 'little'),
            'scripts': dict(scripts), 'possible_air_strings': sorted(hints),
            'other_unhandled_tags': sorted(set(counts)-KNOWN-SCRIPTS.keys()),
            'verdict': 'script runtime needed for behavior' if scripts else 'inconclusive, test rendering'}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('movie', type=Path)
    parser.add_argument('--descriptor', type=Path)
    args = parser.parse_args()
    try:
        result = inspect(read(args.movie, LIMIT))
        if args.descriptor:
            result['descriptor'] = descriptor(read(args.descriptor, 1024*1024))
    except (OSError, ValueError, ET.ParseError, zlib.error, LookupError) as exc:
        parser.error(str(exc))
    print(json.dumps(result, indent=2))


if __name__ == '__main__':
    main()
