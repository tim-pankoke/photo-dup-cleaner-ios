import PhotoDupCleanerCore
import SwiftUI

/// The Similar Photos tab (spec 0003, Similar Photos), the one each launch
/// opens on: the Scan's status at the top, and the library check's while it
/// checks, with the button that starts a Scan, and below it the Photo Groups
/// to review alone, in the order the User chose in the menu "Sort By" in its
/// navigation bar, Newest or Most Photos (spec 0005,
/// `LibraryModel.photoGroupOrder`), each with the day its newest Photo was
/// taken, its number of Photos, the mark where it changed since the User's
/// Decision, and their thumbnails, its Keepers first and marked Keep
/// (`PhotoGroupRow`). A tap on a Photo Group opens its Photo Group screen,
/// and its Done and Keep All open the next Photo Group to review in that
/// order in its place, or return to the list where none is left
/// (`LibraryModel.nextPhotoGroupToReview(after:)`). A swipe on a row reviews
/// its Photo Group without opening it, to the left with Done and to the right
/// with Keep All (`ReviewSwipes`). The Photo Groups reviewed leave it for the
/// Reviewed tab (`ReviewedTab`). Under its title, it says how many Photo
/// Groups it lists, as "12 groups to review", while the library check and a
/// Scan run too, and nothing where it lists none (spec 0004).
///
/// Where no Photo Group is left to review and at least one is reviewed, it
/// says so with the Celebration of the last review (spec 0006, The
/// Celebrations): the burst, "All groups reviewed", and how many Photo Groups
/// the Reviewed tab lists (`AllPhotoGroupsReviewed`), with the button "Go to
/// Reviewed" under it, which selects the Reviewed tab. The burst plays once,
/// right after the review that left none to review, and otherwise, at launch
/// and on a later visit to the tab, shows still. Photo Groups of a Scan that
/// stopped before it was done with every Photo are marked as partial, with
/// how many Photos it analyzed out of how many, above the first of them, here
/// and on the Reviewed tab (`PhotoGroupsSection`); where none is left to
/// review, the Scan's state above says how far it got. Once the last Scan
/// was complete and found none, it says "No similar photos found", but never
/// while it checks the library. Before the first complete Scan, or where iOS
/// asks for Access again since, where no Photo Group shows once the library
/// check is up to date, an empty state says what the app does, by its name,
/// and offers the Scan instead, whose first tap asks for Access. Under
/// limited Access, a line above says so; without Access, the tab explains
/// that the app cannot find similar photos (`TabNavigationStack`).
struct SimilarPhotosTab: View {
  let model: LibraryModel
  /// Selects the Reviewed tab, as "Go to Reviewed" does.
  let goToReviewed: () -> Void
  /// Whether the burst of the Celebration of the last review is yet to play:
  /// from each review that starts the Celebration
  /// (`LibraryModel.celebrationsOfTheLastReview`) until "All groups reviewed"
  /// shows and plays it, so that it plays once: at once after a swipe on
  /// the last row to review, after Done or Keep All on the last Photo
  /// Group's screen as the tab returns to its list, and, where that screen
  /// was opened from the Reviewed tab, as this tab shows next. Where the tab
  /// lists a Photo Group to review again before it shows, it is no longer
  /// due.
  @State private var burstOfTheLastReviewIsDue = false

  var body: some View {
    TabNavigationStack(
      title: "Similar Photos", numberOfPhotoGroups: model.photoGroupsToReview.count,
      numberInWords: Self.numberInWords(_:), model: model,
      order: Bindable(model).photoGroupOrder,
      photoGroupToOpen: model.nextPhotoGroupToReview(after:)
    ) {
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
            AllPhotoGroupsReviewed(
              reviewed: model.reviewedPhotoGroups.count, burstIsDue: $burstOfTheLastReviewIsDue)
            Button("Go to Reviewed", action: goToReviewed)
          }
        }
        PhotoGroupsSection(
          photoGroups: model.photoGroupsToReview, model: model, reviewsBySwipe: true)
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
    }
    .onChange(of: model.celebrationsOfTheLastReview) { burstOfTheLastReviewIsDue = true }
    .onChange(of: model.showsAllPhotoGroupsReviewed) { _, shows in
      if !shows { burstOfTheLastReviewIsDue = false }
    }
  }

  /// "12 groups to review": a number of Photo Groups to review, one or more,
  /// in the words of the tab, under its title (spec 0004).
  private static func numberInWords(_ numberOfPhotoGroups: Int) -> Text {
    Text("^[\(numberOfPhotoGroups) group](inflect: true) to review")
  }
}

