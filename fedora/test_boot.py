import unittest
from unittest.mock import patch
from tempfile import TemporaryDirectory
from pathlib import Path

import boot

guid = "12345678-1234-1234-abcd-0123456789ab"
report = "BootCurrent: 0001\nBootNext: 0002\n" + "".join(
    f"Boot{i:04X}* Linux\tHD(1,GPT,{guid},0x800,0x1000)/File(\\EFI\\{folder}\\shim.efi)\n"
    for i, folder in enumerate(["ubuntu", "fedora", "arch", "Microsoft", "FEDORA"]))


class BootTest(unittest.TestCase):
    def test_protection(self):
        self.assertEqual(list(boot.candidates(report)), ["0000"])
        self.assertFalse(boot.candidates(report.replace("BootCurrent", "Unknown")))

    @patch("boot.subprocess.run")
    @patch("boot.run")
    @patch('boot.subprocess.check_output', return_value='')
    def test_delete(self, disks, run, command):
        with TemporaryDirectory() as home, patch("boot.Path.home", return_value=Path(home)):
            for answer, state in [("no", report), ("DELETE 0000", report.replace("ubuntu", "other")),
                                  ("DELETE 0000", report)]:
                run.reset_mock()
                run.return_value = state
                with patch("builtins.input", side_effect=["0000", answer]):
                    if state != report:
                        with self.assertRaises(SystemExit):
                            boot.cleanup(report)
                    else:
                        boot.cleanup(report)
                calls = [c for c in run.call_args_list if "-B" in c.args]
                self.assertEqual(len(calls), int(answer != "no" and state == report))

    @patch("boot.windows_esps", return_value=[("/dev/test", "CAFE-1234", guid)])
    @patch("boot.subprocess.run")
    @patch("boot.run")
    def test_menus(self, run, command, scan):
        command.return_value.returncode = 0
        for index, expected in [("0", "CAFE-1234"), ("1", f"guid({guid})")]:
            for existing in ("", boot.WINDOWS):
                run.reset_mock()
                run.side_effect = lambda *args, **kw: ("source $prefix/custom.cfg" if
                    args[-1].endswith("grub.cfg") else existing)
                with patch("builtins.input", side_effect=["/dev/test", index, "APPLY"]):
                    boot.configure()
                writes = [c for c in run.call_args_list if c.args[0] == "tee"]
                self.assertEqual(len(writes), int(not existing))
                if writes:
                    self.assertIn(expected, writes[0].kwargs["data"])


if __name__ == "__main__":
    unittest.main()
