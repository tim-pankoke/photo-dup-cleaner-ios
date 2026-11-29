import Photos
import PhotosUI
import UIKit

/// Presents iOS's picker of the selected Photos over the app's frontmost
/// screen. PhotoKit presents it only while iOS reports limited Access.
///
/// It is the app's one call of PhotoKit outside the PhotoKit adapter
/// (`PhotoKitLibrary.swift`), and it stays apart from the views, beside the
/// adapter. It does not go behind Core's photo library protocol, since it
/// presents UIKit's view controllers, which Core, built for macOS too, cannot
/// name (ADR 0002), and the protocol offers the Access and its request alone.
@MainActor
func presentLimitedLibraryPicker() {
  let scene = UIApplication.shared.connectedScenes
    .compactMap { $0 as? UIWindowScene }
    .first { $0.activationState == .foregroundActive }
  guard var frontmost = scene?.keyWindow?.rootViewController else { return }
  while let presented = frontmost.presentedViewController {
    frontmost = presented
  }
  PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: frontmost)
}
