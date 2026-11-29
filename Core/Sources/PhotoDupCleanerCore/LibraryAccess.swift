/// What the User lets the app read of the photo library, as iOS reports it.
/// A Scan reads the library only with full or limited Access.
public enum LibraryAccess: Sendable, Hashable {
  /// The app has not yet asked the User, which it does with the first Scan.
  case notYetAsked
  /// Every Photo of the library.
  case full
  /// Only the Photos the User selected in iOS's picker, which they change
  /// there again.
  case limited
  /// The User refused the app any Photo. They can change it in Settings.
  case denied
  /// Something other than the User, such as Screen Time, keeps the app from
  /// the library, and the app cannot ask for it.
  case restricted

  /// The Access where iOS reports a status the app does not know, as one a
  /// later iOS may add: denied, so that a Scan reads nothing, and the screen
  /// sends the User to Settings, where they can grant full Access.
  public static let ofAnUnknownStatus = LibraryAccess.denied

  /// Whether a Scan reads the library under this Access: under full or
  /// limited Access, and under no other. The model, the Stand-ins and the
  /// screen all follow this one rule.
  var letsAScanRead: Bool {
    switch self {
    case .full, .limited: true
    case .notYetAsked, .denied, .restricted: false
    }
  }
}
