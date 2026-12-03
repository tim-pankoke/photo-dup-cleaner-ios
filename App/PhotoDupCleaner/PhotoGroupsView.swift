import PhotoDupCleanerCore
import SwiftUI

/// The app's first screen, titled "Similar Photos": the Scan's status at the
/// top, with the button that starts one, and below it the Photo Groups,
/// newest first, each with its tier, its number of Photos, the mark where it
/// changed since the User's Decision, and their thumbnails with its Keepers
/// first, under a filter by tier, which says "None of this kind" where it
/// leaves none, since the Scan did find Photo Groups. A tap on a Photo Group
/// opens its Photo Group screen. Photo Groups of a Scan that stopped before
/// it was done with every Photo are marked as partial, with how many Photos
/// it analyzed out of how many. Before the first Scan, and until the Photo
/// Groups of the last one show at launch, an empty state says what the app
/// does, by its name, and offers the Scan instead, whose first tap asks for
/// Access. Under limited Access, a line above says so; without Access, the
/// screen explains that the app cannot find similar photos.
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
                  Text("None of this kind")
                    .foregroundStyle(.secondary)
                }
              } header: {
                if model.isPartial {
                  Label {
                    Text("Partial: \(Text(photosCheckedOf: model))")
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
                Label("No Similar Photos Yet", systemImage: "square.stack.3d.up")
              } description: {
                Text(
                  "\(Bundle.main.displayName) looks through your library for photos that show the same thing, and suggests which of them to keep."
                )
              } actions: {
                FindSimilarPhotosButton(model: model)
              }
            }
          }
          .navigationDestination(for: PhotoGroup.self) { photoGroup in
            PhotoGroupView(opened: photoGroup.id, model: model)
          }
        }
      }
      .navigationTitle("Similar Photos")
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

/// A running Scan's progress and counts, and its cancel button; a paused or
/// cancelled Scan's state and its counts so far; once a Scan is complete, its
/// counts; before a Scan, nothing, as while the Photo Groups of the last one
/// show at launch. Below them, the button that starts the next Scan.
private struct ScanStatus: View {
  let model: LibraryModel

  var body: some View {
    switch model.scanState {
    case .running:
      VStack(alignment: .leading, spacing: 8) {
        Text("Looking through your photos…")
          .font(.headline)
        if let progress = model.progress {
          // The bar counts the Photos the Scan is done with: those the texts
          // below it count as checked, and those that could not be.
          ProgressView(value: progress)
          ScanCounts(model: model)
        } else {
          ProgressView()
        }
      }
      .padding(.vertical, 4)
      Button("Cancel", role: .cancel) {
        model.cancel()
      }
    case .paused:
      StoppedScan(title: "Paused", model: model)
    case .cancelled:
      StoppedScan(title: "Cancelled", model: model)
    case .complete:
      ScanCounts(model: model)
    case .idle:
      EmptyView()
    }
    FindSimilarPhotosButton(model: model)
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

/// "3,000 of 8,000 photos checked", and below it, where there are any, how
/// many Photos the Scan could not analyze.
private struct ScanCounts: View {
  let model: LibraryModel

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(photosCheckedOf: model)
        .monospacedDigit()
      if model.photosNotAnalyzed > 0 {
        Label(
          "^[\(model.photosNotAnalyzed) photo](inflect: true) could not be checked",
          systemImage: "exclamationmark.triangle"
        )
        .font(.subheadline)
        .foregroundStyle(.secondary)
      }
    }
  }
}

extension Text {
  /// "3,000 of 8,000 photos checked": how many of the library's Photos have
  /// an Analysis, out of how many, as the Scan's counts and the mark of
  /// partial Photo Groups show it.
  @MainActor
  fileprivate init(photosCheckedOf model: LibraryModel) {
    self.init(
      "\(model.photosAnalyzed) of ^[\(model.photosInLibrary) photo](inflect: true) checked")
  }
}

/// The button that starts a Scan, while the model can start one.
private struct FindSimilarPhotosButton: View {
  let model: LibraryModel

  var body: some View {
    if model.canStartScan {
      Button("Find Similar Photos") {
        Task { await model.scan() }
      }
      .buttonStyle(.borderedProminent)
    }
  }
}
