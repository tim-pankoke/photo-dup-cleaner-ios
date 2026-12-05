import PhotoDupCleanerCore
import Testing

// A Photo's size, which the PhotoKit adapter hands out from iOS 27 on, is the
// sum of the sizes of its resources, such as its original, its edited version
// and the video of a Live Photo (spec 0002, Deletion).

@Test(arguments: [
  ([2_400_000], 2_400_000),
  ([2_400_000, 1_100_000], 3_500_000),
  ([2_400_000, 3_100_000, 1_900_000], 7_400_000),
])
func aPhotosSizeIsTheSumOfItsResourcesWhereTheLibraryKnowsEveryOne(
  resources: [Int?], size: Int
) {
  #expect(Photo.size(ofResources: resources) == size)
}

/// Either side of the edge where the library knows every resource's size:
/// one of two unknown, and both.
@Test(arguments: [[2_400_000, nil], [nil, 1_100_000], [nil, nil], [nil]])
func whereTheLibraryDoesNotKnowTheSizeOfOneResourceThePhotosIsUnknown(resources: [Int?]) {
  #expect(Photo.size(ofResources: resources) == nil)
}

@Test func aPhotoWithoutResourcesHasNoKnownSize() {
  #expect(Photo.size(ofResources: []) == nil)
}
