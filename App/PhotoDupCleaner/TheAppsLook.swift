import SwiftUI
import UIKit

// The app's own look (spec 0006, Colors and Titles): its colors are those of
// the asset catalog Colors.xcassets, each with its light and its dark value,
// of which accent is the app's accent color by build setting, so that iOS
// tints every control with it; every title is in the rounded design of the
// system font. Backgrounds, text, the gray Keep All swipe and iOS's own
// controls, such as the switches, alerts and sheets, keep iOS's colors.

/// A fill of the app's own, with the label on it, which come as a pair
/// (spec 0006, Labels on a fill): white on each in light, and in dark, where
/// the lighter fill would not hold 4.5:1 against white, a dark label of its
/// own; and on the yellow of the Celebrations, the same in light and dark,
/// a dark checkmark in both. What the app fills with one takes its label with
/// it: a button through `buttonStyle(_:filledWith:)`, a swipe action as a
/// `FilledSwipeAction`, the Keep mark of a Keeper, a checkmark on keep, and
/// the burst of a Celebration, a checkmark on its disc (`Celebration`).
enum Fill {
  /// The app's accent: Find Similar Photos, Open Settings, Done and the
  /// Done swipe.
  case accent
  /// The circle of the Keep mark of a Keeper.
  case keep
  /// The Delete button of the Reviewed tab.
  case danger
  /// The burst of a Celebration, its rays and its disc: the sun of the
  /// app's icon.
  case celebration

  /// The fill's color, in light and in dark.
  var color: Color {
    switch self {
    case .accent: .accentColor
    case .keep: Color(.keep)
    case .danger: Color(.danger)
    case .celebration: Color(.celebration)
    }
  }

  /// The color of a label on the fill, in light and in dark.
  var label: Color {
    Color(labelResource)
  }

  /// The asset of the label on the fill.
  fileprivate var labelResource: ColorResource {
    switch self {
    case .accent: .labelOnAccent
    case .keep: .labelOnKeep
    case .danger: .labelOnDanger
    case .celebration: .labelOnCelebration
    }
  }
}

extension View {
  /// Sets the style of the buttons in the view to the prominent style given,
  /// such as `.borderedProminent` or `.glassProminent`, filled with the fill
  /// given, and their labels in the label on it, in place of the white label
  /// the prominent styles draw on any fill.
  func buttonStyle<Style: PrimitiveButtonStyle>(
    _ style: Style, filledWith fill: Fill
  ) -> some View {
    buttonStyle(FilledButtonStyle(prominent: style, fill: fill))
  }

  /// Colors a destructive control the app draws, such as a button of the
  /// destructive role in a list, in the app's danger red, in place of the
  /// system red of the role, which follows no tint, while it can be tapped.
  /// While it waits, disabled, iOS draws it as it draws a disabled button,
  /// without the red, as before spec 0006. iOS's own question before a
  /// Deletion, and the alerts' buttons, keep iOS's red.
  func inDanger() -> some View {
    modifier(InDanger())
  }
}

/// The prominent style given, filled with the fill given, with the label on
/// it (`buttonStyle(_:filledWith:)`).
private struct FilledButtonStyle<Prominent: PrimitiveButtonStyle>: PrimitiveButtonStyle {
  let prominent: Prominent
  let fill: Fill

  func makeBody(configuration: Configuration) -> some View {
    Button(role: configuration.role) {
      configuration.trigger()
    } label: {
      configuration.label.foregroundStyle(fill.label)
    }
    .buttonStyle(prominent)
    .tint(fill.color)
  }
}

/// The danger red of `inDanger()`, while the control can be tapped: a color
/// set on a label wins over the look iOS gives a disabled button, and would
/// keep it red while it waits.
private struct InDanger: ViewModifier {
  @Environment(\.isEnabled) private var isEnabled

  func body(content: Content) -> some View {
    if isEnabled {
      content.foregroundStyle(Color(.danger))
    } else {
      content
    }
  }
}

/// A swipe action filled with the fill given, with its SF Symbol in the
/// label on it: a swipe action draws its icon white, and follows no style,
/// unless its image holds a color of its own, which it takes in light and in
/// dark.
struct FilledSwipeAction: View {
  let title: LocalizedStringKey
  let systemImage: String
  let fill: Fill
  let action: @MainActor () -> Void

  var body: some View {
    Button(action: action) {
      Label {
        Text(title)
      } icon: {
        icon
      }
    }
    .tint(fill.color)
  }

  /// The SF Symbol in the label on the fill.
  private var icon: Image {
    guard let symbol = UIImage(systemName: systemImage) else {
      return Image(systemName: systemImage)
    }
    return Image(
      uiImage: symbol.withTintColor(
        UIColor(resource: fill.labelResource), renderingMode: .alwaysOriginal))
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
