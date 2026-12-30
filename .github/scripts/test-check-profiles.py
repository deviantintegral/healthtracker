#!/usr/bin/env python3
"""Fixture test for check-profiles.py, against this repository's xcconfig
files and invented profiles. Run it from anywhere:

    python3 -I .github/scripts/test-check-profiles.py
"""

import pathlib
import plistlib
import subprocess
import sys
import tempfile
import unittest

HERE = pathlib.Path(__file__).resolve().parent
REPOSITORY = HERE.parent.parent
APP = "ca.furrypaws.healthtracker.app"
GROUPS = "com.apple.security.application-groups"
PROTECTION = "com.apple.developer.default-data-protection"
WIDGET_GROUP = "group.ca.furrypaws.healthtracker.widgets"
WATCH_GROUP = "group.ca.furrypaws.healthtracker.watch"


def profiles():
    """A valid set, as entitlements by secret name."""

    def ios(bundle_id, group, **more):
        return {"application-identifier": f"TEAM123456.{bundle_id}", GROUPS: [group], **more}

    def mac(bundle_id):
        # A Mac profile can list the team's wildcard too.
        return {
            "com.apple.application-identifier": f"TEAM123456.{bundle_id}",
            GROUPS: [WIDGET_GROUP, "TEAM123456.*"],
        }

    return {
        "PROFILE_IOS_APP": ios(APP, WIDGET_GROUP),
        "PROFILE_IOS_WIDGETS": ios(
            f"{APP}.widgets", WIDGET_GROUP, **{PROTECTION: "NSFileProtectionComplete"}
        ),
        "PROFILE_WATCH_APP": ios(f"{APP}.watchkitapp", WATCH_GROUP),
        "PROFILE_WATCH_WIDGETS": ios(f"{APP}.watchkitapp.widgets", WATCH_GROUP),
        "PROFILE_MAC_APP": mac(APP),
        "PROFILE_MAC_WIDGETS": mac(f"{APP}.widgets"),
    }


class CheckProfilesTests(unittest.TestCase):
    def check(self, entitlements, extra=None):
        with tempfile.TemporaryDirectory() as directory:
            for secret, values in entitlements.items():
                path = pathlib.Path(directory, f"{secret}.plist")
                path.write_bytes(plistlib.dumps({"Name": secret, "Entitlements": values}))
            for name, contents in (extra or {}).items():
                pathlib.Path(directory, name).write_bytes(contents)
            result = subprocess.run(
                [sys.executable, "-I", HERE / "check-profiles.py", directory, REPOSITORY],
                capture_output=True,
                text=True,
                check=False,
            )
        self.assertEqual(result.stderr, "")
        errors = [line for line in result.stdout.splitlines() if line.startswith("::error::")]
        self.assertEqual(result.returncode, 1 if errors else 0)
        return errors

    def test_a_complete_set_passes(self):
        self.assertEqual(self.check(profiles()), [])

    def test_every_problem_is_named_at_once(self):
        broken = profiles()
        # The app's profiles from before the widget existed.
        del broken["PROFILE_IOS_APP"][GROUPS]
        broken["PROFILE_MAC_APP"][GROUPS] = ["TEAM123456.*"]
        del broken["PROFILE_IOS_WIDGETS"][PROTECTION]
        # The watch complications' profile, pasted into the wrong secret.
        broken["PROFILE_MAC_WIDGETS"] = broken["PROFILE_WATCH_WIDGETS"]
        del broken["PROFILE_WATCH_APP"]
        errors = self.check(broken, {"PROFILE_WATCH_WIDGETS.plist": b"not a plist"})

        self.assertEqual(len(errors), 6)
        for error, parts in zip(
            errors,
            (
                ("PROFILE_IOS_APP ", WIDGET_GROUP),
                ("PROFILE_IOS_WIDGETS ", "Data Protection"),
                ("PROFILE_WATCH_APP ", "can't be read"),
                ("PROFILE_WATCH_WIDGETS ", "can't be read"),
                ("PROFILE_MAC_APP ", WIDGET_GROUP),
                ("PROFILE_MAC_WIDGETS ", f"not {APP}.widgets"),
            ),
        ):
            for part in parts:
                self.assertIn(part, error)
            self.assertIn("docs/testflight.md", error)


if __name__ == "__main__":
    unittest.main()
