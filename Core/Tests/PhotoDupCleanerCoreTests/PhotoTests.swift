import Foundation
import PhotoDupCleanerCore
import Testing

/// 1 June 2026, 10:00 UTC, and a day later.
private let created = Date(timeIntervalSince1970: 1_780_308_000)
private let modified = created + 86_400
private let size = PixelSize(width: 4032, height: 3024)

@Test func aPhotoKeepsTheDatesTheLibraryGivesIt() {
  let photo = Photo(id: "a", creationDate: created, modificationDate: modified, pixelSize: size)

  #expect(photo.creationDate == created)
  #expect(photo.modificationDate == modified)
}

@Test func aPhotoWithoutACreationDateCountsAsTakenBeforeEveryOther() {
  let photo = Photo(id: "a", creationDate: nil, modificationDate: modified, pixelSize: size)

  #expect(photo.creationDate == .distantPast)
  #expect(photo.modificationDate == modified)
}

@Test func aPhotoWithoutAModificationDateCountsAsModifiedWhenItWasCreated() {
  let photo = Photo(id: "a", creationDate: created, modificationDate: nil, pixelSize: size)

  #expect(photo.creationDate == created)
  #expect(photo.modificationDate == created)
}

@Test func aPhotoWithoutEitherDateCountsAsTakenAndModifiedBeforeEveryOther() {
  let photo = Photo(id: "a", creationDate: nil, modificationDate: nil, pixelSize: size)

  #expect(photo.creationDate == .distantPast)
  #expect(photo.modificationDate == .distantPast)
}
