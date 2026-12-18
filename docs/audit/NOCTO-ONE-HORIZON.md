# One Horizon / Един хоризонт, един фокус

Experimental branch only. Audit baseline: `bb53e33015dda0c6a66efc79ca41b61f2ba12d0c`.
This is not a product approval or a snapshot reference. Night Pass, the local catalogue,
the main branch, existing snapshots and existing quality gates are not part of this experiment.

For local review, launch the Debug NOCTO scheme with `--one-horizon` in Xcode.
Remove it to use the control layout. The experiment is never enabled in release builds.
The paired UI tests also accept capture-only flags: `--horizon-journey` pins a fixture date,
unbrands the journey, and points Home → Map at the same featured venue in both renditions;
`--horizon-mono` sets app saturation to zero (not the iOS colour-filter setting);
`--horizon-reduce-motion` injects the in-app no-animation condition (not the iOS system preference).
Maximum Dynamic Type is supplied by the existing simulator launch override.

The capture workflow uses the same binary and simulator for both renditions and starts no second
simulator. It records Home → Map → Detail → Back for each mode, with raw PNGs and recordings.
Normal-size runs deliberately pan the map before drilling down. The test compares centre and span
on return, plus the same venue name and 22:45. AX5 runs verify the route, camera return and
navigation geometry without assuming the map retains enough area for the same drag gesture.
Live Apple map tiles can differ; no external data is rewritten to get better screenshots.
