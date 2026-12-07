import SwiftUI
import UIKit

// The app's own look (spec 0006, Colors and Titles): its colors are those of
// the asset catalog Colors.xcassets, each with its light and its dark value,
// of which accent is the app's accent color by build setting, so that iOS
// tints every control with it; every title is in the rounded design of the
// system font. Backgrounds, text, the gray Keep All swipe and iOS's own
// controls, such as the switches, alerts and sheets, keep iOS's colors.

extension View {
  /// Colors a destructive control the app draws, such as a button of the
  /// destructive role in a list, in the app's danger red, in place of the
  /// system red of the role, which follows no tint. iOS's own question before
  /// a Deletion, and the alerts' buttons, keep iOS's red.
  func inDanger() -> some View {
    foregroundStyle(Color(.danger))
  }
}

extension Image {
  /// The SF Symbol named, in the label on accent, as the icon of a swipe
  /// action filled with the accent: a swipe action draws its icon white, and
  /// follows no style, unless its image holds a color of its own, which it
  /// takes in light and in dark.
  static func onAccent(systemName name: String) -> Image {
    guard let symbol = UIImage(systemName: name) else { return Image(systemName: name) }
    return Image(
      uiImage: symbol.withTintColor(
        UIColor(resource: .labelOnAccent), renderingMode: .alwaysOriginal))
  }
}

extension UINavigationBar {
  /// Sets the titles of every navigation bar of the app, large and inline,
  /// on every screen, in the rounded design of the system font, at the text
  /// styles and weights iOS sets them in: the large title at the large
  /// title's style, bold, and the inline title at the headline's, semibold.
  /// So a tab's large title and the inline title it collapses into as its
  /// list scrolls match, and both follow Dynamic Type as iOS's own do: the
  /// bar scales them by their text styles as the User changes the text size,
  /// the inline one up to the size where iOS stops it. An appearance of
  /// UIKit applies to the bars made after it is set, so the app sets it once,
  /// before its first screen shows.
  static func roundTheTitles() {
    let bar = appearance()
    bar.largeTitleTextAttributes = [.font: UIFont.rounded(.largeTitle, bold: true)]
    bar.titleTextAttributes = [.font: UIFont.rounded(.headline)]
  }
}

extension UIFont {
  /// The system font at the text style given, in its rounded design, bold
  /// where asked, which keeps the text style, so that it scales with Dynamic
  /// Type.
  fileprivate static func rounded(_ style: TextStyle, bold: Bool = false) -> UIFont {
    var descriptor = UIFontDescriptor.preferredFontDescriptor(withTextStyle: style)
    if bold, let boldDescriptor = descriptor.withSymbolicTraits(.traitBold) {
      descriptor = boldDescriptor
    }
    return UIFont(descriptor: descriptor.withDesign(.rounded) ?? descriptor, size: 0)
  }
}
