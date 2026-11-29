import Accelerate

/// Two Photos, and their distance: the squared Euclidean distance of their
/// feature prints, the scale of Vision's `FeaturePrintObservation.distance(to:)`
/// on which every threshold lies (ADR 0003).
public struct PhotoPair: Sendable, Hashable {
  public let first: Photo.ID
  public let second: Photo.ID
  public let distance: Float

  public init(_ first: Photo.ID, _ second: Photo.ID, distance: Float) {
    self.first = first
    self.second = second
    self.distance = distance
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

  /// Every pair of the Analyses' Photos whose distance is at most `limit`,
  /// each pair once, its first Photo the one whose Analysis comes first. Every
  /// feature print holds as many numbers.
  ///
  /// It computes the distances from the feature prints' numbers, never with
  /// Vision, and with Accelerate: from each print's squared norm and the dot
  /// products of the pairs, as |a − b|² = |a|² + |b|² − 2 a·b, where the dot
  /// products of the Photos of one block with those of another are one matrix
  /// product. So its distances round otherwise than
  /// `FeaturePrint.distance(to:)`'s, by a hair, and one that rounds below 0
  /// counts as 0.
  public static func pairs(of analyses: [Analysis], atMost limit: Float) -> [PhotoPair] {
    guard analyses.count > 1 else { return [] }
    let length = analyses[0].findings.featurePrint.numbers.count
    precondition(
      analyses.allSatisfy { $0.findings.featurePrint.numbers.count == length },
      "Feature prints of different lengths")
    // The feature prints, one row each, and their squared norms.
    let prints = analyses.flatMap(\.findings.featurePrint.numbers)
    let norms = analyses.map { vDSP.sumOfSquares($0.findings.featurePrint.numbers) }
    var pairs: [PhotoPair] = []
    // The feature prints of a block of columns, each one a column; the dot
    // products of a block of rows with them, row by row; and of one row, its
    // distances to them less its own squared norm.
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
                  distance: max(0, distance)))
            }
          }
        }
      }
    }
    return pairs
  }
}
