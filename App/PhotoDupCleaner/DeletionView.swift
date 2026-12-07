import PhotoDupCleanerCore
import SwiftUI

/// The Delete button, pinned at the bottom of the Reviewed tab, above the
/// tab bar (`ReviewedTab`), which says how many Photos the Deletion deletes
/// (`LibraryModel.photosToDelete`), and opens its summary (`DeletionView`).
/// It shows where there are any, and waits while a Scan runs or the app
/// checks for changes, which the line under it then says
/// (`LibraryModel.deletionWaitsFor`; spec 0002, user stories 44 and 52; spec
/// 0003, user stories 15 to 17). It is filled with the app's danger red, with
/// the label on danger on it (spec 0006, Colors).
struct DeleteButtonBar: View {
  let model: LibraryModel
  let openTheSummary: () -> Void

  var body: some View {
    let photos = model.photosToDelete.count
    if photos > 0 {
      VStack(spacing: 8) {
        Button(role: .destructive, action: openTheSummary) {
          DeletePhotosLabel(photos: photos)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent, filledWith: .danger)
        .controlSize(.large)
        .disabled(!model.canDelete)
        .accessibilityIdentifier("Delete Button")
        Group {
          switch model.deletionWaitsFor {
          case .scan:
            Text("Deleting waits until \(Bundle.main.displayName) has looked through your photos.")
          case .libraryCheck:
            Text("Deleting waits until \(Bundle.main.displayName) has checked for changes.")
          case nil:
            EmptyView()
          }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
      }
      .padding(.horizontal, 20)
      .padding(.vertical, 8)
    }
  }
}

/// What the Delete button and the summary's confirm button say, such as
/// "Delete 4 Photos".
private struct DeletePhotosLabel: View {
  let photos: Int

  var body: some View {
    Label("Delete ^[\(photos) Photo](inflect: true)", systemImage: "trash")
  }
}

/// The Deletion, which the Delete button opens over the Reviewed tab (spec
/// 0002, Deletion): first its summary, which says how many
/// Photos go and how many stay, how much space it frees, where the library
/// knows, and where they go, with its confirm button and a cancel, which
/// changes nothing; once confirmed, what the Deletion does, as it reads the
/// library again and then waits for iOS's question, adding after 10 seconds
/// that the app may have to be launched again
/// (`LibraryModel.suggestsALaunch(at:)`); and then what it came to
/// (`DeletionResultView`): how many Photos were deleted, as its Celebration,
/// with a success haptic, that nothing was deleted or left to delete, or
/// iOS's reason why deleting failed, with an error haptic, and how many
/// Photo Groups came back for review. Where the User declined iOS's
/// question, and none came back, it closes, as nothing changed
/// (`DeletionResult.changedNothing`).
///
/// On the Stand-ins, their own question takes the place of iOS's
/// (`standInQuestionToDelete(model:)`).
struct DeletionView: View {
  let model: LibraryModel
  @Environment(\.dismiss) private var dismiss
  /// Whether the User confirmed, and the Deletion started.
  @State private var hasStarted = false
  /// What the Deletion came to, once it is done.
  @State private var result: DeletionResult?

  var body: some View {
    NavigationStack {
      Group {
        if let result {
          DeletionResultView(result: result)
        } else if hasStarted {
          DeletionUnderWay(model: model)
        } else {
          DeletionSummary(model: model, confirm: confirm)
        }
      }
      .navigationTitle("Delete Photos")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        if result != nil {
          ToolbarItem(placement: .confirmationAction) {
            Button("Done") { dismiss() }
          }
        } else if !hasStarted {
          ToolbarItem(placement: .cancellationAction) {
            Button("Cancel", role: .cancel) { dismiss() }
          }
        }
      }
    }
    // Nothing but iOS ends a Deletion under way.
    .interactiveDismissDisabled(hasStarted && result == nil)
    #if DEBUG
      .standInQuestionToDelete(model: model)
    #endif
  }

  /// Starts the Deletion, and shows what it came to once it is done, or
  /// closes where it surely changed nothing (`DeletionResult.changedNothing`).
  private func confirm() {
    hasStarted = true
    Task {
      guard let result = await model.delete(), !result.changedNothing else {
        dismiss()
        return
      }
      self.result = result
    }
  }
}

/// The summary of the Deletion: how many Photos go and how many stay, how
/// much space it frees once Recently Deleted is emptied, where the library
/// knows the size of some of them (`LibraryModel.reclaimableSpace()`), as
/// from iOS 27 on, that they go to Recently Deleted, and with iCloud Photos
/// from all the User's devices, and the button that confirms it, which waits
/// while the app checks for changes or a Scan runs, as the Delete button
/// does, in the app's danger red while it can be tapped (spec 0006,
/// Colors).
private struct DeletionSummary: View {
  let model: LibraryModel
  let confirm: () -> Void
  /// The space the Deletion frees, once the model has read the sizes of the
  /// Photos it deletes; nil until then, and where the library knows none.
  @State private var space: ReclaimableSpace?

