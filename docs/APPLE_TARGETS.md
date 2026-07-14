# Swift+ Apple Target Setup

Phase 1 currently builds and launches the shared SwiftUI application through the existing iOS app target. The source is organized to stay portable across iPhone, iPad, Apple TV, and macOS:

- SwiftUI adaptive navigation uses `NavigationSplitView`, lists, grids, focusable buttons, dynamic type, and platform system playback controls.
- iPhone and iPad are supported by the existing iOS target.
- macOS is intended through "Designed for iPad" first, with a dedicated Mac Catalyst/native macOS target to be added when signing/team settings are available.
- Apple TV should be a dedicated tvOS target sharing the same source groups. The current source avoids UIKit-only navigation and uses focus-friendly SwiftUI controls.

Build commands used in Phase 1 validate the available iOS simulator target. Do not claim tvOS/macOS simulator validation until those SDK destinations are configured in Xcode.
