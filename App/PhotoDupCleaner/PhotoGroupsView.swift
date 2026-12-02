import PhotoDupCleanerCore
import SwiftUI

/// The app's first screen: the Scan's status at the top, with the Scan
/// button, and below it the Photo Groups, newest first, each with its tier,
/// its number of Photos, the mark where it changed since the User's Decision,
/// their thumbnails with its Keepers first, and its largest Distance, under a
/// filter by tier. A tap on a Photo Group opens its Photo Group screen.
/// Photo Groups of a Scan that stopped before it was done with every Photo
/// are marked as partial, with how many Photos it analyzed out of how many.
/// Before the first Scan, and until the Photo Groups of the last one show at
/// launch, an empty state offers the Scan instead, whose first tap asks for
/// Access. Under limited Access, a line above says so; without Access, the
/// screen explains why nothing can be scanned.
///
/// The Calibration button in the navigation bar opens the Calibration panel
/// (`CalibrationView`), before the first Scan too.
///
/// Each Photo Group's link, which holds its `PhotoGroupRow`, carries the
/// accessibility identifier "Photo Group", by which the UI tests count the
/// Photo Groups and open them, whatever else the screen shows of their tiers.
struct PhotoGroupsView: View {
  @Bindable var model: LibraryModel
  @State private var showsCalibration = false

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
            if !model.showsEmptyState {
              Section {
                ScanStatus(model: model)
              }
            }
            if !model.photoGroups.isEmpty {
              Section {
                Picker("Tier", selection: $model.tierFilter) {
                  ForEach(TierFilter.allCases, id: \.self) { filter in
                    Text(filter.name)
                      .tag(filter)
                  }
                }
                .pickerStyle(.segmented)
                ForEach(model.photoGroupsListed) { photoGroup in
                  NavigationLink(value: photoGroup) {
                    PhotoGroupRow(photoGroup: photoGroup, model: model)
                  }
                  .accessibilityIdentifier("Photo Group")
                }
                if model.photoGroupsListed.isEmpty {
                  Text("No \(Text(model.tierFilter.name)) Clusters")
                    .foregroundStyle(.secondary)
                }
              } header: {
                if model.isPartial {
                  Label {
                    Text("Partial: \(Text(photosAnalyzedOf: model))")
                  } icon: {
                    Image(systemName: "circle.lefthalf.filled")
                  }
                  .textCase(nil)
                }
              }
            }
          }
          .overlay {
            if model.showsEmptyState {
              ContentUnavailableView {
                Label("No Clusters Yet", systemImage: "square.stack.3d.up")
              } description: {
                Text("Scan your library to find the Photos that show the same thing.")
              } actions: {
                ScanButton(model: model)
              }
            }
          }
          .navigationDestination(for: PhotoGroup.self) { photoGroup in
            PhotoGroupView(opened: photoGroup.id, model: model)
          }
        }
      }
      .navigationTitle("Clusters")
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button("Calibration", systemImage: "slider.horizontal.3") {
            showsCalibration = true
          }
        }
      }
      .sheet(isPresented: $showsCalibration) {
        CalibrationView(model: model)
      }
    }
  }
}

/// A running Scan's progress and its cancel button; a paused or cancelled
/// Scan's state and its counts so far; once a Scan is complete, its counts;
/// before a Scan, nothing, as while the Photo Groups of the last one show at
/// launch. Below them, the Scan button.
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
    case .complete:
      ScanCounts(model: model)
    case .idle:
      EmptyView()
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
      Text(photosAnalyzedOf: model)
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

extension Text {
  /// "n of m Photos analyzed": how many of the library's Photos have an
  /// Analysis, out of how many, as the Scan's counts and the mark of partial
  /// Photo Groups show it.
  @MainActor
  fileprivate init(photosAnalyzedOf model: LibraryModel) {
    self.init(
      "\(model.photosAnalyzed) of ^[\(model.photosInLibrary) Photo](inflect: true) analyzed")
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