  var body: some View {
    let (photos, staying) = (model.photosToDelete.count, model.photosStaying)
    List {
      Section {
        Label("^[\(photos) photo](inflect: true) will be deleted", systemImage: "trash")
        Label("^[\(staying) photo](inflect: true) will stay", systemImage: "checkmark.circle")
        if let space {
          ReclaimableSpaceLabel(space: space)
        }
      } footer: {
        Text(
          "Only the groups you reviewed. The photos go to Recently Deleted in Photos. With iCloud Photos, they are deleted from all your devices."
        )
      }
      Section {
        Button(role: .destructive, action: confirm) {
          DeletePhotosLabel(photos: photos)
            .inDanger()
        }
        .disabled(!model.canDelete)
        .accessibilityIdentifier("Confirm Deletion")
      }
    }
    // Read again where the Photos to delete change while it shows, as once
    // a Check is done.
    .task(id: model.photosToDelete.map(\.id)) {
      space = await model.reclaimableSpace()
    }
  }
}

/// How much space the Deletion frees, such as "Frees about 11 MB once
/// Recently Deleted is emptied", or "at least" where the library does not
/// know the size of every Photo it deletes.
private struct ReclaimableSpaceLabel: View {
  let space: ReclaimableSpace

  var body: some View {
    switch space {
    case .about(let bytes):
      Label(
        "Frees about \(Self.text(of: bytes)) once Recently Deleted is emptied",
        systemImage: "internaldrive")
    case .atLeast(let bytes):
      Label(
        "Frees at least \(Self.text(of: bytes)) once Recently Deleted is emptied",
        systemImage: "internaldrive")
    }
  }

  /// The bytes as Files shows a file's size, such as "11 MB".
  private static func text(of bytes: Int) -> String {
    Int64(bytes).formatted(.byteCount(style: .file))
  }
}

/// What the Deletion does while it is under way: it checks the photos, or
/// waits for iOS's question, and after 10 seconds of waiting adds that the
/// app may have to be launched again.
private struct DeletionUnderWay: View {
  let model: LibraryModel

  var body: some View {
    VStack(spacing: 16) {
      ProgressView()
      switch model.deletionStep {
      case .waitingForIOS(_, let since):
        Text("Waiting for iOS…")
          .font(.headline)
        Text("iOS asks you before it deletes the photos.")
          .foregroundStyle(.secondary)
        TimelineView(.periodic(from: since, by: 1)) { context in
          if model.suggestsALaunch(at: context.date) {
            Text(
              "If no question appears, you may have to close \(Bundle.main.displayName) and open it again."
            )
            .foregroundStyle(.secondary)
          }
        }
      case .readingTheLibrary, nil:
        Text("Checking your photos…")
          .font(.headline)
      }
    }
    .multilineTextAlignment(.center)
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

/// What the Deletion came to, each result with its haptic as it shows (spec
/// 0006, The Celebrations): where it deleted Photos, its Celebration, whose
/// burst plays once, as the result shows, and whose count says how many
/// Photos were deleted, over "Photos Deleted", which VoiceOver reads as one,
/// as "4 Photos Deleted", and where they are now, with a success haptic;
/// iOS's reason why it failed, with an error haptic, and nothing as the User
/// declined, or nothing left to delete, with none, each without a
/// Celebration; and under each, how many Photo Groups came back for review,
/// since their Photos changed. The haptics play through SwiftUI's sensory
/// feedback, which follows iOS's System Haptics setting.
private struct DeletionResultView: View {
  let result: DeletionResult
  /// Whether the burst of the Celebration is yet to play: until it plays, as
  /// the result shows.
  @State private var burstIsDue = true
  /// Whether the result shows: false until it appears, so that its haptic,
  /// which plays as this changes, plays then.
  @State private var shows = false

  var body: some View {
    let sentBack = result.photoGroupsSentBackForReview.count
    VStack(spacing: 16) {
      switch result.answer {
      case .deleted:
        Celebration(
          countInWords: "\(result.photosDeleted) ^[Photo](agreeWithArgument: 1) Deleted",
          burstIsDue: burstIsDue, markTheBurstPlayed: { burstIsDue = false }
        )
        .sensoryFeedback(.success, trigger: shows)
        Text("They are in Recently Deleted in Photos.")
      case .declined:
        Label("Nothing Deleted", systemImage: "xmark.circle")
          .font(.headline)
      case .failed(let reason):
        Label("Could Not Delete", systemImage: "exclamationmark.triangle")
          .font(.headline)
          .sensoryFeedback(.error, trigger: shows)
        Text(reason)
        Text("Your reviews are kept.")
          .foregroundStyle(.secondary)
      case nil:
        Label("Nothing to Delete", systemImage: "checkmark.circle")
          .font(.headline)
      }
      if sentBack > 0 {
        Text(
          "Photos changed since your review, so ^[\(sentBack) group](inflect: true) came back for review."
        )
        .foregroundStyle(.secondary)
      }
    }
    .multilineTextAlignment(.center)
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("Deletion Result")
    .onAppear { shows = true }
  }
}
