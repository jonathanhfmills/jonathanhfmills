# Add Android Wear OS support

Issue: [HellFireAE/aw-android-adb#1](https://github.com/HellFireAE/aw-android-adb/issues/1)

> Stub scaffolded by track-sync. Run /conductor:conductor-new-track to write the real spec.

## Issue body

## Summary
Add support for syncing ActivityWatch data from Wear OS devices (smartwatches).

## Context
Currently `aw-android-adb` syncs activity data from Android phones via ADB. Wear OS devices (e.g., Pixel Watch, Galaxy Watch) run a variant of Android and are also accessible via ADB, but may have different paths, package names, or data formats.

## Desired Behavior
- Detect connected Wear OS devices alongside phones
- Sync ActivityWatch buckets from Wear OS (if an AW watcher exists for Wear OS)
- Handle Wear OS-specific differences (screen size categories, sensor data, health/fitness activity types)

## Open Questions
- Is there an existing ActivityWatch watcher for Wear OS, or would one need to be built?
- What Wear OS-specific data would be valuable to capture? (wrist gestures, heart rate context, notification interactions)
- Should Wear OS sync be a separate bucket or merged with phone data?
