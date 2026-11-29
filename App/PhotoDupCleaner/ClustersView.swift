import PhotoDupCleanerCore
import SwiftUI

/// The app's screen: the Scan's status at the top, with the Scan button.
/// Before the first Scan, an empty state offers the Scan instead, whose first
/// tap asks for Access. Under limited Access, a line above says so; without
/// Access, the screen explains why nothing can be scanned.
///
/// Each Cluster's row carries the accessibility identifier "Cluster", by
/// which the UI tests count the Clusters, whatever else the screen shows of
/// their tiers.
struct ClustersView: View {
  let model: LibraryModel

  var body: some View {
    NavigationStack {
      Group {
        if model.isWithoutAccess {
          NoAccessView()
        } else {
          List {
            if model.access == .limited {
              Section {
                LimitedAccessNote()
              }
            }
            if model.scanState != .idle {
              Section {
                ScanStatus(model: model)
              }
            }
          }
          .overlay {
            if model.scanState == .idle {
              ContentUnavailableView {
                Label("No Clusters Yet", systemImage: "square.stack.3d.up")
              } description: {
                Text("Scan your library to find the Photos that show the same thing.")
              } actions: {
                ScanButton(model: model)
              }
            }
          }
        }
      }
      .navigationTitle("Clusters")
    }
  }
}

/// A running Scan's progress and its cancel button; a paused or cancelled
/// Scan's state and its counts so far; once a Scan is complete, its counts.
/// Below them, the Scan button.
private struct ScanStatus: View {
  let model: LibraryModel

  var body: some View {
    switch model.scanState {
    case .running:
      VStack(alignment: .leading, spacing: 8) {
        Text("Scanning…")
          .font(.headline)
        if let progress = model.progress {
          // The bar and the text count the same Photos: those it is done
          // with, analyzed or not.
          ProgressView(value: progress)
          Text("\(model.photosDone) of \(model.photosInLibrary)")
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
      ScanCounts(model: model)
    }
    ScanButton(model: model)
  }
}

/// A Scan that stopped before it was complete: why, and its counts so far.
private struct StoppedScan: View {
  let title: LocalizedStringKey
  let model: LibraryModel

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title)
        .font(.headline)
      ScanCounts(model: model)
    }
  }
}

/// "n of m Photos analyzed", and below it, where there are any, how many
/// Photos the Scan could not analyze and how many it fetched from iCloud.
private struct ScanCounts: View {
  let model: LibraryModel

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text("\(model.photosAnalyzed) of ^[\(model.photosInLibrary) Photo](inflect: true) analyzed")
      Group {
        if model.photosNotAnalyzed > 0 {
          Label(
            "^[\(model.photosNotAnalyzed) Photo](inflect: true) could not be analyzed",
            systemImage: "exclamationmark.triangle")
        }
        if model.photosFetchedFromICloud > 0 {
          Label(
            "^[\(model.photosFetchedFromICloud) Photo](inflect: true) fetched from iCloud",
            systemImage: "icloud.and.arrow.down")
        }
      }
      .font(.subheadline)
      .foregroundStyle(.secondary)
    }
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
