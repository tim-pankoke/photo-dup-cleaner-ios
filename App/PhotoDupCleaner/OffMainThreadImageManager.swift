// The Readout exists in debug builds for the simulator only, and so does its
// image manager.
#if DEBUG && targetEnvironment(simulator)
  import Photos
  import Synchronization
  import UIKit

  /// PhotoKit's image manager, except that it hands each result to its handler
  /// on a queue of its own, off the main thread. PhotoKit runs the blocks of
  /// `performChanges` on queues of its own, and its header leaves open where
  /// an image request's handler runs: "Typically" on the main thread. A
  /// handler isolated to the main actor traps off it, under Swift 6's check
  /// of an isolated closure that Objective-C code calls, and one that is
  /// nonisolated runs (`docs/research/vision-photokit-swiftdata-in-tests.md`).
  /// So the Readout runs the PhotoKit adapter on this manager, and its UI test
  /// fails where a PhotoKit callback of the adapter runs code isolated to the
  /// main actor.
  ///
  /// It notes each request it passes on to PhotoKit (`Request`), so that the
  /// Readout shows what the adapter asked for, such as an Original with
  /// network access allowed, which the simulator's library never needs.
  ///
  /// Swift asks a subclass of PHImageManager, which is Sendable, to restate
  /// that unchecked. This one is safe to share: it holds a serial queue, and a
  /// count and the requests behind a lock each.
  final class OffMainThreadImageManager: PHImageManager, @unchecked Sendable {
    /// A request for an image, as the manager passed it on to PhotoKit.
    struct Request: Sendable {
      /// The local identifier of the asset, which is its Photo's identifier.
      let assetID: String
      let targetSize: CGSize
      let networkAccessAllowed: Bool

      /// Whether it asked for the image at its full size, as for an Original.
      var asksForTheFullSize: Bool {
        targetSize == PHImageManagerMaximumSize
      }
    }

    private let queue = DispatchQueue(label: "de.tim-pankoke.PhotoDupCleaner.off-main-thread")
    private let handedOver = Mutex(0)
    private let passedOn = Mutex<[Request]>([])

    /// How many results it has handed to their handlers off the main thread.
    var resultsHandedOver: Int {
      handedOver.withLock { $0 }
    }

    /// Each request it has passed on to PhotoKit, in the order it came; none
    /// before the first.
    var requests: [Request] {
      passedOn.withLock { $0 }
    }

    override func requestImage(
      for asset: PHAsset, targetSize: CGSize, contentMode: PHImageContentMode,
      options: PHImageRequestOptions?,
      resultHandler: @escaping (UIImage?, [AnyHashable: Any]?) -> Void
    ) -> PHImageRequestID {
      let request = Request(
        assetID: asset.localIdentifier, targetSize: targetSize,
        // PhotoKit's default, without options.
        networkAccessAllowed: options?.isNetworkAccessAllowed ?? false)
      passedOn.withLock { $0.append(request) }
      let handler = Handler(handle: resultHandler)
      return PHImageManager.default().requestImage(
        for: asset, targetSize: targetSize, contentMode: contentMode, options: options
      ) { [self] image, info in
        let result = Delivery(image: image, info: info)
        queue.async { [self] in
          handedOver.withLock { $0 += 1 }
          handler.handle(result.image, result.info)
        }
      }
    }

    override func cancelImageRequest(_ requestID: PHImageRequestID) {
      PHImageManager.default().cancelImageRequest(requestID)
    }
  }

  /// The handler of an image request, which the manager calls on its serial
  /// queue alone, one result at a time, as PhotoKit calls it on the main
  /// thread alone. Swift cannot tell, so it is unchecked. That the handler
  /// runs off the main thread is the point: one isolated to the main actor
  /// traps there.
  private struct Handler: @unchecked Sendable {
    let handle: (UIImage?, [AnyHashable: Any]?) -> Void
  }

  /// What PhotoKit delivered for an image request, on its way to the queue.
  /// The image is Sendable; the dictionary of values about it PhotoKit hands
  /// over once and changes no more, so it is unchecked.
  private struct Delivery: @unchecked Sendable {
    let image: UIImage?
    let info: [AnyHashable: Any]?
  }
#endif
