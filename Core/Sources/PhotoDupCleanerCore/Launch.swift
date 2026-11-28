import Foundation

extension LibraryModel {
  /// The model the app runs on, chosen by its launch arguments. Debug builds
  /// know two, which UI tests pass; release builds ignore both:
  ///
  /// - `--stand-ins <fixture>` runs the app on the Stand-ins of ADR 0003: the
  ///   in-memory library of the Fixture named, at the Fixture's pace, and the
  ///   Stand-in analyzer.
  /// - `--empty-store` erases the store before the app opens it.
  ///
  /// Without them, the app runs on an empty library. The store lies in
  /// `storeDirectory`, which is its own and kept out of backups
  /// (`SwiftDataStore`): the app's is `PhotoDupCleaner` in Application
  /// Support.
  public static func launching(
    arguments: [String],
    storeDirectory: URL = .applicationSupportDirectory.appending(
      path: "PhotoDupCleaner", directoryHint: .isDirectory)
  ) throws -> LibraryModel {
    let options = try LaunchOptions(arguments)
    let store = try SwiftDataStore(directory: storeDirectory, erasing: options.emptiesStore)
    #if DEBUG
      if let fixture = options.fixture {
        return LibraryModel(
          library: InMemoryPhotoLibrary(fixture.photos, pace: fixture.pace),
          analyzer: StandInAnalyzer(),
          store: store)
      }
    #endif
    return LibraryModel(
      library: EmptyPhotoLibrary(), analyzer: EmptyLibraryAnalyzer(), store: store)
  }
}

#if DEBUG
  public enum LaunchArgumentError: Error, Equatable {
    /// `--stand-ins` is the last argument.
    case missingFixture
    /// `--stand-ins` names no Fixture there is.
    case unknownFixture(String)
  }
#endif

/// What the launch arguments ask for. In a release build, nothing.
private struct LaunchOptions {
  var emptiesStore = false
  #if DEBUG
    var fixture: Fixture?
  #endif

  init(_ arguments: [String]) throws {
    #if DEBUG
      emptiesStore = arguments.contains("--empty-store")
      guard let flag = arguments.firstIndex(of: "--stand-ins") else { return }
      guard flag + 1 < arguments.endIndex else { throw LaunchArgumentError.missingFixture }
      let name = arguments[flag + 1]
      guard let fixture = Fixture.named(name) else {
        throw LaunchArgumentError.unknownFixture(name)
      }
      self.fixture = fixture
    #endif
  }
}
