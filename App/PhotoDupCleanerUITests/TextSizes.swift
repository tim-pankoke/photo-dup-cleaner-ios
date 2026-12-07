import XCTest

// The text size the UI tests run the app at, which the User sets in
// Settings, and how tall a line of a text style is at a text size: so that a
// test checks that a text follows Dynamic Type.

extension XCUIApplication {
  /// From the next launch on, the app runs at the text size given, as where
  /// the User set it in Settings, in place of the simulator's: UIKit reads it
  /// from the launch argument `-UIPreferredContentSizeCategoryName`.
  @MainActor
  func setTextSize(_ size: UIContentSizeCategory) {
    setLaunchArgument("-UIPreferredContentSizeCategoryName", to: size.rawValue)
  }
}

/// The height of a line of the text style given, at the text size given, in
/// iOS's system font, in points: as tall as a label of it shows.
@MainActor
func lineHeight(of style: UIFont.TextStyle, at size: UIContentSizeCategory) -> CGFloat {
  UIFont.preferredFont(
    forTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: size)
  ).lineHeight
}
