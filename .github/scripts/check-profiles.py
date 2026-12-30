#!/usr/bin/env python3
"""Check that the TestFlight provisioning profiles allow what the apps declare.

    python3 -I .github/scripts/check-profiles.py DIRECTORY [REPOSITORY]

DIRECTORY holds each decoded profile as SECRET_NAME.plist, as testflight.yml
writes them. Prints every problem at once, as GitHub annotations, and exits 1
if there is any. It never prints a profile's contents beyond the identifiers
it checks. The App Groups come from the committed xcconfig files, because
uploads don't read Local.xcconfig. Tested by test-check-profiles.py.
"""

import pathlib
import plistlib
import re
import sys

APP = "ca.furrypaws.healthtracker.app"
GROUPS_KEY = "com.apple.security.application-groups"
PROTECTION_KEY = "com.apple.developer.default-data-protection"
STEPS = "steps 2, 4 and 7 of docs/testflight.md"

# Secret, bundle ID, which App Group it needs, whether it needs Data Protection.
PROFILES = (
    ("PROFILE_IOS_APP", APP, "app", False),
    ("PROFILE_IOS_WIDGETS", f"{APP}.widgets", "app", True),
    ("PROFILE_WATCH_APP", f"{APP}.watchkitapp", "watch", False),
    ("PROFILE_WATCH_WIDGETS", f"{APP}.watchkitapp.widgets", "watch", False),
    ("PROFILE_MAC_APP", APP, "app", False),
    ("PROFILE_MAC_WIDGETS", f"{APP}.widgets", "app", False),
)


def release_group(path, setting):
    """The setting's value for Release: its line without a condition."""
    match = re.search(rf"^{setting}\s*=\s*(\S+)\s*$", path.read_text(), re.MULTILINE)
    if not match:
        raise SystemExit(f"::error::{path} doesn't set {setting}.")
    return match.group(1)


def problems(directory, groups):
    for secret, bundle_id, group_name, needs_protection in PROFILES:
        path = directory / f"{secret}.plist"
        try:
            entitlements = plistlib.loads(path.read_bytes())["Entitlements"]
        except (OSError, KeyError, TypeError, ValueError, plistlib.InvalidFileException):
            yield f"{secret} can't be read as a provisioning profile."
            continue
        # The Mac's key has a prefix. The value starts with the team ID.
        identifier = entitlements.get("application-identifier") or entitlements.get(
            "com.apple.application-identifier", ""
        )
        found = identifier.partition(".")[2]
        if found != bundle_id:
            yield f"{secret} is for {found or 'no App ID'}, not {bundle_id}."
            continue
        group = groups[group_name]
        if group not in (entitlements.get(GROUPS_KEY) or []):
            yield (
                f"{secret} doesn't allow the App Group {group}. Turn on App Groups with that "
                f"group for {bundle_id}, then create the profile again."
            )
        if needs_protection and entitlements.get(PROTECTION_KEY) != "NSFileProtectionComplete":
            yield (
                f"{secret} doesn't allow complete Data Protection. Turn on Data Protection "
                f"for {bundle_id}, then create the profile again."
            )


def main(arguments):
    if len(arguments) not in (1, 2):
        raise SystemExit(__doc__)
    repository = pathlib.Path(arguments[1] if len(arguments) == 2 else ".")
    groups = {
        "app": release_group(repository / "Config/AppGroup.xcconfig", "HEALTHTRACKER_APP_GROUP"),
        "watch": release_group(
            repository / "Config/HealthTrackerWatch.xcconfig", "HEALTHTRACKER_WATCH_APP_GROUP"
        ),
    }
    found = list(problems(pathlib.Path(arguments[0]), groups))
    for problem in found:
        print(f"::error::{problem} See {STEPS}.")
    if not found:
        print(f"All {len(PROFILES)} profiles allow what the apps declare.")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
