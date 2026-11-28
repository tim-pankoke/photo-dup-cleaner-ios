import PhotoDupCleanerCore
import SwiftUI

/// The app's screen: the Scan's status at the top, with the Scan button.
/// Before the first Scan, an empty state offers the Scan instead.
struct ClustersView: View {
  let model: LibraryModel

  var body: some View {
    NavigationStack {
      Group {
        if model.scanState == .idle {
          ContentUnavailableView {
            Label("No Clusters Yet", systemImage: "square.stack.3d.up")
          } description: {
            Text("Scan your library to find the Photos that show the same thing.")
          } actions: {
            ScanButton(model: model)
          }
        } else {
          List {
            Section {
              ScanStatus(model: model)
            }
          }
        }
      }
      .navigationTitle("Clusters")
    }
  }
}

/// A running Scan's progress, or, once it is complete, how many Photos it
/// analyzed and the button for the next one.
private struct ScanStatus: View {
  let model: LibraryModel

  var body: some View {
    if model.scanState == .running {
      VStack(alignment: .leading, spacing: 8) {
        Text("Scanning…")
          .font(.headline)
        if let progress = model.progress {
          ProgressView(value: progress)
          Text("\(model.photosAnalyzed) of \(model.photosInLibrary)")
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(.secondary)
        } else {
          ProgressView()
        }
      }
      .padding(.vertical, 4)
    } else {
      Text("\(model.photosAnalyzed) of ^[\(model.photosInLibrary) Photo](inflect: true) analyzed")
      ScanButton(model: model)
    }
  }
}

private struct ScanButton: View {
  let model: LibraryModel

  var body: some View {
    Button("Scan") {
      Task { await model.scan() }
    }
    .buttonStyle(.borderedProminent)
  }
}
