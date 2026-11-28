# The logic is a Swift package behind a thin app target

The app's logic lives in the Swift package `Core/`, and the Xcode project in `App/` holds only a thin app target and its UI tests, whose folders are synchronized with their targets. We chose this for the pipeline's sake: agents add files in parallel worktrees and merge through `resolve-conflicts`, and a project file that lists every source file conflicts on nearly every merge and cannot be merged by hand reliably. With synchronized folders the project file holds no file list, so a new file never touches it. The package also lets `swift test` check the logic on the Mac in seconds, without a simulator.

## Considered Options

- **XcodeGen**, with the project generated from a `project.yml` and ignored by git: rejected. It solves the conflicts too, but adds a tool to install and pin on every machine and in CI, where Xcode alone is enough.
- **Tuist**: rejected for the same reason, with more to learn and more to pin.
- **One app target that holds everything**: rejected. Synchronized folders would still spare the conflicts, but every unit test would need a simulator, and nothing would keep the logic apart from the views.

## Consequences

- `project.pbxproj` was written by hand, in the format Xcode 16 introduced (`objectVersion` 77, `PBXFileSystemSynchronizedRootGroup`). It changes only for a build setting, a target or a package.
- Code the package holds must build for macOS as well as iOS, since `swift test` runs it on the Mac. What needs an iOS-only framework stays in the app target, behind a protocol the package defines; the photo library will be the first such seam.
- Logic in the app target is a review finding: a view binds, the package decides.
