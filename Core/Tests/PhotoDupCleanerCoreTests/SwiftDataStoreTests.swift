import Foundation
import PhotoDupCleanerCore
import Testing

@Test func anAnalysisComesBackFromTheStoreWithEveryValue() async throws {
  let store = try SwiftDataStore()
  let withoutFace = analysis(
    of: "a", featurePrint: [0.28, 0.96], aestheticsScore: -0.5, sharpness: 0.0042)
  let withFace = analysis(of: "b", faceCaptureQuality: 0.73)

  try await store.save([withoutFace, withFace])

  #expect(try await store.analyses() == [withoutFace, withFace])
}

@Test func aNewStoreHoldsNoAnalysis() async throws {
  #expect(try await SwiftDataStore().analyses() == [])
}

@Test func twoStoresInMemoryKeepTheirAnalysesApart() async throws {
  let one = try SwiftDataStore()
  let other = try SwiftDataStore()

  try await one.save([analysis(of: "a")])

  #expect(try await other.analyses() == [])
}

@Test func theStoreKeepsOneAnalysisPerPhoto() async throws {
  let store = try SwiftDataStore()
  let newer = analysis(of: "a", sharpness: 0.002)

  try await store.save([analysis(of: "a", sharpness: 0.001)])
  try await store.save([newer])

  #expect(try await store.analyses() == [newer])
}

@Test func deletingAnalysesRemovesThoseOfThePhotosNamedAndKeepsTheRest() async throws {
  let store = try SwiftDataStore()
  try await store.save([analysis(of: "a"), analysis(of: "b"), analysis(of: "c")])

  try await store.deleteAnalyses(of: ["a", "c"])

  #expect(try await store.analyses() == [analysis(of: "b")])
}

@Test func deletingTheAnalysesOfNoPhotoKeepsEveryAnalysis() async throws {
  let store = try SwiftDataStore()
  try await store.save([analysis(of: "a"), analysis(of: "b")])

  try await store.deleteAnalyses(of: [])

  #expect(try await store.analyses() == [analysis(of: "a"), analysis(of: "b")])
}

@Test func deletingTheAnalysisOfAPhotoTheStoreHoldsNoneOfChangesNothing() async throws {
  let store = try SwiftDataStore()
  try await store.save([analysis(of: "a")])

  try await store.deleteAnalyses(of: ["unknown"])

  #expect(try await store.analyses() == [analysis(of: "a")])
}

@Test func anAnalysisDeletedOnDiskStaysDeletedForTheNextStore() async throws {
  let directory = temporaryDirectory()
  let store = try SwiftDataStore(directory: directory)
  try await store.save([analysis(of: "a"), analysis(of: "b")])

  try await store.deleteAnalyses(of: ["a"])

  #expect(try await SwiftDataStore(directory: directory).analyses() == [analysis(of: "b")])
}

@Test func analysesOnDiskOutliveTheirStore() async throws {
  let directory = temporaryDirectory()
  try await SwiftDataStore(directory: directory).save([analysis(of: "a")])

  #expect(try await SwiftDataStore(directory: directory).analyses() == [analysis(of: "a")])
}

@Test func aStoreOnDiskKeepsItsDirectoryOutOfBackups() throws {
  let directory = temporaryDirectory()

  _ = try SwiftDataStore(directory: directory)

  // A URL of its own, since a URL caches the resource values it has read.
  let values = try URL(filePath: directory.path(percentEncoded: false))
    .resourceValues(forKeys: [.isExcludedFromBackupKey])
  #expect(values.isExcludedFromBackup == true)
}

@Test func aStoreOpenedErasingStartsEmpty() async throws {
  let directory = temporaryDirectory()
  try await SwiftDataStore(directory: directory).save([analysis(of: "a")])

  #expect(try await SwiftDataStore(directory: directory, erasing: true).analyses() == [])
}

@Test func aStoreErasedOnItsFirstOpeningStartsEmpty() async throws {
  #expect(try await SwiftDataStore(directory: temporaryDirectory(), erasing: true).analyses() == [])
}
