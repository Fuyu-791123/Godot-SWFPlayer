"""From project root: python -m unittest discover -s tests -p inspect_test.py"""
from pathlib import Path
import unittest
import zlib
from tools.inspect_swf import descriptor, inspect


class InspectTest(unittest.TestCase):
    def test_movies(self):
        for name, count in [('paint', 2), ('effects', 3), ('satellite', 120), ('orbit', 96)]:
            info = inspect(Path('examples', name+'.swf').read_bytes())
            self.assertEqual(info['stage_px'], [600, 380])
            self.assertEqual(info['frames'], count)
            self.assertFalse(info['scripts'])
            self.assertFalse(info['other_unhandled_tags'])

    def test_marker_only(self):
        # Synthetic tag payload, no executable ABC. This tests hints, not AIR execution.
        marker = b'flash.desktop\0NativeApplication'
        tag = (82*64 + len(marker)).to_bytes(2, 'little') + marker
        body = b'\x08\x00\x00\x18\x01\x00' + tag + bytes(2)
        f = b'CWS\x09' + (8+len(body)).to_bytes(4, 'little') + zlib.compress(body)
        self.assertEqual(inspect(f)['scripts'], {'DoABC': 1})
        self.assertIn('NativeApplication', inspect(f)['possible_air_strings'])
        for bad in [f[:-2], f[:4]+bytes(4)+f[8:], b'ZWS'+f[3:]]:
            with self.assertRaises(ValueError):
                inspect(bad)

    def test_descriptor(self):
        xml = b"""<application xmlns="http://ns.adobe.com/air/application/33.1">
        <initialWindow><content>main.swf</content></initialWindow>
        <extensions><extensionID>example.native</extensionID></extensions></application>"""
        self.assertEqual(descriptor(xml), {'entry': 'main.swf', 'extensions': ['example.native']})
        with self.assertRaises(ValueError):
            descriptor(b'<application/>')


if __name__ == '__main__':
    unittest.main()
