import XCTest

// What the UI tests find of a Celebration (spec 0006, The Celebrations): its
// burst, the rays and the disc in the yellow of the Celebrations, around the
// dark checkmark on the disc, by the colors of the pixels of what shows it
// (`assertShows(_:in:on:atLeast:)`). The burst plays as it shows, where it is
// due, and its motion shows in no screenshot: each assertion waits for the
// burst as it ends, still.

extension XCTestCase {
  /// Asserts that the Celebration given shows its burst in the appearance
  /// given: its rays and its disc in the yellow of the Celebrations, in at
  /// least 3 % of what it covers, and the dark checkmark on the disc.
  @MainActor
  func assertShowsTheBurst(
    on celebration: XCUIElement, in appearance: XCUIDevice.Appearance,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    assertShows(
      .celebration, in: appearance, on: celebration, atLeast: 0.03, file: file, line: line)
    assertShows(
      .labelOnCelebration, in: appearance, on: celebration, atLeast: 0.001, file: file,
      line: line)
  }

  /// Asserts that the element given shows no burst of a Celebration in the
  /// appearance given: not one pixel in the yellow of the Celebrations.
  @MainActor
  func assertShowsNoBurst(
    on element: XCUIElement, in appearance: XCUIDevice.Appearance,
    file: StaticString = #filePath, line: UInt = #line
  ) {
    XCTAssertTrue(element.waitForExistence(timeout: 10), file: file, line: line)
    XCTAssertEqual(
      try? pixelCount(of: AppColor.celebration.in(appearance), in: element), 0,
      "\(element.label) shows the burst of a Celebration in \(appearance.name)", file: file,
      line: line)
  }
}
