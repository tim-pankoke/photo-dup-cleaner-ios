/// How the last Scan ended, as the store keeps it across launches (spec
/// 0002, The Library Model).
public enum ScanOutcome: String, Sendable, Hashable, CaseIterable {
  /// No Scan has run yet, as before the first, and on a store of a version
  /// that kept no outcome. Opening the app analyzes nothing.
  case noneYet
  /// The last Scan analyzed every Photo it could, and grouped them. Each
  /// opening of the app runs a Check.
  case complete
  /// The User cancelled the last Scan. Opening the app analyzes nothing,
  /// until the User starts the next Scan.
  case cancelledByTheUser
  /// The last Scan ended before it was complete, and not by the User's
  /// cancel: a pause ended it as the app left the foreground, or as iOS
  /// ended its continued task while the app was away, or the app ended while
  /// it ran, as when iOS ended it. A running Scan counts so too, until it
  /// ends otherwise. Opening the app resumes it.
  case unfinished
}

/// Where the Library Model keeps the last Scan's outcome, so that it outlives
/// the app.
public protocol ScanOutcomeStore: Sendable {
  /// The outcome kept; none yet where none is kept.
  func scanOutcome() async throws -> ScanOutcome

  /// Keeps the outcome, in place of the one kept before.
  func save(_ outcome: ScanOutcome) async throws
}
