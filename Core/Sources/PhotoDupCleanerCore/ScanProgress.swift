import Foundation

/// How far a running Scan has come, as the Live Activity of its continued
/// task shows it (spec 0002, The Scan in the background): the Photos the Scan
/// is done with, of the library's. Only a Scan that has read the library has
/// one, since only then does it know how many Photos there are; none is made
/// up before.
public struct ScanProgress: Sendable, Hashable {
  /// The Live Activity's title, whatever the progress.
  public static let title = "Looking through your photos"

  /// How many of the library's Photos the Scan is done with: those it
  /// analyzed, or found up to date, and those it could not analyze
  /// (`LibraryModel.photosDone`), as the spec reports progress, in Photos
  /// complete. The subtitle counts them as the Live Activity's bar does, and
  /// as the screen's bar does, so that both read "8,000 of 8,000" once the
  /// Scan is complete; the screen's "n of m photos checked" counts those
  /// analyzed alone, beside "12 photos could not be checked".
  public let photosDone: Int
  /// How many Photos the library holds, as the Scan read it.
  public let photosInLibrary: Int

  public init(photosDone: Int, of photosInLibrary: Int) {
    self.photosDone = photosDone
    self.photosInLibrary = photosInLibrary
  }

  /// The Live Activity's subtitle, "3,000 of 8,000", with the digits grouped
  /// as the locale given groups them: the User's, unless a test gives one.
  public func subtitle(locale: Locale = .autoupdatingCurrent) -> String {
    let count = IntegerFormatStyle<Int>(locale: locale)
    return "\(photosDone.formatted(count)) of \(photosInLibrary.formatted(count))"
  }
}
