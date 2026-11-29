import PhotoDupCleanerCore
import Photos
import PhotosUI
import SwiftUI
import UIKit

/// The screen under denied or restricted Access: why nothing can be scanned,
/// and the button that opens the app's page in Settings, where the User can
/// change it. It offers no Scan.
struct NoAccessView: View {
  @Environment(\.openURL) private var openURL

  var body: some View {
    ContentUnavailableView {
      Label("No Access to Photos", systemImage: "lock.rectangle.stack")
    } description: {
      Text(
        "Photo Dup Cleaner cannot scan anything without access to your photos. "
          + "You can change this in Settings.")
    } actions: {
      Button("Open Settings") {
        if let settings = URL(string: UIApplication.openSettingsURLString) {
          openURL(settings)
        }
      }
      .buttonStyle(.borderedProminent)
    }
  }
}

/// The line above the Clusters under limited Access: that a Scan reads only
/// the Photos the User selected, with the button to change which.
struct LimitedAccessNote: View {
  let model: LibraryModel

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Label(
        "Limited access: only the Photos you selected are scanned.",
        systemImage: "photo.badge.checkmark")
      ChangeSelectedPhotosButton(model: model)
        .fontWeight(.semibold)
    }
    .font(.subheadline)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// The button that presents the picker in which the User changes which
/// Photos they selected: iOS's for the real library, the Stand-ins' over
/// theirs.
private struct ChangeSelectedPhotosButton: View {
  let model: LibraryModel
  @State private var picksOnTheStandIns = false

  var body: some View {
    Button("Change Selected Photos") {
      switch model.accessDialogs {
      case .system: presentLimitedLibraryPicker()
      #if DEBUG
        case .standIn: picksOnTheStandIns = true
      #endif
      }
    }
    #if DEBUG
      .sheet(isPresented: $picksOnTheStandIns) {
        if case .standIn(let library) = model.accessDialogs {
          StandInPicker(library: library)
        }
      }
    #endif
  }
}

/// Presents iOS's picker of the selected Photos over the app's frontmost
/// screen. PhotoKit presents it only while iOS reports limited Access.
@MainActor
private func presentLimitedLibraryPicker() {
  let scene = UIApplication.shared.connectedScenes
    .compactMap { $0 as? UIWindowScene }
    .first { $0.activationState == .foregroundActive }
  guard var frontmost = scene?.keyWindow?.rootViewController else { return }
  while let presented = frontmost.presentedViewController {
    frontmost = presented
  }
  PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: frontmost)
}
