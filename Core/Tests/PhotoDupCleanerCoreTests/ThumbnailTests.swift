// The images are drawn with the test helpers of debug builds.
#if DEBUG
  import CoreGraphics
  import PhotoDupCleanerCore
  import Synchronization
  import Testing

  // Every photo library asks for a Photo's thumbnail as spec 0001 has the
  // PhotoKit adapter ask, with `Thumbnail.onTheIPhoneOrFromICloud(_:)`: the
  // adapter's requests are PhotoKit's, the in-memory library's its own.

  /// What a request of the library hands out, where an image comes.
  private let image = grayImage(width: 4, height: 3, levels: (0..<12).map { UInt8($0 * 20) })

  @Test func aThumbnailOnTheIPhoneComesWithoutNetworkAccessAndIsAskedForOnce() async throws {
    var asked: [Bool] = []

    let thumbnail = try await Thumbnail.onTheIPhoneOrFromICloud { networkAccessAllowed in
      asked.append(networkAccessAllowed)
      return image
    }

    #expect(thumbnail?.image === image)
    #expect(thumbnail?.fetchedFromICloud == false)
    #expect(asked == [false])
  }

  @Test func aThumbnailNotOnTheIPhoneIsAskedForAgainWithNetworkAccessAndSaysItCameFromICloud()
    async throws
  {
    var asked: [Bool] = []

    let thumbnail = try await Thumbnail.onTheIPhoneOrFromICloud { networkAccessAllowed in
      asked.append(networkAccessAllowed)
      return networkAccessAllowed ? image : nil
    }

    #expect(thumbnail?.image === image)
    #expect(thumbnail?.fetchedFromICloud == true)
    #expect(asked == [false, true])
  }

  @Test func aThumbnailThatComesNeitherWithoutNorWithNetworkAccessIsNone() async throws {
    var asked: [Bool] = []

    let thumbnail = try await Thumbnail.onTheIPhoneOrFromICloud { networkAccessAllowed in
      asked.append(networkAccessAllowed)
      return nil
    }

    #expect(thumbnail == nil)
    #expect(asked == [false, true])
  }

  /// As a Scan that stops cancels the thumbnails it waits for: the request
  /// under way ends without an image, and iOS fetches nothing from iCloud.
  @Test func aThumbnailWhoseTaskIsCancelledIsNotAskedForAgainWithNetworkAccess() async {
    let asked = Mutex<[Bool]>([])
    let request = Task {
      try await Thumbnail.onTheIPhoneOrFromICloud { networkAccessAllowed in
        asked.withLock { $0.append(networkAccessAllowed) }
        withUnsafeCurrentTask { $0?.cancel() }
        return nil
      }
    }

    await #expect(throws: CancellationError.self) { try await request.value }
    #expect(asked.withLock { $0 } == [false])
  }

  @Test func aRequestThatThrowsEndsTheThumbnailWithItsErrorAndIsNotAskedAgain() async {
    struct Refused: Error {}
    var asked: [Bool] = []

    await #expect(throws: Refused.self) {
      try await Thumbnail.onTheIPhoneOrFromICloud { networkAccessAllowed in
        asked.append(networkAccessAllowed)
        throw Refused()
      }
    }
    #expect(asked == [false])
  }
#endif
