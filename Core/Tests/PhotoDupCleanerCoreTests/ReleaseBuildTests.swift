// What a release build does with the launch arguments of debug builds.
// `make check` runs these with `swift test -c release`; in a debug build this
// file holds no test.
#if !DEBUG
  import Foundation
  import PhotoDupCleanerCore
  import Testing

  @MainActor @Test func aReleaseBuildIgnoresTheStandInsArgumentAndRunsOnAnEmptyLibrary()
    async throws
  {
    let model = try Launch(
      arguments: ["PhotoDupCleaner", "--stand-ins", "small"], storeDirectory: temporaryDirectory()
    ).model

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 0)
  }

  @MainActor @Test func aReleaseBuildIgnoresTheStandInsArgumentEvenWithAnUnknownFixture() throws {
    _ = try Launch(
      arguments: ["PhotoDupCleaner", "--stand-ins", "unknown"],
      storeDirectory: temporaryDirectory())
  }

  @MainActor @Test func aReleaseBuildIgnoresTheAccessArgumentAndRunsWithFullAccess() throws {
    let model = try Launch(
      arguments: ["PhotoDupCleaner", "--stand-ins", "small", "--access", "denied"],
      storeDirectory: temporaryDirectory()
    ).model

    #expect(model.access == .full)
    #expect(model.canStartScan)
  }

  @MainActor @Test func aReleaseBuildIgnoresTheAccessArgumentEvenWithoutTheStandIns() throws {
    _ = try Launch(
      arguments: ["PhotoDupCleaner", "--access", "unknown"], storeDirectory: temporaryDirectory())
  }

  @MainActor @Test func aReleaseBuildIgnoresTheHoldAfterArgumentEvenWithoutACount() async throws {
    let model = try Launch(
      arguments: ["PhotoDupCleaner", "--stand-ins", "small", "--hold-after"],
      storeDirectory: temporaryDirectory()
    ).model

    await model.scan()

    #expect(model.scanState == .complete)
    #expect(model.photosInLibrary == 0)
  }

  @MainActor @Test func aReleaseBuildIgnoresTheEmptyStoreArgument() async throws {
    let directory = temporaryDirectory()
    try await SwiftDataStore(directory: directory).save([analysis(of: "kept-before")])

    _ = try Launch(
      arguments: ["PhotoDupCleaner", "--empty-store"], storeDirectory: directory)

    #expect(
      try await SwiftDataStore(directory: directory).analyses() == [analysis(of: "kept-before")])
  }
#endif
