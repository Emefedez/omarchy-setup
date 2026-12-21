import unittest
from unittest.mock import patch

import windows

volume = dict(type="part", path="/dev/test1", size="100G", model=None,
              fstype="ntfs", label="Windows", uuid="ABC", ro=False, mountpoints=[None])


class WindowsTest(unittest.TestCase):
    def test_ineligible(self):
        for change in (dict(fstype="BitLocker"), dict(mountpoints=["/media"]),
                       dict(uuid=None), dict(type="disk")):
            self.assertFalse(windows.available(volume | change))

    def test_mount(self):
        for mode in ("", "WRITE", "cancel"):
            with patch("windows.scan", return_value=[volume]), patch("windows.TARGET") as target, \
                    patch("builtins.input", side_effect=["1", mode, "yes"]), \
                    patch("windows.output", side_effect=["ABC", "ro,nodev"]), \
                    patch("windows.subprocess.run") as run:
                target.is_symlink.return_value = target.is_mount.return_value = False
                target.stat.return_value.st_uid = target.stat.return_value.st_mode = 0
                run.return_value.returncode = 0
                windows.main()
                if mode == "cancel":
                    run.assert_not_called()
                    continue
                args = run.call_args.args[0]
                self.assertEqual(args[:5], ["sudo", "mount", "-t", "ntfs-3g", "-o"])
                self.assertEqual(args[5].split(",")[:2], ["rw" if mode else "ro", "norecover"])
                self.assertEqual(args[6], volume["path"])


if __name__ == "__main__":
    unittest.main()
