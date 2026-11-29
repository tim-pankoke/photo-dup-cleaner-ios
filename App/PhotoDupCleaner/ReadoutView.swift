// The Readout exists in debug builds only.
#if DEBUG
  import PhotoDupCleanerCore
  import SwiftUI

  /// The Readout (GLOSSARY.md), which `--readout` shows in place of the
  /// Clusters screen. It asks for full Access, adds the Seed to the library
  /// and hides the Seed's hidden Photo, and lists what the PhotoKit adapter
  /// hands out (`Readout.read(_:)`): each Photo, its thumbnail and its
  /// Original, on a tab each, in the order the adapter hands out the Photos,
  /// and the Photos of the Seed it does not hand out. Then it removes the
  /// Seed once the User asks.
  ///
  /// The adapter loads every image through an image manager that hands it
  /// PhotoKit's results off the main thread (`OffMainThreadImageManager`),
  /// and the Readout says how many it handed over, and with each Original
  /// whether the adapter's request for it allowed network access.
  ///
  /// Each row carries the accessibility identifier of its tab's kind and its
  /// position, such as "Photo 1", "Thumbnail 1" or "Original 1", by which
  /// `RealLibraryTests` reads it, and shows its lines in one text.
  struct ReadoutView: View {
    private enum Stage: Equatable {
      case askingForAccess
      case withoutFullAccess
      case addingTheSeed
      case reading
      case read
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
    }

    @State private var imageManager = OffMainThreadImageManager()
    @State private var stage = Stage.askingForAccess
    @State private var seed: Seed?
    @State private var entries: [Readout.Entry] = []
    @State private var resultsHandedOver = 0
    @State private var requests: [OffMainThreadImageManager.Request] = []
    @State private var tab = Tab.photos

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
              ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                row(at: index + 1, entry)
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
    }

    @ViewBuilder
    private var status: some View {
      switch stage {
      case .askingForAccess: Text(verbatim: "Asking for full Access…")
      case .withoutFullAccess: Text(verbatim: "The Readout needs full Access to add the Seed.")
      case .addingTheSeed: Text(verbatim: "Adding the Seed…")
      case .reading: Text(verbatim: "Reading the library…")
      case .removingTheSeed: Text(verbatim: "Removing the Seed…")
      case .failed(let error): Text(verbatim: "Failed: \(error)")
      case .read where seed == nil: Text(verbatim: "The Seed is removed.")
      case .read: EmptyView()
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
        if let seed {
          let handedOut = Set(entries.compactMap { seed.name(of: $0.photo) })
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

    /// The row of the Photo at the position given, on the tab shown.
    private func row(at position: Int, _ entry: Readout.Entry) -> some View {
      let photo = entry.photo
      var heading = AttributedString("\(position). \(seed?.name(of: photo) ?? "Not seeded")")
      heading.font = .caption.bold()
      let kind: String
      let lines: [String]
      switch tab {
      case .photos:
        kind = "Photo"
        let statuses = [
          photo.isFavorite ? "Favorite" : nil, photo.isEdited ? "Edited" : nil,
          photo.isScreenshot ? "Screenshot" : nil,
        ]
        lines = [
          ([Self.text(of: photo.pixelSize)] + statuses.compactMap { $0 }).joined(separator: " · "),
          "Created \(Self.text(of: photo.creationDate))"
            + " · Modified \(Self.text(of: photo.modificationDate))",
          photo.id,
        ]
      case .thumbnails:
        kind = "Thumbnail"
        lines = [Self.thumbnailLine(of: entry)]
      case .originals:
        kind = "Original"
        let request = requests.last { $0.assetID == photo.id && $0.asksForTheFullSize }
        lines = [Self.originalLine(of: entry, request: request)]
      }
      return Text(heading + AttributedString(lines.map { "\n" + $0 }.joined()))
        .font(.caption.monospacedDigit())
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("\(kind) \(position)")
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
      resultsHandedOver = imageManager.resultsHandedOver
      requests = imageManager.requests
      stage = .read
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
