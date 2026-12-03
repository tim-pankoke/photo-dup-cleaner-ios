import Foundation

extension Bundle {
  /// The app's name as iOS shows it, on the Home Screen and in its alerts,
  /// from the build setting `INFOPLIST_KEY_CFBundleDisplayName`. Every text
  /// of the app that names it reads it here.
  var displayName: String {
    infoPlistText("CFBundleDisplayName")
  }

  /// The text under the key in the Info.plist, or none where it lacks the key.
  func infoPlistText(_ key: String) -> String {
    object(forInfoDictionaryKey: key) as? String ?? ""
  }
}
