// The Readout exists in debug builds for the simulator only, and so does its
// Seed, which changes the library: the User's iPhone runs a debug build too
// (CLAUDE.md, Conventions).
#if DEBUG && targetEnvironment(simulator)
  import AVFoundation
  import ImageIO
  import Photos
  import PhotoDupCleanerCore
  import Synchronization
  import UniformTypeIdentifiers

  /// The Seed (GLOSSARY.md): what the Readout adds to the simulator's own
  /// library through PhotoKit, beside the six stock photos, and removes once
  /// the UI test that asked for it is done, so that the test meets what the
  /// stock photos lack. Its Photos are drawn in code (`GeneratedImage`), and
  /// its video is a second of gray frames, so that no photo of anyone's
  /// enters the library or the repo (CLAUDE.md, Data and secrets). It holds,
  /// in creation order:
  ///
  /// - a favorite;
  /// - a video;
  /// - an edited Photo, whose edit shows another image;
  /// - a screenshot, 1179 × 2556;
  /// - a burst of three frames, a second apart;
  /// - a hidden Photo;
  /// - Photos 513, 512 and 511 pixels wide, on either side of the 512 × 512
  ///   that a thumbnail fits into, of one image, so that the Stand-in
  ///   analyzer finds them copies, and one Photo Group: the stock photos
  ///   form none.
  ///
  /// The others are 4032 × 3024. Their creation dates lie between those of
  /// the stock photos, and the Seed adds them newest first, so that the
  /// library's order of adding is not their creation order. iOS keys a burst,
  /// and takes a Photo for a screenshot, by what the image file says
  /// (`docs/research/vision-photokit-swiftdata-in-tests.md`).
  ///
  /// It is nonisolated, as the PhotoKit adapter is, since PhotoKit runs the
  /// blocks of `performChanges` on a queue of its own.
  nonisolated struct Seed: Sendable {
    /// The Seed's assets by their names. PhotoKit hands out a hidden asset no
    /// more, not even by its identifier, so the Seed keeps the one it fetched
    /// before hiding it, to remove it.
    private let assets: [String: PHAsset]

    /// The names of the Seed's assets, in creation order.
    var names: [String] {
      Self.items.map(\.name)
    }

    /// The names of the Seed's assets that the library did not hold once
    /// added, in creation order: none, unless adding them went wrong.
    var missing: [String] {
      names.filter { assets[$0] == nil }
    }

    /// The name of the Seed's asset of the identifier given, a Photo's or
    /// another asset's, or nil where the asset is none of the Seed's.
    func name(of id: String) -> String? {
      assets.first { $0.value.localIdentifier == id }?.key
    }

    /// Adds the Seed to the library, which takes full Access, and returns it,
    /// with those of its assets that the library holds then, so that it can
    /// remove those where some are `missing`. iOS asks nothing.
    static func add() async throws -> Seed {
      let video = try await grayVideo()
      defer { try? FileManager.default.removeItem(at: video) }
      let burst = UUID().uuidString
      let identifiers = Mutex<[String: String]>([:])
      try await PHPhotoLibrary.shared().performChanges { @Sendable in
        for item in items.reversed() {
          let identifier = add(item, burst: burst, video: video)
          identifiers.withLock { $0[item.name] = identifier }
        }
      }
      let added = identifiers.withLock { $0 }
      // A burst's frames other than its key photo, too.
      let everyFrame = PHFetchOptions()
      everyFrame.includeAllBurstAssets = true
      let fetched = PHAsset.fetchAssets(
        withLocalIdentifiers: Array(added.values), options: everyFrame)
      let byIdentifier = Dictionary(
        uniqueKeysWithValues: fetched.objects(at: IndexSet(integersIn: 0..<fetched.count)).map {
          ($0.localIdentifier, $0)
        })
      return Seed(assets: added.compactMapValues { byIdentifier[$0] })
    }

    /// Hides the Seed's hidden Photo. iOS first asks the User, "Hide".
    func hide() async throws {
      guard let hidden = assets[Self.hidden] else { return }
      try await PHPhotoLibrary.shared().performChanges { @Sendable in
        PHAssetChangeRequest(for: hidden).isHidden = true
      }
    }

    /// Removes the Seed's assets from the library, the hidden one too. iOS
    /// first asks the User, "Delete".
    func remove() async throws {
      let assets = Array(assets.values)
      try await PHPhotoLibrary.shared().performChanges { @Sendable in
        PHAssetChangeRequest.deleteAssets(assets as NSArray)
      }
    }

    enum Error: Swift.Error {
      /// AVFoundation wrote no frame of the video.
      case noVideoFrame
    }

    /// One asset of the Seed.
    private struct Item: Sendable {
      let name: String
      /// When it was taken, in ISO 8601.
      let created: String
      let kind: Kind
    }

    private enum Kind: Sendable {
      case photo(seed: UInt64, size: PixelSize = Seed.large, isFavorite: Bool = false)
      /// A Photo whose edit shows the image of the second seed.
      case edited(seed: UInt64, edit: UInt64)
      case screenshot(seed: UInt64)
      case burstFrame(seed: UInt64)
      case video
    }

    private static let large = PixelSize(width: 4032, height: 3024)
    private static let hidden = "hidden"

    private static let items = [
      Item(
        name: "favorite", created: "2008-05-01T10:00:00Z", kind: .photo(seed: 1, isFavorite: true)
      ),
      Item(name: "video", created: "2009-01-01T10:00:00Z", kind: .video),
      Item(name: "edited", created: "2010-06-15T10:00:00Z", kind: .edited(seed: 2, edit: 3)),
      Item(name: "screenshot", created: "2012-08-08T20:00:00Z", kind: .screenshot(seed: 4)),
      Item(name: "burst 1", created: "2014-07-04T10:00:00Z", kind: .burstFrame(seed: 5)),
      Item(name: "burst 2", created: "2014-07-04T10:00:01Z", kind: .burstFrame(seed: 6)),
      Item(name: "burst 3", created: "2014-07-04T10:00:02Z", kind: .burstFrame(seed: 7)),
      Item(name: hidden, created: "2016-02-29T10:00:00Z", kind: .photo(seed: 8)),
      Item(
        name: "513 wide", created: "2020-01-01T10:00:00Z",
        kind: .photo(seed: 9, size: PixelSize(width: 513, height: 385))),
      Item(
        name: "512 wide", created: "2021-01-01T10:00:00Z",
        kind: .photo(seed: 9, size: PixelSize(width: 512, height: 384))),
      Item(
        name: "511 wide", created: "2022-01-01T10:00:00Z",
        kind: .photo(seed: 9, size: PixelSize(width: 511, height: 383))),
    ]

    /// Asks, inside a block of `performChanges`, for the item to be added,
    /// and returns the identifier of the asset it becomes. Each of the
    /// burst's frames carries the burst's identifier given; the video is the
    /// file given.
    private static func add(_ item: Item, burst: String, video: URL) -> String {
      let request = PHAssetCreationRequest.forAsset()
      request.creationDate = try? Date(item.created, strategy: .iso8601)
      switch item.kind {
      case .photo(let seed, let size, let isFavorite):
        request.addResource(with: .photo, data: image(seed, size: size), options: nil)
        request.isFavorite = isFavorite
      case .edited(let seed, let edit):
        request.addResource(with: .photo, data: image(seed), options: nil)
        if let placeholder = request.placeholderForCreatedAsset {
          let output = PHContentEditingOutput(placeholderForCreatedAsset: placeholder)
          output.adjustmentData = PHAdjustmentData(
            formatIdentifier: "de.tim-pankoke.PhotoDupCleaner.seed", formatVersion: "1",
            data: Data(item.name.utf8))
          // Where the edit cannot be written, the Photo stays unedited, and
          // the Readout's UI test says so.
          try? image(edit).write(to: output.renderedContentURL)
          request.contentEditingOutput = output
        }
      case .screenshot(let seed):
        // What an iPhone writes into a screenshot, by which iOS takes it for one.
        let screenshot: [CFString: Any] = [
          kCGImagePropertyExifDictionary: [kCGImagePropertyExifUserComment: "Screenshot"]
        ]
        request.addResource(
          with: .photo,
          data: image(seed, size: PixelSize(width: 1179, height: 2556), as: .png, with: screenshot),
          options: nil)
      case .burstFrame(let seed):
        // The burst's identifier, in Apple's maker note under the tag 11, by
        // which iOS keys a burst.
        let frame: [CFString: Any] = [kCGImagePropertyMakerAppleDictionary: ["11": burst]]
        request.addResource(with: .photo, data: image(seed, with: frame), options: nil)
      case .video:
        request.addResource(with: .video, fileURL: video, options: nil)
      }
      return request.placeholderForCreatedAsset?.localIdentifier ?? ""
    }

    /// The `GeneratedImage` of the seed given at the size given, as a file of
    /// the type given with the properties given.
    private static func image(
      _ seed: UInt64, size: PixelSize = large, as type: UTType = .jpeg,
      with properties: [CFString: Any] = [:]
    ) -> Data {
      let data = NSMutableData()
      guard
        let destination = CGImageDestinationCreateWithData(
          data, type.identifier as CFString, 1, nil)
      else { preconditionFailure("No image destination for \(type)") }
      CGImageDestinationAddImage(
        destination, GeneratedImage(seed: seed).render(size), properties as CFDictionary)
      guard CGImageDestinationFinalize(destination) else {
        preconditionFailure("No \(type) of the generated image")
      }
      return data as Data
    }

    /// A video of a second, 320 × 240, of gray frames that brighten, in a
    /// file of its own in the temporary directory.
    private static func grayVideo() async throws -> URL {
      let url = URL.temporaryDirectory.appending(path: "seed-\(UUID().uuidString).mov")
      let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
      let input = AVAssetWriterInput(
        mediaType: .video,
        outputSettings: [
          AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 320, AVVideoHeightKey: 240,
        ])
      let frames = AVAssetWriterInputPixelBufferAdaptor(
        assetWriterInput: input,
        sourcePixelBufferAttributes: [
          kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
          kCVPixelBufferWidthKey as String: 320, kCVPixelBufferHeightKey as String: 240,
        ])
      writer.add(input)
      writer.startWriting()
      writer.startSession(atSourceTime: .zero)
      for frame in 0..<30 {
        while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(10)) }
        var buffer: CVPixelBuffer?
        if let pool = frames.pixelBufferPool {
          CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
        }
        guard let buffer else { throw writer.error ?? Error.noVideoFrame }
        CVPixelBufferLockBaseAddress(buffer, [])
        memset(
          CVPixelBufferGetBaseAddress(buffer), Int32(frame * 8), CVPixelBufferGetDataSize(buffer))
        CVPixelBufferUnlockBaseAddress(buffer, [])
        frames.append(buffer, withPresentationTime: CMTime(value: Int64(frame), timescale: 30))
      }
      input.markAsFinished()
      await writer.finishWriting()
      if let error = writer.error { throw error }
      return url
    }
  }
#endif
