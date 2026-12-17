# Contribute to GlassDesk

Start with the [build instructions](README.md#build-from-source). Keep fixes small and explain any change to display placement, capture permissions, or cursor behavior.

## Test a change

1. Run `./build.sh` on an Apple silicon Mac. The self-test checks four desktop positions, invalid targets, both flip directions at 24 points, frame submission, capture settings, and virtual display availability. It does not capture your screen.
2. For a hardware test, quit GlassDesk, connect just one Sidecar display, and move its windows back to your Mac. Run `bash Tests/layout.sh`. This temporarily moves displays and checks the workspace position and restoration. It does not start video.
3. Open the app, start mirroring, and click **Check Clicks**. Check each corner through the glass. Drag a window across the display boundary and back. Verify Stop and Quit restore the display layout.

Include the macOS version, tested paths, and any untested cases in your pull request. Describe the direction of the pointer separately from the appearance of the text.

## Code map

- `Sources/App.swift` manages sessions, authorization, and cleanup.
- `Sources/Controls.swift` builds the panel and shortcut menus.
- `Sources/Desktop.swift` positions displays and projects the captured frames.
- `Sources/Virtual.m` isolates the undocumented virtual display interface.
- `Sources/main.swift` contains the app entry point and hardware-free checks.

By contributing, you agree that your changes may be distributed under the [MIT license](LICENSE).
