import PhotoDupCleanerCore
import SwiftUI

/// The app's first screen, titled "Similar Photos": the Scan's status at the
/// top, and the library check's while it checks, with the button that starts
/// a Scan once it is up to date, and below it the Photo Groups, each with the
/// day its newest Photo was taken, its number of Photos, the mark where it
/// changed since the User's Decision, and their thumbnails, its Keepers first
/// and marked Keep (`PhotoGroupRow`): first those to review, and then, in a
/// section headed "Reviewed", those the User reviewed, each newest first by
/// their newest Photo. Where every Photo Group shown is reviewed, it says
/// "All groups reviewed". A tap on a Photo Group opens its Photo Group
/// screen, and its Done and Keep All open the next Photo Group to review in
/// its place, or return to the list where none is left
/// (`LibraryModel.nextPhotoGroupToReview(after:)`).
/// Photo Groups of a Scan that stopped before it was done with every Photo
/// are marked as partial, with how many Photos it analyzed out of how many.
/// Once the last Scan was complete and found none, the screen says "No
/// similar photos found", but never while it checks the library. Before the
/// first complete Scan, or where iOS asks for Access again since, where no
/// Photo Group shows once the library check is up to date, an empty state
/// says what the app does, by its name, and offers the Scan instead, whose
/// first tap asks for Access. Under limited
/// Access, a line above says so; without Access, the screen explains that
/// the app cannot find similar photos.
///
/// At the bottom of the list, the Delete button says how many Photos of the
/// reviewed Photo Groups the deletion deletes, and opens its summary and the
/// deletion (`DeleteButtonSection`, `DeletionView`).
///
/// The Settings button in the navigation bar opens the Settings
/// (`SettingsView`), before the first Scan too.
///
/// Each Photo Group's link, which holds its `PhotoGroupRow`, carries the
/// accessibility identifier "Photo Group", by which the UI tests count the
/// Photo Groups and open them.
struct PhotoGroupsView: View {
  @Bindable var model: LibraryModel
  @State private var showsSettings = false
  /// Whether the deletion's summary, or the deletion under way, shows.
  @State private var showsTheDeletion = false
  /// The Photo Group screen shown over the list, where one is.
  @State private var opened: [PhotoGroup] = []

  var body: some View {
    NavigationStack(path: $opened) {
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
            if model.showsNoSimilarPhotosFound {
              Section {
                Label("No similar photos found", systemImage: "checkmark.circle")
              }
            }
            if model.showsAllPhotoGroupsReviewed {
              Section {
                Label("All groups reviewed", systemImage: "checkmark.circle")
              }
            }
            if !model.photoGroupsToReview.isEmpty {
              Section {
                PhotoGroupLinks(photoGroups: model.photoGroupsToReview, model: model)
              } header: {
                PartialMark(model: model)
              }
            }
            if !model.reviewedPhotoGroups.isEmpty {
              Section {
                PhotoGroupLinks(photoGroups: model.reviewedPhotoGroups, model: model)
              } header: {
                VStack(alignment: .leading, spacing: 8) {
                  // Above the first Photo Groups shown.
                  if model.photoGroupsToReview.isEmpty {
                    PartialMark(model: model)
                  }
                  Text("Reviewed")
                }
                .textCase(nil)
              }
            }
            DeleteButtonSection(model: model) {
              showsTheDeletion = true
            }
          }
          .sheet(isPresented: $showsTheDeletion) {
            DeletionView(model: model)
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
            PhotoGroupView(opened: photoGroup.id, model: model) { next in
              opened = next.map { [$0] } ?? []
            }
          }
        }
      }
      .navigationTitle("Similar Photos")
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button("Settings", systemImage: "gearshape") {
            showsSettings = true
          }
        }
      }
      .sheet(isPresented: $showsSettings) {
        SettingsView(model: model)
      }
    }
  }
}

/// The Photo Groups given, each as the link to its Photo Group screen, which
/// holds its `PhotoGroupRow`.
private struct PhotoGroupLinks: View {
  let photoGroups: [PhotoGroup]
  let model: LibraryModel

  var body: some View {
    ForEach(photoGroups) { photoGroup in
      NavigationLink(value: photoGroup) {
        PhotoGroupRow(photoGroup: photoGroup, model: model)
      }
      .accessibilityIdentifier("Photo Group")
    }
  }
}

/// "Partial: 7 of 12 photos checked", above the Photo Groups, where they are
/// of a Scan that stopped before it was done with every Photo
/// (`LibraryModel.isPartial`); nothing otherwise.
private struct PartialMark: View {
  let model: LibraryModel

  var body: some View {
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

/// A running Scan's progress and counts, and its cancel button; a paused or
/// cancelled Scan's state and its counts so far; once a Scan is complete, its
/// counts; before a Scan, nothing, as while the Photo Groups of the last one
/// show at launch. Below them, while no Scan runs, "Checking for changes…"
/// while the model checks the library, and the button that starts the next
/// Scan.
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
    if model.scanState != .running, model.libraryCheck == .checking {
      CheckingForChanges()
    }
    FindSimilarPhotosButton(model: model)
  }
}

/// "Checking for changes…", with a spinner, while the model reads the
/// library to drop the Photos that are gone from the Photo Groups shown,
/// and, after a complete Scan, while its Check analyzes the Photos new to
/// the library or edited, of which it shows no progress.
private struct CheckingForChanges: View {
  var body: some View {
    HStack(spacing: 12) {
      ProgressView()
      Text("Checking for changes…")
        .foregroundStyle(.secondary)
    }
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

/// The button that starts a Scan, while the model offers one.
private struct FindSimilarPhotosButton: View {
  let model: LibraryModel

  var body: some View {
    if model.offersAScan {
      Button("Find Similar Photos") {
        Task { await model.scan() }
      }
      .buttonStyle(.borderedProminent)
    }
  }
}
