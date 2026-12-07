import PhotoDupCleanerCore
import SwiftUI
import UIKit

/// The screen under denied or restricted Access: that the app cannot find
/// similar photos without it, and the button that opens the app's page in
/// Settings, where the User can change it, filled with the app's accent,
/// with the label on accent on it (spec 0006, Colors). It offers no Scan.
struct NoAccessView: View {
  @Environment(\.openURL) private var openURL

  var body: some View {
    ContentUnavailableView {
      Label("No Access to Photos", systemImage: "lock.rectangle.stack")
    } description: {
      Text(
        "\(Bundle.main.displayName) cannot find similar photos without access to your photos. "
          + "You can change this in Settings.")
    } actions: {
      Button("Open Settings") {
        if let settings = URL(string: UIApplication.openSettingsURLString) {
          openURL(settings)
        }
      }
      .buttonStyle(.borderedProminent, filledWith: .accent)
    }
  }
}

/// The line above the Photo Groups under limited Access: that a Scan reads
/// only the Photos the User selected, with the button that presents the
/// picker in which they change which.
struct LimitedAccessNote: View {
  @Environment(\.changeSelectedPhotos) private var changeSelectedPhotos

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Label(
        "Limited access: \(Bundle.main.displayName) looks through only the photos you selected.",
        systemImage: "photo.badge.checkmark")
      Button("Change Selected Photos") {
        changeSelectedPhotos()
      }
      .fontWeight(.semibold)
    }
    .font(.subheadline)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// Presents the picker in which the User changes which Photos they selected
/// for limited Access, as `OpenURLAction` opens a URL. It is iOS's picker
/// over the real library, unless the app runs on the Stand-ins, which put
/// their own in its place (`StandInAccessDialogs.swift`).
struct ChangeSelectedPhotosAction: Sendable {
  private let present: @MainActor @Sendable () -> Void

  init(_ present: @escaping @MainActor @Sendable () -> Void) {
    self.present = present
  }

  @MainActor func callAsFunction() {
    present()
  }
}

extension EnvironmentValues {
  @Entry var changeSelectedPhotos = ChangeSelectedPhotosAction {
    presentLimitedLibraryPicker()
  }
}
