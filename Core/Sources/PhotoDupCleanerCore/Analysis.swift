import Foundation

/// What the app keeps about one Photo as it was when analyzed, so that a
/// later Scan need not look at it again while the Analysis is up to date. It
/// is out of date once the Photo is edited, or once `currentVersion` is
/// raised. It holds none of the Photo's status in the library, such as
/// whether it is a favorite, which a Scan reads from the library every time.
public struct Analysis: Sendable, Hashable {
  /// The version an Analysis made now carries. A change to what an Analysis
  /// holds, or to how one of its values is computed, raises it, and the next
  /// Scan analyzes again each Photo whose Analysis carries another.
  public static let currentVersion = 1

  public let photoID: Photo.ID
  /// The Photo's modification date when the Analysis was made.
  public let photoModificationDate: Date
  public let version: Int
  public let findings: Findings
  /// When the Analysis was made.
  public let madeAt: Date

  public init(
    photoID: Photo.ID, photoModificationDate: Date, version: Int, findings: Findings, madeAt: Date
  ) {
    self.photoID = photoID
    self.photoModificationDate = photoModificationDate
    self.version = version
    self.findings = findings
    self.madeAt = madeAt
  }

  /// Whether this Analysis of the Photo is up to date: it was made since the
  /// Photo's last edit, and carries the version given, which a Scan analyzes
  /// with.
  func describes(_ photo: Photo, version: Int) -> Bool {
    photoModificationDate == photo.modificationDate && self.version == version
  }

  /// What an analyzer finds in a Photo's thumbnail.
  public struct Findings: Sendable, Hashable {
    public let featurePrint: FeaturePrint
    /// Vision's overall aesthetics score, from -1 to 1.
    public let aestheticsScore: Float
    /// Whether the Photo is a utility image, such as a screenshot or a
    /// document, in Vision's judgement.
    public let isUtility: Bool
    /// The lowest capture quality of the Photo's faces, from 0 to 1, or nil
    /// where there is no face.
    public let faceCaptureQuality: Float?
    /// The variance of the Laplacian of the grayscale thumbnail: the higher,
    /// the sharper.
    public let sharpness: Float

    public init(
      featurePrint: FeaturePrint, aestheticsScore: Float, isUtility: Bool,
      faceCaptureQuality: Float?,
      sharpness: Float
    ) {
      self.featurePrint = featurePrint
      self.aestheticsScore = aestheticsScore
      self.isUtility = isUtility
      self.faceCaptureQuality = faceCaptureQuality
      self.sharpness = sharpness
    }
  }
}
