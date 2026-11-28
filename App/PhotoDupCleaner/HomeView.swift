import PhotoDupCleanerCore
import SwiftUI

/// The app's first screen. It shows the app's name until spec 0001 gives it
/// something to do.
struct HomeView: View {
  var body: some View {
    Text(AppInfo.name)
      .font(.largeTitle)
      .accessibilityAddTraits(.isHeader)
  }
}

#Preview {
  HomeView()
}
