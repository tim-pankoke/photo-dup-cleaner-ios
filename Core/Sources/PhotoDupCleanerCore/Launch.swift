import Foundation

extension LibraryModel {
  /// The model the app runs on, chosen by its launch arguments. Debug builds
  /// know three, which UI tests pass; release builds ignore them all:
  ///
  /// - `--stand-ins <fixture>` runs the app on the Stand-ins of ADR 0003: the
  ///   in-memory library of the Fixture named, at the Fixture's pace, and the
  ///   Stand-in analyzer.
  /// - `--hold-after <n>` holds the Scan of the Stand-ins once it is done
  ///   with n Photos, a whole number from 0 on: the in-memory library hands
  ///   out the thumbnails of the first n Photos, in creation order, at the
  ///   Fixture's pace, and holds back the request of every later Photo until
  ///   its task is cancelled. So the Scan stays running at "n of m", however
  ///   slow the device, until the User cancels it or the app leaves the
  ///   foreground, and the Scans after that stop run at the pace. Without
  ///   `--stand-ins`, it holds nothing.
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
          library: InMemoryPhotoLibrary(
            fixture.photos, pace: fixture.pace, holdingAfter: options.holdsAfter),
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
    /// `--hold-after` is the last argument.
    case missingHoldCount
    /// `--hold-after` gives no whole number from 0 on.
    case invalidHoldCount(String)
  }
#endif

/// What the launch arguments ask for. In a release build, nothing.
private struct LaunchOptions {
  var emptiesStore = false
  #if DEBUG
    var fixture: Fixture?
    /// How many Photos the Scan of the Stand-ins is done with before they
    /// hold it; nil where they hold none.
    var holdsAfter: Int?
  #endif

  init(_ arguments: [String]) throws {
    #if DEBUG
      emptiesStore = arguments.contains("--empty-store")
      if let count = try Self.value(of: "--hold-after", in: arguments, missing: .missingHoldCount) {
        guard let held = Int(count), held >= 0 else {
          throw LaunchArgumentError.invalidHoldCount(count)
        }
        holdsAfter = held
      }
      if let name = try Self.value(of: "--stand-ins", in: arguments, missing: .missingFixture) {
        guard let fixture = Fixture.named(name) else {
          throw LaunchArgumentError.unknownFixture(name)
        }
        self.fixture = fixture
      }
    #endif
  }

  #if DEBUG
    /// The argument after the flag, nil without the flag. It throws
    /// `missing` where the flag is the last argument.
    private static func value(
      of flag: String, in arguments: [String], missing: LaunchArgumentError
    ) throws -> String? {
      guard let index = arguments.firstIndex(of: flag) else { return nil }
      guard index + 1 < arguments.endIndex else { throw missing }
      return arguments[index + 1]
    }
  #endif
}
