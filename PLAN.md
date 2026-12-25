# BlobCat plan

Native AppKit app, Swift Package, no dependencies, Command Line Tools only (no Xcode).

## Layout
- `Sources/PetCore`  pure logic and pixel art, no AppKit (testable)
- `Sources/BlobCat`  window, rendering, mouse input, system integration
- `Tests/PetCoreTests`  plain executable test runner (no XCTest needed)
- `build.sh`  builds and ad-hoc signs `BlobCat.app`

## Milestone 1: walking pet (review before going further)
- Non-activating transparent panel, always on top
- Click-through: `ignoresMouseEvents` toggled by hit-testing opaque pixels
- Idle, walk, dragged, fall, land
- Floor is the screen's `visibleFrame` bottom (top of Dock, or screen bottom)
- Minimal menu bar item with Quit

## Milestone 2: parallel subagents, one per part
1. Animation: sleep, happy, worried, sulk, celebrate, speech bubble
2. System reactions: battery, 5 min no input, 50 min activity break
3. Menu bar and command line: hide, mute, size, launch at login, quit;
   `pet notify <exit code>`

## Constraints
- No Accessibility or Screen Recording permission. Network only for the opt-in weather
- Under 2% CPU when idle: low tick rate, redraw only on frame change
