// The Stand-ins exist in debug builds only (ADR 0003).
#if DEBUG
  import PhotoDupCleanerCore
  import SwiftUI

  extension View {
    /// Tells the Stand-ins' library each time the app leaves the foreground,
    /// where the app runs on the Stand-ins, so that the library of a Fixture
    /// that changes while the app is away changes then
    /// (`Fixture.photosWhileAway`), as where the User changes it in Photos.
    func standInsFollowTheApp(_ standIns: InMemoryPhotoLibrary?) -> some View {
      modifier(StandInsFollowTheApp(standIns: standIns))
    }
  }

  private struct StandInsFollowTheApp: ViewModifier {
    let standIns: InMemoryPhotoLibrary?
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
      content
        .onChange(of: scenePhase) { _, phase in
          if phase == .background { standIns?.appLeftTheForeground() }
        }
    }
  }
#endif