/// "All groups reviewed", where no Photo Group is left to review and at
/// least one is reviewed (`LibraryModel.showsAllPhotoGroupsReviewed`), as the
/// Celebration of the last review (spec 0006, The Celebrations): the burst,
/// the title, and how many Photo Groups the Reviewed tab lists, at least one
/// there, over "groups on the Reviewed tab", or "group" for one. VoiceOver
/// reads it as "All groups reviewed, 37 groups on the Reviewed tab", and the
/// UI tests find it by its identifier, "All groups reviewed".
private struct AllPhotoGroupsReviewed: View {
  /// How many Photo Groups the Reviewed tab lists.
  let reviewed: Int
  /// Whether the burst is yet to play.
  @Binding var burstIsDue: Bool

  var body: some View {
    Celebration(
      title: "All groups reviewed", count: reviewed,
      words: reviewed == 1 ? "group on the Reviewed tab" : "groups on the Reviewed tab",
      burstIsDue: $burstIsDue
    )
    .padding(.vertical, 8)
    .accessibilityIdentifier("All groups reviewed")
  }
}

/// A running Scan's progress and counts, with a spinner in their place until
/// it has read the library (`Spinner`), and its cancel button; a paused or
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
          Spinner()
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
    if model.showsCheckingForChanges {
      CheckingForChanges()
    }
    FindSimilarPhotosButton(model: model)
  }
}

/// "Checking for changes…", with a spinner (`Spinner`), while the model
/// reads the library to drop the Photos that are gone from the Photo Groups
/// shown, and, after a complete Scan, while its Check analyzes the Photos
/// new to the library or edited, of which it shows no progress.
private struct CheckingForChanges: View {
  var body: some View {
    HStack(spacing: 12) {
      Spinner()
      Text("Checking for changes…")
        .foregroundStyle(.secondary)
    }
  }
}

/// A spinner in a row of the list, which spins each time the row shows.
///
/// SwiftUI's `ProgressView` in a list's row stops once the row leaves the
/// screen, and stays stopped when the row comes back, an empty gap where it
/// was. So this one is made anew each time it appears: as the list scrolls
/// its row back onto the screen, as the tab shows again, and as its row
/// shows again, as "Checking for changes…" does once the library check
/// starts again on a return to the app.
private struct Spinner: View {
  /// How often the spinner has appeared, which gives it its identity.
  @State private var appearances = 0

  var body: some View {
    // The `ZStack` keeps its identity, and counts the appearances, while the
    // `ProgressView` inside it takes a new one at each.
    ZStack {
      ProgressView()
        .id(appearances)
    }
    .onAppear { appearances += 1 }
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
  /// partial Photo Groups (`PartialMark`) show it.
  @MainActor
  init(photosCheckedOf model: LibraryModel) {
    self.init(
      "\(model.photosAnalyzed) of ^[\(model.photosInLibrary) photo](inflect: true) checked")
  }
}

/// The button that starts a Scan, while the model can start one, filled with
/// the app's accent, with the label on accent on it (spec 0006, Colors).
private struct FindSimilarPhotosButton: View {
  let model: LibraryModel

  var body: some View {
    if model.canStartScan {
      Button("Find Similar Photos") {
        Task { await model.scan() }
      }
      .buttonStyle(.borderedProminent, filledWith: .accent)
    }
  }
}
