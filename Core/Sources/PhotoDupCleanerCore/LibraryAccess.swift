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

/// Where the User answers about the app's Access to a library: the alert that
/// asks them for it, and the picker in which they change which Photos they
/// selected for limited Access.
public enum AccessDialogs: Sendable {
  /// iOS's own, for the real library: iOS presents its alert itself while
  /// the app asks, and the app presents the picker with PhotoKit.
  case system
  #if DEBUG
    /// The Stand-ins' own, which the app presents over the in-memory library,
    /// since iOS's answer for the real library alone: its alert while the
    /// model is asking for Access, and its picker.
    case standIn(InMemoryPhotoLibrary)
  #endif
}
