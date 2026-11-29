import Accelerate
import Foundation

/// Two Photos, and their Distance.
public struct PhotoPair: Sendable, Hashable {
  public let first: Photo.ID
  public let second: Photo.ID
  public let distance: Distance

  public init(_ first: Photo.ID, _ second: Photo.ID, distance: Distance) {
    self.first = first
    self.second = second
    self.distance = distance
  }

  /// Its two Photos, in either order.
  var photos: Unordered {
    Unordered(first, second)
  }

  /// Two Photos, in either order: equal for a pair and the same pair the
  /// other way round.
  struct Unordered: Hashable {
    private let lesser: Photo.ID
    private let greater: Photo.ID

    init(_ first: Photo.ID, _ second: Photo.ID) {
      (lesser, greater) = first < second ? (first, second) : (second, first)
    }
  }
}

extension PhotoPair {
  /// The pairs of each of the Photos, given in creation order, with its
  /// next `limit` Photos taken within `window` seconds of it, whose Distance
  /// is at most `distanceLimit`, each pair once, its first Photo the earlier.
  /// Each Photo has a feature print, and every feature print holds as many
  /// numbers.
  ///
  /// It computes the Distances from the feature prints' numbers, never with
  /// Vision, with Accelerate (`FeaturePrint.distance(to:)`).
  static func pairs(
    ofNeighbours photos: [Photo], featurePrints: [Photo.ID: FeaturePrint], limit: Int,
    within window: TimeInterval, atMost distanceLimit: Distance
  ) -> [PhotoPair] {
    let prints = photos.map { photo in
      guard let featurePrint = featurePrints[photo.id] else {
        preconditionFailure("No feature print of \(photo.id)")
      }
      return featurePrint
    }
    var pairs: [PhotoPair] = []
    for (earlier, photo) in photos.enumerated() {
      for later in (earlier + 1)..<min(earlier + 1 + limit, photos.count) {
        guard photos[later].creationDate.timeIntervalSince(photo.creationDate) <= window else {
          break
        }
        let distance = prints[earlier].distance(to: prints[later])
        if distance <= distanceLimit {
          pairs.append(PhotoPair(photo.id, photos[later].id, distance: distance))
        }
      }
    }
    return pairs
  }
}

extension PhotoPair {
  /// How many Photos `pairs(of:atMost:)` takes at a time, on each side of a
  /// block of pairs: their feature prints, 1.5 MB of Vision's, and the
  /// block's dot products, 1 MB. Beyond the feature prints themselves and the
  /// pairs it keeps, that is all the memory a computation takes, whatever the
  /// size of the library, where the dot products of every pair at once would
  /// take 256 MB for 8,000 Photos.
  public static let photosPerBlock = 512

  /// Every pair of the Analyses' Photos whose Distance is at most `limit`,
  /// each pair once, its first Photo the one whose Analysis comes first. Every
  /// feature print holds as many numbers.
  ///
  /// It computes the Distances from the feature prints' numbers, never with
  /// Vision, and with Accelerate: from each print's squared norm and the dot
  /// products of the pairs, as |a − b|² = |a|² + |b|² − 2 a·b, where the dot
  /// products of the Photos of one block with those of another are one matrix
  /// product. So its Distances round otherwise than
  /// `FeaturePrint.distance(to:)`'s, by a hair, and one that rounds below 0
  /// counts as 0.
  public static func pairs(of analyses: [Analysis], atMost limit: Distance) -> [PhotoPair] {
    guard analyses.count > 1 else { return [] }
    let limit = limit.value
    let numbers = analyses.map(\.findings.featurePrint.numbers)
    let length = numbers[0].count
    precondition(numbers.allSatisfy { $0.count == length }, "Feature prints of different lengths")
    // The feature prints, one row each, and their squared norms.
    let prints = numbers.flatMap { $0 }
    let norms = numbers.map { vDSP.sumOfSquares($0) }
    var pairs: [PhotoPair] = []
    // The feature prints of a block of columns, each one a column; the dot
    // products of a block of rows with them, row by row; and of one row, its
    // Distances to them less its own squared norm.
    var columns = [Float](repeating: 0, count: length * photosPerBlock)
    var products = [Float](repeating: 0, count: photosPerBlock * photosPerBlock)
    var partial = [Float](repeating: 0, count: photosPerBlock)
    var minusTwo: Float = -2
    prints.withUnsafeBufferPointer { prints in
      // Only the blocks on and above the diagonal of the matrix of every
      // pair: each block of columns with every block of rows up to its own,
      // since below the diagonal lie the same pairs the other way round.
      for firstColumn in stride(from: 0, to: analyses.count, by: photosPerBlock) {
        let columnCount = min(photosPerBlock, analyses.count - firstColumn)
        vDSP_mtrans(
          prints.baseAddress! + firstColumn * length, 1, &columns, 1, vDSP_Length(length),
          vDSP_Length(columnCount))
        for firstRow in stride(from: 0, through: firstColumn, by: photosPerBlock) {
          let rowCount = min(photosPerBlock, analyses.count - firstRow)
          vDSP_mmul(
            prints.baseAddress! + firstRow * length, 1, columns, 1, &products, 1,
            vDSP_Length(rowCount), vDSP_Length(columnCount), vDSP_Length(length))
          for row in 0..<rowCount {
            // On the diagonal, only the pairs with the Photos after the row's.
            let skipped = firstRow == firstColumn ? row + 1 : 0
            let count = columnCount - skipped
            guard count > 0 else { continue }
            let first = firstRow + row
            products.withUnsafeBufferPointer { products in
              norms.withUnsafeBufferPointer { norms in
                vDSP_vsma(
                  products.baseAddress! + row * columnCount + skipped, 1, &minusTwo,
                  norms.baseAddress! + firstColumn + skipped, 1, &partial, 1,
                  vDSP_Length(count))
              }
            }
            var closest: Float = 0
            vDSP_minv(partial, 1, &closest, vDSP_Length(count))
            guard closest + norms[first] <= limit else { continue }
            for column in 0..<count {
              let distance = partial[column] + norms[first]
              guard distance <= limit else { continue }
              pairs.append(
                PhotoPair(
                  analyses[first].photoID, analyses[firstColumn + skipped + column].photoID,
                  distance: Distance(max(0, distance))))
            }
          }
        }
      }
    }
    return pairs
  }
}
