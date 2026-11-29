import PhotoDupCleanerCore
import SwiftUI

/// The app's screen: the Scan's status at the top, with the Scan button.
/// Before the first Scan, an empty state offers the Scan instead, whose first
/// tap asks for Access. Under limited Access, a line above says so; without
/// Access, the screen explains why nothing can be scanned.
struct ClustersView: View {
  let model: LibraryModel

  var body: some View {
    NavigationStack {
      Group {
        switch model.access {
        case .denied, .restricted:
          NoAccessView()
        case .notYetAsked, .full, .limited:
          if model.scanState == .idle {
            VStack(spacing: 0) {
              if model.access == .limited {
                LimitedAccessNote(model: model)
                  .padding()
                  .background(.background.secondary, in: .rect(cornerRadius: 16))
                  .padding()
              }
              ContentUnavailableView {
                Label("No Clusters Yet", systemImage: "square.stack.3d.up")
              } description: {
                Text("Scan your library to find the Photos that show the same thing.")
              } actions: {
                ScanButton(model: model)
              }
            }
          } else {
            List {
              if model.access == .limited {
                Section {
                  LimitedAccessNote(model: model)
                }
              }
              Section {
                ScanStatus(model: model)
              }
            }
          }
        }
      }
      .navigationTitle("Clusters")
    }
    #if DEBUG
      .standInAccessAlert(model: model)
    #endif
  }
}

/// A running Scan's progress and its cancel button; a paused or cancelled
/// Scan's state and how many Photos are analyzed; once a Scan is complete,
/// how many Photos it analyzed. Below them, the Scan button.
private struct ScanStatus: View {
  let model: LibraryModel

  var body: some View {
    switch model.scanState {
    case .running:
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
      Button("Cancel", role: .cancel) {
        model.cancel()
      }
    case .paused:
      StoppedScan(title: "Scan Paused", model: model)
    case .cancelled:
      StoppedScan(title: "Scan Cancelled", model: model)
    case .idle, .complete:
      PhotosAnalyzed(model: model)
    }
    ScanButton(model: model)
  }
}

/// A Scan that stopped before it was complete: why, and how many Photos are
/// analyzed so far.
private struct StoppedScan: View {
  let title: LocalizedStringKey
  let model: LibraryModel

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title)
        .font(.headline)
      PhotosAnalyzed(model: model)
    }
  }
}

/// "n of m Photos analyzed".
private struct PhotosAnalyzed: View {
  let model: LibraryModel

  var body: some View {
    Text("\(model.photosAnalyzed) of ^[\(model.photosInLibrary) Photo](inflect: true) analyzed")
  }
}

/// The Scan button, while the model can start a Scan.
private struct ScanButton: View {
  let model: LibraryModel

  var body: some View {
    if model.canStartScan {
      Button("Scan") {
        Task { await model.scan() }
      }
      .buttonStyle(.borderedProminent)
    }
  }
}
