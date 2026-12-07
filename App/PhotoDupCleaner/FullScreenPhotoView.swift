import PhotoDupCleanerCore
import SwiftUI

/// The Photos of a Photo Group full-screen, so that the User compares them
/// and judges details their thumbnails hide: a tap on a Photo on the Photo
/// Group screen shows it. A swipe shows the next or the previous Photo of the
/// Photo Group, in its order, newest first, and ends at its first and its
/// last; dots below the Photo show which of them it shows. Its title says when
/// the Photo shown was taken, and beneath it its resolution; below the dots,
/// a heart where it is a favorite, and its Keep button (`KeepToggle`), which
/// toggles Keep as the Photo's checkmark on the Photo Group screen does, and
/// where the mark stays, an alert says why. It follows the Photo Group as the
/// model groups it now, as the Photo Group screen does (`FollowedPhotoGroup`),
/// so that the Photo Group screen shows the same Keepers once it closes. Its
/// close button returns to the Photo Group screen, and so cancels an Original
/// still loading.
///
/// Its pages are a horizontal scroll view that pages, and not a `TabView`
/// with the page style: on iOS 26, that stops a swipe where it is, between
/// two Photos, each in part, when the content of a page changes while the
/// swipe moves, as when its Original comes, which on the iPhone takes a
/// fraction of a second.
struct FullScreenPhotoView: View {
  /// The identifiers of the Photos of the Photo Group it opened on.
  let opened: PhotoGroup.ID
  let model: LibraryModel
  /// The Photo it shows.
  @State private var shown: Photo.ID
  /// Why the mark of the Photo the User toggled last stayed, while the alert
  /// says so.
  @State private var refusal: KeeperMarkRefusal?
  @Environment(\.dismiss) private var dismiss

  /// The Photo Group opened on, showing the Photo given first.
  init(opened: PhotoGroup.ID, showing photo: Photo.ID, model: LibraryModel) {
    self.opened = opened
    self.model = model
    _shown = State(initialValue: photo)
  }

  var body: some View {
    NavigationStack {
      FollowedPhotoGroup(opened: opened, model: model) { photoGroup in
        pages(of: photoGroup)
      }
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(role: .close) { dismiss() }
        }
      }
    }
    .preferredColorScheme(.dark)
  }

  /// A page for each Photo of the Photo Group, each with its Original and
  /// as large as the screen, and the dots, details and Keep button of the
  /// Photo shown, or of its newest where the Photo shown has left it since
  /// (`photoOrItsNewest(_:)`).
  private func pages(of photoGroup: PhotoGroup) -> some View {
    let shownPhoto = photoGroup.photoOrItsNewest(shown)
    let photos = photoGroup.photos
    return ScrollViewReader { proxy in
      ScrollView(.horizontal) {
        LazyHStack(spacing: 0) {
          ForEach(photos) { photo in
            OriginalPage(photo: photo, model: model)
              .containerRelativeFrame([.horizontal, .vertical])
          }
        }
        .scrollTargetLayout()
      }
      .scrollTargetBehavior(.paging)
      .scrollPosition(id: Binding(get: { shown }, set: { if let photo = $0 { shown = photo } }))
      .scrollIndicators(.hidden)
      // The scroll position alone opens the view on the first Photo where
      // the one tapped is the second, as the second's page is made already,
      // and so counts as in view; and so does a scroll in `onAppear`. Once
      // the pages have appeared, the scroll lands on it.
      .task {
        proxy.scrollTo(shown, anchor: .center)
      }
    }
    .background(.black)
    // So that the page, its details and its Keep button are of one Photo.
    .onChange(of: photoGroup.id) {
      shown = photoGroup.photoOrItsNewest(shown).id
    }
    .navigationTitle(Text(whenTaken: shownPhoto))
    .navigationSubtitle(Text(resolutionOf: shownPhoto))
    .navigationBarTitleDisplayMode(.inline)
    // Below the pages, and not in a toolbar of iOS's, whose buttons show
    // their icon alone, and which VoiceOver reads as not selected whatever
    // the Keep mark.
    .safeAreaInset(edge: .bottom) {
      VStack(spacing: 8) {
        PageDots(
          count: photos.count, current: photos.firstIndex(of: shownPhoto) ?? 0
        ) { page in
          withAnimation { shown = photos[page].id }
        }
        HStack {
          if shownPhoto.isFavorite {
            FavoriteHeart()
              .font(.title2)
          }
          Spacer()
          KeepToggle(
            photo: shownPhoto.id, photoGroup: photoGroup, model: model, refusal: $refusal,
            showsItsName: true
          )
          .font(.title3)
          .buttonStyle(.glass)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("Below the Photo")
      }
      .padding(.top, 8)
    }
    .keeperMarkRefusalAlert($refusal)
  }
}

/// The dots below the Photo, one for each Photo of its Photo Group, which
/// show which of them the full-screen view shows, as iOS draws them on its
/// own pages: VoiceOver reads them as "page 2 of 3", and a tap on them, or a
/// swipe on them up or down with VoiceOver, shows the next or the previous
/// Photo, which `show` is given the position of, from 0.
private struct PageDots: UIViewRepresentable {
  let count: Int
  let current: Int
  let show: (Int) -> Void

  func makeUIView(context: Context) -> UIPageControl {
    let dots = UIPageControl()
    dots.addTarget(
      context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)
    return dots
  }

  func updateUIView(_ dots: UIPageControl, context: Context) {
    context.coordinator.show = show
    dots.numberOfPages = count
    dots.currentPage = current
  }

  func makeCoordinator() -> Coordinator {
    Coordinator(show: show)
  }

  /// Hands the page the User chose on the dots to `show`.
  @MainActor
  final class Coordinator: NSObject {
    var show: (Int) -> Void

    init(show: @escaping (Int) -> Void) {
      self.show = show
    }

    @objc func changed(_ dots: UIPageControl) {
      show(dots.currentPage)
    }
  }
}

/// A Photo's Original, fitted to the screen on black, which the model loads
/// once the page appears, with network access allowed, so that iOS fetches it
/// from iCloud Photos where the iPhone lacks it, and until it comes the page
/// shows its progress. Where none comes, as for a Photo deleted since the
/// Scan, or one only in iCloud Photos while the iPhone is offline, the
/// progress ends and the page says that the photo did not load. A page
/// swiped away cancels an Original still loading, and loads it again once it
/// shows again.
private struct OriginalPage: View {
  let photo: Photo
  let model: LibraryModel
  @State private var original = Loading.inProgress

  /// What came of loading the Original so far.
  private enum Loading {
    case inProgress
    case came(CGImage)
    case noneCame
  }

  var body: some View {
    Group {
      switch original {
      case .inProgress:
        ProgressView("Loading the photo…")
      case .came(let image):
        Image(image, scale: 1, label: Text("Photo"))
          .resizable()
          .scaledToFit()
          .accessibilityIdentifier("Original")
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      case .noneCame:
        ContentUnavailableView(
          "Photo Not Loaded", systemImage: "photo.badge.exclamationmark",
          description: Text("This photo did not load."))
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .task(id: photo.id) {
      let loaded = await model.original(of: photo)
      // Swiped away or closed while it loaded: the page is gone.
      guard !Task.isCancelled else { return }
      original = loaded.map(Loading.came) ?? .noneCame
    }
  }
}
