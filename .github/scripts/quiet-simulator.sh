#!/bin/bash
# Stops simulator daemons the tests don't use and that keep a freshly
# booted simulator busy. Run it straight after `simctl boot`, before
# waiting for the boot to finish.
#
# Usage: quiet-simulator.sh UDID
#
# It waits (up to 60 s) for the simulator's launchd to answer, then boots
# each job out with `launchctl bootout`. A job that's missing or already
# stopped is skipped. It never fails the step. The jobs come back on the
# next boot.
#
# Why: measured on a Mac VM over the first 10 minutes after booting a
# freshly erased iPhone 17 simulator (iOS 27.2), this cut the CPU time used
# from 1462 s to 606 s. Afterwards the simulator idled at about 2 % CPU
# instead of 50-60 %.
#   - apsd (push notifications) never connects in a simulator without an
#     Apple account. It logs so much that the simulator's diagnosticd,
#     which forwards every log message to the host as JSON, and the host's
#     diagnosticd used about 60 % of a core between them, for as long as
#     the simulator ran. Booting out apsd alone took both to 0 %.
#   - chronod renders every system widget's timeline after the first boot
#     (Health, Fitness, Calendar, Safari, News and more). The app has no
#     widgets.
#   - siriactionsd (Shortcuts) runs BackgroundShortcutRunner and
#     intents_helper after a first boot. On CI they were still the top CPU
#     users 30 minutes later, while a launch failed (run 47638645969).
#     Stopping it too took the 10 minutes after boot to 521 s.
#   - The rest are Apple Intelligence, Spotlight-suggestion, Siri
#     suggestion, App Store engagement, iCloud Mail and photo/media
#     analysis daemons that start work after a first boot.
# The app's tests use none of these: it only uses local notifications
# (push needs the CloudKit build). SiriTests drive Siri's in-app route with
# the SIRI_NEW_FOOD environment variable, and the intents and Spotlight
# indexing are tested in the HealthIntents package; no UI test runs a
# shortcut or searches Spotlight.
# The lock-screen poster extensions (PosterBoard, launched by SpringBoard)
# still render once after a first boot, for about 2 minutes on a Mac VM.

set -u
udid="$1"
jobs=(
  com.apple.apsd
  com.apple.chronod
  com.apple.amsengagementd
  com.apple.icloudmailagent
  com.apple.intelligenceflowd
  com.apple.mediaanalysisd
  com.apple.photoanalysisd
  com.apple.spotlightknowledged
  com.apple.spotlightknowledged.updater
  com.apple.suggestd
  com.apple.textunderstandingd
  com.apple.siriactionsd
)

ready=0
for _ in $(seq 60); do
  if xcrun simctl spawn "$udid" launchctl list >/dev/null 2>&1; then
    ready=1
    break
  fi
  sleep 1
done
if [ "$ready" = 0 ]; then
  echo "quiet-simulator: the simulator's launchd didn't answer within 60 s; nothing stopped"
  exit 0
fi

for job in "${jobs[@]}"; do
  if xcrun simctl spawn "$udid" launchctl bootout "system/$job" >/dev/null 2>&1; then
    echo "quiet-simulator: stopped $job"
  else
    echo "quiet-simulator: $job wasn't running"
  fi
done
exit 0
