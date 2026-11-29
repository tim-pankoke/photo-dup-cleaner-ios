import PhotoDupCleanerCore
import SwiftUI

/// A Photo full-screen, so that the User can judge details its thumbnail
/// hides: its Original, fitted to the screen on black, with its size in
/// pixels below it. A long press on the Photo in the Cluster screen's grid
/// shows it (`showsFullScreenOnLongPress(_:model:)`). The model loads the
/// Original with network access allowed, so that iOS fetches it from iCloud
/// Photos where the iPhone lacks it, and until it comes the view shows its
/// progress; where none comes, it says so. Its close button returns to the
/// Cluster screen, and so cancels an Original still loading.
struct FullScreenPhotoView: View {
  let photo: Photo
  let model: LibraryModel
  @Environment(\.dismiss) private var dismiss
  @State private var original = Loading.inProgress

  /// What came of loading the Original so far.
  private enum Loading {
    case inProgress
    case came(CGImage)
    case noneCame
  }

  var body: some View {
    NavigationStack {
      Group {
        switch original {
        case .inProgress:
          ProgressView("Loading the Original…")
        case .came(let image):
          Image(image, scale: 1, label: Text("Original"))
            .resizable()
            .scaledToFit()
            .accessibilityIdentifier("Original")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom) {
              Text(PixelSize(width: image.width, height: image.height).text)
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
            }
        case .noneCame:
          ContentUnavailableView(
            "No Original", systemImage: "icloud.slash",
            description: Text(
              "This Photo's Original came neither from the iPhone nor from iCloud Photos."))
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(.black)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(role: .close) { dismiss() }
        }
      }
    }
    .preferredColorScheme(.dark)
    .task {
      let loaded = await model.original(of: photo)
      // Closed while it loaded: the view is gone.
      guard !Task.isCancelled else { return }
      original = loaded.map(Loading.came) ?? .noneCame
    }
  }
}

extension View {
  /// Shows the Photo full-screen on a long press on the view
  /// (`FullScreenPhotoView`).
  func showsFullScreenOnLongPress(_ photo: Photo, model: LibraryModel) -> some View {
    modifier(FullScreenOnLongPress(photo: photo, model: model))
  }
}

private struct FullScreenOnLongPress: ViewModifier {
  let photo: Photo
  let model: LibraryModel
  @State private var isShown = false

  func body(content: Content) -> some View {
    content
      .onLongPressGesture { isShown = true }
      .fullScreenCover(isPresented: $isShown) {
        FullScreenPhotoView(photo: photo, model: model)
      }
  }
}

extension PixelSize {
  /// "4032 × 3024": the size as the screens show it, width first.
  var text: String {
    "\(width) × \(height)"
  }
}
