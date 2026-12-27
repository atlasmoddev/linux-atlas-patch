"""Offline tests. Optional ATLAS_STOCK points to a local Steam executable for integration."""
import contextlib
import hashlib
import io
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

import atlas_patch as app


class ReleaseTests(unittest.TestCase):
    def test_recipe(self):
        rows = sorted(app.edits())
        self.assertEqual(len(rows), 20)
        self.assertEqual(len(app.SECTION), 1731)
        self.assertEqual(sum(len(data) for _, data in rows), 1911)
        prev = app.BASE
        for site, data in rows:
            self.assertGreaterEqual(site, prev)
            prev = site + len(data)
            self.assertLessEqual(prev, app.BASE + app.SIZE)

    def test_download_checksum(self):
        path = Path(app.__file__)
        sha = hashlib.sha256(path.read_bytes()).hexdigest()
        self.assertEqual(path.with_suffix(".py.sha256").read_text().strip(), sha + "  atlas_patch.py")

    def test_native_member_encoding(self):
        for name in ("whisper_arg", "yell_arg"):
            self.assertEqual(app.SYMBOLS[name] & 1, 0)


@unittest.skipUnless(sys.platform == "linux", "Linux filesystem semantics")
class InstallTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="atlas release test ")
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.stock = self.root / app.SERVER
        self.stock.parent.mkdir(parents=True)
        self.out = self.stock.with_name(app.OUTPUT)
        self.data = b"synthetic file"
        self.stock.write_bytes(self.data)
        self.enter = contextlib.ExitStack()
        self.addCleanup(self.enter.close)
        self.enter.enter_context(contextlib.redirect_stdout(io.StringIO()))

    def small_fixture(self):
        # Exercise filesystem behavior without a Steam installation.
        self.enter.enter_context(patch.multiple(
            app, SIZE=len(self.data), STOCK=hashlib.sha256(self.data).hexdigest(),
            PATCHED=hashlib.sha256(self.data.upper()).hexdigest(),
            transform=lambda buf: buf.__setitem__(slice(None), buf.upper())))

    def test_wrong_size(self):
        with self.assertRaises(ValueError):
            app.run("apply", self.root)
        self.assertFalse(self.out.exists())
        self.assertEqual(self.stock.read_bytes(), self.data)

    def test_wrong_hash_even_optimized(self):
        with self.stock.open("wb") as f:
            f.truncate(app.SIZE)
        proc = subprocess.run([sys.executable, "-OB", app.__file__, "apply", self.root],
                              text=True, capture_output=True)
        self.assertNotEqual(proc.returncode, 0)
        self.assertIn("Unsupported file", proc.stderr)
        self.assertFalse(self.out.exists())

    def test_existing_output(self):
        self.small_fixture()
        self.out.write_bytes(b"x" * len(self.data))
        with self.assertRaises(ValueError):
            app.run("apply", self.root)
        self.assertEqual(self.out.read_bytes(), b"x" * len(self.data))

    def test_output_symlink(self):
        self.small_fixture()
        self.out.symlink_to(self.stock)
        with self.assertRaises(ValueError):
            app.run("apply", self.root)
        self.assertTrue(self.out.is_symlink())
        self.assertEqual(self.stock.read_bytes(), self.data)

    def test_stock_symlink(self):
        self.small_fixture()
        actual = self.stock.with_name("other")
        self.stock.rename(actual)
        self.stock.symlink_to(actual)
        with self.assertRaises(ValueError):
            app.run("apply", self.root)
        self.assertFalse(self.out.exists())

    def test_concurrent_target(self):
        self.small_fixture()
        self.out.write_bytes(b"someone else's file")
        with self.assertRaises(FileExistsError):
            app.publish(self.out, self.data.upper())
        self.assertEqual(self.out.read_bytes(), b"someone else's file")
        self.assertEqual(set(self.out.parent.iterdir()), {self.stock, self.out})

    def test_bad_payload_cleanup(self):
        self.small_fixture()
        with self.assertRaises(ValueError):
            app.publish(self.out, self.data)
        self.assertEqual(list(self.out.parent.iterdir()), [self.stock])

    def check_install(self):
        before = self.stock.stat()
        app.run("check", self.root)
        self.assertFalse(self.out.exists())
        app.run("apply", self.root)
        first = self.out.stat()
        self.assertEqual(stat.S_IMODE(first.st_mode), 0o700)
        self.assertEqual(first.st_nlink, 1)
        app.run("verify", self.root)
        app.run("apply", self.root)
        self.assertEqual(self.out.stat().st_ino, first.st_ino)
        self.assertEqual(self.out.stat().st_mtime_ns, first.st_mtime_ns)
        self.assertEqual(self.stock.stat().st_mtime_ns, before.st_mtime_ns)
        with self.out.open("r+b") as stream:
            first_byte = stream.read(1)[0]
            stream.seek(0)
            stream.write(bytes([first_byte ^ 1]))
        with self.assertRaises(ValueError):
            app.run("verify", self.root)

    def test_repeat_and_corruption(self):
        self.small_fixture()
        self.check_install()

    @unittest.skipUnless(os.environ.get("ATLAS_STOCK"), "set ATLAS_STOCK to test the real Steam build")
    def test_steam_copy(self):
        shutil.copyfile(os.environ["ATLAS_STOCK"], self.stock)
        self.check_install()
        app.verify(self.stock, app.STOCK)

    @unittest.skipUnless(os.environ.get("ATLAS_STOCK"), "requires the pinned Steam image and binutils")
    def test_native_voice_ticks(self):
        shutil.copyfile(os.environ["ATLAS_STOCK"], self.stock)
        app.run("apply", self.root)
        app.verify(self.out, app.PATCHED)
        self.out.rename(self.root / "verified.bin")
        src = Path(__file__).resolve().parent / "src" / "tick_fixture.S"
        sections = dict(dispatch=0x1190E91, handlers=app.START, resolver=0x20C0B20,
                        tick=0xF6E6C9, amount=0x4530CE4, rate=0x4546C48, objects=0x61B9C50,
                        registrar=0x202AFC0, invoke=0x2035796, reader=0x20A8710,
                        make_name=0x1FF4CC0, multicast=0x28EF840)
        addresses = [f"--section-start=.{key}={value:#x}" for key, value in sections.items()]
        for cmd in (["as", "--64", "-o", "ticks.o", src],
                    ["ld", *addresses, *(f"--defsym={k}={v:#x}" for k,v in app.SYMBOLS.items()
                                         if k.endswith(("_arg", "_native"))),
                     "-o", "ticks", "ticks.o"], ["./ticks"]):
            subprocess.run(cmd, cwd=self.root, check=True, timeout=15)


if __name__ == "__main__":
    unittest.main()
