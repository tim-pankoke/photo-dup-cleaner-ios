import PhotoDupCleanerCore
import Testing

@Test(
  "A thumbnail fits into 512 × 512, keeps the Photo's aspect and is never larger than the Photo",
  arguments: [
    (PixelSize(width: 4032, height: 3024), PixelSize(width: 512, height: 384)),
    (PixelSize(width: 3024, height: 4032), PixelSize(width: 384, height: 512)),
    (PixelSize(width: 513, height: 513), PixelSize(width: 512, height: 512)),
    (PixelSize(width: 512, height: 512), PixelSize(width: 512, height: 512)),
    (PixelSize(width: 511, height: 300), PixelSize(width: 511, height: 300)),
    (PixelSize(width: 300, height: 513), PixelSize(width: 299, height: 512)),
    (PixelSize(width: 300, height: 511), PixelSize(width: 300, height: 511)),
  ])
func aThumbnailFitsInto512By512(photoSize: PixelSize, thumbnailSize: PixelSize) {
  #expect(photoSize.thumbnailSize == thumbnailSize)
}

// The image is drawn by a helper of the tests of debug builds.
#if DEBUG
  @Test func theSizeOfAnImageIsItsWidthAndHeightInPixels() {
    let image = grayImage(width: 3, height: 2, levels: [UInt8](repeating: 0, count: 6))

    #expect(PixelSize(of: image) == PixelSize(width: 3, height: 2))
  }
#endif
