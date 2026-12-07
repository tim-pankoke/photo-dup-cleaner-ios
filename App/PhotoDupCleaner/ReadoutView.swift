// The Readout exists in debug builds for the simulator only, since it adds
// the Seed to the library, and the User's iPhone runs a debug build too
// (CLAUDE.md, Conventions).
#if DEBUG && targetEnvironment(simulator)
  import PhotoDupCleanerCore
  import SwiftUI

  /// The Readout (GLOSSARY.md), which `--readout` shows in place of the
  /// app's tabs. It asks for full Access, adds the Seed to the library and
  /// hides the Seed's hidden Photo, and lists what the PhotoKit adapter hands
  /// out (`Readout.read(_:)`): each Photo with its size, its thumbnail and its
  /// Original, on a tab each, in the order the adapter hands out the Photos,
  /// and the Photos of the Seed it does not hand out. A fourth tab, Library,
  /// lists every asset of the library as PhotoKit holds it, read without the
  /// adapter (`LibraryAsset`). Then it removes the Seed once the User asks.
  ///
  /// While the library holds the Seed, it opens the app's tabs, those given,
  /// once the User asks, and reads the library again once the User closes
  /// them, so that its UI test sees that what the User did there changed
  /// nothing in it but what a Deletion deleted (spec 0002, user story 63;
  /// spec 0003). Until then it lists nothing, so that a list it shows is one
  /// read after. Below the tabs, it names the Photos a Deletion would delete
  /// now, by their names in the Seed, or "Not seeded", so that a UI test
  /// checks before iOS asks that they are the Seed's alone, and offers its
  /// way back.
  ///
  /// The adapter loads every image through an image manager that hands it
  /// PhotoKit's results off the main thread (`OffMainThreadImageManager`),
  /// and the Readout says how many it handed over, and with each Original
  /// whether the adapter's request for it allowed network access.
  ///
  /// Each row carries the accessibility identifier of its tab's kind and its
  /// position, such as "Photo 1", "Thumbnail 1", "Original 1" or "Asset 1",
  /// by which `RealLibraryTests` reads it, and shows its lines in one text.
  struct ReadoutView<Tabs: View>: View {
    private enum Stage: Equatable {
      case askingForAccess
      case withoutFullAccess
      case addingTheSeed
      case reading
      case read
      case showingTheTabs
      case removingTheSeed
      case failed(String)

      var isFailure: Bool {
        if case .failed = self { true } else { false }
      }
    }

    private enum Tab: String, CaseIterable {
      case photos = "Photos"
      case thumbnails = "Thumbnails"
      case originals = "Originals"
      case library = "Library"
    }

    /// The model of the app's tabs, whose Photos to delete the Readout
    /// names.
    private let model: LibraryModel
    /// The app's tabs, which the Readout opens.
    private let tabs: Tabs
    @State private var imageManager = OffMainThreadImageManager()
    @State private var stage = Stage.askingForAccess
    @State private var seed: Seed?
    @State private var entries: [Readout.Entry] = []
    @State private var assets: [LibraryAsset] = []
    @State private var resultsHandedOver = 0
    @State private var requests: [OffMainThreadImageManager.Request] = []
    @State private var tab = Tab.photos
    @State private var showsTheTabs = false

    init(model: LibraryModel, @ViewBuilder tabs: () -> Tabs) {
      self.model = model
      self.tabs = tabs()
    }

    private var library: PhotoKitLibrary {
      PhotoKitLibrary(imageManager: imageManager)
    }

    var body: some View {
      NavigationStack {
        ScrollView {
          // Not lazy, so that every row is there for the UI test, also
          // those scrolled out of sight.
          VStack(alignment: .leading, spacing: 12) {
            status
            if !entries.isEmpty {
              summary
              Picker("Shows", selection: $tab) {
                ForEach(Tab.allCases, id: \.self) { tab in
                  Text(verbatim: tab.rawValue)
                }
              }
              .pickerStyle(.segmented)
              ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                view(of: row, at: index + 1)
              }
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, 16)
        }
        .navigationTitle(Text(verbatim: "Readout"))
        .navigationBarTitleDisplayMode(.inline)
      }
      .task { await addTheSeedAndRead() }
      .sheet(isPresented: $showsTheTabs, onDismiss: readAgain) {
        // Below the tabs, not over them: an inset at the bottom would lie
        // over their tab bar.
        VStack(spacing: 0) {
          tabs
          VStack(spacing: 8) {
            Text(verbatim: "To delete: \(namesOfThePhotosToDelete)")
              .font(.caption)
              .accessibilityIdentifier("To Delete")
            Button {
              showsTheTabs = false
            } label: {
              Text(verbatim: "Back to the Readout")
            }
            .buttonStyle(.borderedProminent, filledWith: .accent)
          }
          .padding(.vertical, 8)
          .frame(maxWidth: .infinity)
          // Text alone, so that a UI test keeps a screenshot of it on the
          // real library.
          .accessibilityElement(children: .contain)
          .accessibilityIdentifier("Way Back")
        }
        // Only the button closes it, so that the Readout reads again.
        .interactiveDismissDisabled()
      }
    }

    /// The names in the Seed of the Photos a Deletion would delete now, in
    /// the model's order, or "Not seeded", such as "512 wide, 511 wide"; or
    /// "none".
    private var namesOfThePhotosToDelete: String {
      let names = model.photosToDelete.map { seed?.name(of: $0.id) ?? "Not seeded" }
      return names.isEmpty ? "none" : names.joined(separator: ", ")
    }

    @ViewBuilder
    private var status: some View {
      switch stage {
      case .askingForAccess: Text(verbatim: "Asking for full Access…")
      case .withoutFullAccess: Text(verbatim: "The Readout needs full Access to add the Seed.")
      case .addingTheSeed: Text(verbatim: "Adding the Seed…")
      case .reading: Text(verbatim: "Reading the library…")
      case .showingTheTabs:
        Text(verbatim: "The Readout reads the library again once the tabs close.")
      case .removingTheSeed: Text(verbatim: "Removing the Seed…")
      case .failed(let error): Text(verbatim: "Failed: \(error)")
      case .read where seed == nil: Text(verbatim: "The Seed is removed.")
      case .read: EmptyView()
      }
      if seed != nil, stage == .read {
        Button {
          showTheTabs()
        } label: {
          Text(verbatim: "Open the Tabs")
        }
        .buttonStyle(.bordered)
      }
      if seed != nil, stage == .read || stage.isFailure {
        Button {
          Task { await removeTheSeed() }
        } label: {
          Text(verbatim: "Remove the Seed")
        }
        .buttonStyle(.bordered)
      }
    }

    @ViewBuilder
    private var summary: some View {
      VStack(alignment: .leading, spacing: 4) {
        Text(verbatim: "\(entries.count) Photos, in the order the PhotoKit adapter hands them out")
        Text(verbatim: "\(assets.count) assets in the library, as PhotoKit holds them")
        if let seed {
          let handedOut = Set(entries.compactMap { seed.name(of: $0.photo.id) })
          let notHandedOut = seed.names.filter { !handedOut.contains($0) }
          Text(
            verbatim: "Seeded, not handed out: "
              + (notHandedOut.isEmpty ? "none" : notHandedOut.joined(separator: ", "))
          )
          .accessibilityIdentifier("Seeded, Not Handed Out")
        }
        Text(
          verbatim: "\(resultsHandedOver) image results handed to the adapter off the main thread"
        )
        .accessibilityIdentifier("Off The Main Thread")
      }
      .font(.footnote)
      .foregroundStyle(.secondary)
    }

    /// A row of a tab: of the kind of the tab, "Photo", "Thumbnail",
    /// "Original" or "Asset", for the Photo or the asset of the identifier
    /// given, with its lines.
    private struct Row {
      let kind: String
      let id: String
      let lines: [String]
    }

    /// The rows of the tab shown: one for each Photo, in the order the
    /// adapter handed them out, or on the Library tab for each asset.
    private var rows: [Row] {
      switch tab {
      case .photos:
        entries.map { Row(kind: "Photo", id: $0.photo.id, lines: Self.photoLines(of: $0)) }
      case .thumbnails:
        entries.map {
          Row(kind: "Thumbnail", id: $0.photo.id, lines: [Self.thumbnailLine(of: $0)])
        }
      case .originals:
        entries.map { entry in
          let request = requests.last { $0.assetID == entry.photo.id && $0.asksForTheFullSize }
          return Row(
            kind: "Original", id: entry.photo.id,
            lines: [Self.originalLine(of: entry, request: request)])
        }
      case .library:
        assets.map { Row(kind: "Asset", id: $0.id, lines: Self.assetLines(of: $0)) }
      }
    }

    /// The row at the position given: its heading, the position and the name
    /// of the Seed's asset it shows, or "Not seeded", such as "1. favorite",
    /// and below it its lines.
    private func view(of row: Row, at position: Int) -> some View {
      var heading = AttributedString("\(position). \(seed?.name(of: row.id) ?? "Not seeded")")
      heading.font = .caption.bold()
      return Text(heading + AttributedString(row.lines.map { "\n" + $0 }.joined()))
        .font(.caption.monospacedDigit())
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("\(row.kind) \(position)")
    }

    /// "4032 × 3024 · Favorite", where it is a favorite, edited or a
    /// screenshot, "Created … · Modified …" to the second, its identifier,
    /// and "Size 2345678 bytes", as the adapter hands it out, or "Size
    /// unknown".
    private static func photoLines(of entry: Readout.Entry) -> [String] {
      let photo = entry.photo
      let statuses = [
        photo.isFavorite ? "Favorite" : nil, photo.isEdited ? "Edited" : nil,
        photo.isScreenshot ? "Screenshot" : nil,
      ]
      return [
        ([text(of: photo.pixelSize)] + statuses.compactMap { $0 }).joined(separator: " · "),
        "Created \(text(of: photo.creationDate)) · Modified \(text(of: photo.modificationDate))",
        photo.id, entry.size.map { "Size \($0) bytes" } ?? "Size unknown",
      ]
    }

    /// "Image · Favorite", or "Video", where it is a favorite, edited or
    /// hidden, "Modified …" to the millisecond, and its identifier.
    private static func assetLines(of asset: LibraryAsset) -> [String] {
      let statuses = [
        asset.isFavorite ? "Favorite" : nil, asset.isEdited ? "Edited" : nil,
        asset.isHidden ? "Hidden" : nil,
      ]
      let modified = asset.modificationDate.map {
        $0.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true))
      }
      return [
        ([asset.isVideo ? "Video" : "Image"] + statuses.compactMap { $0 }).joined(separator: " · "),
        "Modified \(modified ?? "never")",
        asset.id,
      ]
    }

    /// "4032 × 3024 → 512 × 384, on the iPhone": the Photo's size, its
    /// thumbnail's, and which request brought it; or why none came.
    private static func thumbnailLine(of entry: Readout.Entry) -> String {
      switch entry.thumbnail {
      case .success(let thumbnail):
        "\(text(of: entry.photo.pixelSize)) → \(text(of: thumbnail.size)), "
          + (thumbnail.fetchedFromICloud ? "from iCloud" : "on the iPhone")
      case .failure(let failure): "No thumbnail: \(failure.description)"
      }
    }

    /// "4032 × 3024 → 4032 × 3024, network access allowed": the Photo's size
    /// and its Original's, or why none came; and whether the adapter's last
    /// request for the Original, the one at full size
    /// (`OffMainThreadImageManager.Request.asksForTheFullSize`), allowed
    /// network access, or that it made none.
    private static func originalLine(
      of entry: Readout.Entry, request: OffMainThreadImageManager.Request?
    ) -> String {
      let original =
        switch entry.original {
        case .success(let size): "\(text(of: entry.photo.pixelSize)) → \(text(of: size))"
        case .failure(let failure): "No Original: \(failure.description)"
        }
      let networkAccess =
        switch request?.networkAccessAllowed {
        case true?: "network access allowed"
        case false?: "no network access"
        case nil: "not asked for"
        }
      return "\(original), \(networkAccess)"
    }

    private static func text(of size: PixelSize) -> String {
      "\(size.width) × \(size.height)"
    }

    private static func text(of date: Date) -> String {
      date.formatted(.iso8601)
    }

    private func addTheSeedAndRead() async {
      guard await library.requestFullAccess() == .full else {
        stage = .withoutFullAccess
        return
      }
      stage = .addingTheSeed
      do {
        let seed = try await Seed.add()
        self.seed = seed
        guard seed.missing.isEmpty else {
          stage = .failed("The library holds no \(seed.missing.joined(separator: ", "))")
          return
        }
        try await seed.hide()
      } catch {
        stage = .failed("\(error)")
        return
      }
      await read()
    }

    private func read() async {
      stage = .reading
      entries = await Readout.read(library)
      assets = LibraryAsset.all()
      resultsHandedOver = imageManager.resultsHandedOver
      requests = imageManager.requests
      stage = .read
    }

    /// Opens the app's tabs, and forgets what the Readout read, which it
    /// reads again once they close (`readAgain()`).
    private func showTheTabs() {
      entries = []
      assets = []
      stage = .showingTheTabs
      showsTheTabs = true
    }

    /// Reads the library again, as once the app's tabs have closed.
    private func readAgain() {
      Task { await read() }
    }

    private func removeTheSeed() async {
      guard let seed else { return }
      stage = .removingTheSeed
      do {
        try await seed.remove()
      } catch {
        stage = .failed("\(error)")
        return
      }
      self.seed = nil
      await read()
    }
  }
#endif
