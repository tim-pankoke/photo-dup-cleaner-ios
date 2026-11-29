import Foundation
import PhotoDupCleanerCore

/// An Analysis of the Photo identified, with made-up values.
func analysis(
  of photoID: Photo.ID, featurePrint: [Float] = [0.6, 0.8], aestheticsScore: Float = 0.25,
  faceCaptureQuality: Float? = nil, sharpness: Float = 0.001
) -> Analysis {
  analysis(
    of: photoID,
    findings: Analysis.Findings(
      featurePrint: FeaturePrint(featurePrint), aestheticsScore: aestheticsScore, isUtility: false,
      faceCaptureQuality: faceCaptureQuality, sharpness: sharpness))
}

/// An Analysis of the Photo identified, of the findings given, with made-up
/// dates.
func analysis(of photoID: Photo.ID, findings: Analysis.Findings) -> Analysis {
  Analysis(
    photoID: photoID, photoModificationDate: Date(timeIntervalSince1970: 1_780_308_000), version: 1,
    findings: findings, madeAt: Date(timeIntervalSince1970: 1_780_400_000.5))
}

/// A folder of its own in the temporary directory, for a store on disk.
func temporaryDirectory() -> URL {
  URL.temporaryDirectory.appending(
    path: "PhotoDupCleanerCoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
}
