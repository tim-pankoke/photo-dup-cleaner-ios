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

/// A running Scan's progress and its counts so far, and its cancel button; a
/// paused or cancelled Scan's state and its counts so far; once a Scan is
/// complete, its counts. Below them, the Scan button.
private struct ScanStatus: View {
  let model: LibraryModel

  var body: some View {
    switch model.scanState {
    case .running:
      VStack(alignment: .leading, spacing: 8) {
        Text("Scanning…")
          .font(.headline)
        if let progress = model.progress {
          // The bar counts the Photos not analyzed as done, and the lines
          // below say how many there are.
          ProgressView(value: progress)
          Text("\(model.photosAnalyzed) of \(model.photosInLibrary)")
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(.secondary)
          NotAnalyzedAndFetchedCounts(model: model)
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

/// "n of m Photos analyzed", and below it the Scan's other counts.
private struct ScanCounts: View {
  let model: LibraryModel

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text("\(model.photosAnalyzed) of ^[\(model.photosInLibrary) Photo](inflect: true) analyzed")
      NotAnalyzedAndFetchedCounts(model: model)
    }
  }
}

/// Where there are any, how many Photos the Scan could not analyze and how
/// many it fetched from iCloud, so far or in all.
private struct NotAnalyzedAndFetchedCounts: View {
  let model: LibraryModel

  var body: some View {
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
