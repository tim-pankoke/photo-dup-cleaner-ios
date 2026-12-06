import XCTest

// What the UI tests read of what VoiceOver offers on an element: the names
// of its actions, which VoiceOver lists as the User swipes up or down on the
// element, and performs on a double tap. On a row of the Similar Photos tab,
// they are its swipes, Done and Keep All (spec 0005, The swipe).
//
// XCTest's public API shows no element's actions, in its queries or in an
// element's snapshot, and its VoiceOver service, from iOS 27 on, reads only
// what VoiceOver speaks as it moves from element to element. So
// `actionsVoiceOverOffers()` reads them where XCTest reads all it knows of an
// element, from its accessibility client, through names that are not public
// API, of the Xcode that `.xcode-version` pins: the client, `XCUIDevice`'s
// `accessibilityInterface`; its method `attributesForElement:attributes:
// error:`; the element of a snapshot, its `accessibilityElement`; and the
// attribute `XC_kAXXCAttributeCustomActions`, the element's accessibility
// custom actions, which VoiceOver offers as its actions. Where a later Xcode
// lacks one of them, the test that reads fails and says which: the client
// throws for an attribute it does not know, and reads one it knows as
// nothing where the element has none, as on a row of the Reviewed tab.

/// The part of XCTest's accessibility client that reads the attributes of
/// an element by their names, which is not public API.
@objc private protocol AccessibilityClient {
  /// The values of the attributes named, of the element given, by their
  /// names: without those the element has no value of.
  @objc(attributesForElement:attributes:error:)
  func attributes(of element: AnyObject, named names: [String]) throws -> NSDictionary
}

extension XCUIElement {
  /// The names of the actions VoiceOver offers on the element, in the order
  /// it offers them: none where it offers none. It fails the test where
  /// XCTest's accessibility client cannot read them.
  @MainActor
  func actionsVoiceOverOffers(
    file: StaticString = #filePath, line: UInt = #line
  ) throws -> [String] {
    let customActions = "XC_kAXXCAttributeCustomActions"
    let snapshot = try XCTUnwrap(snapshot() as AnyObject as? NSObject, file: file, line: line)
    let element = try snapshot.privateProperty("accessibilityElement", file: file, line: line)
    let client = try (XCUIDevice.shared as NSObject).privateProperty(
      "accessibilityInterface", file: file, line: line)
    let reader = try XCTUnwrap(
      client.responds(to: #selector(AccessibilityClient.attributes(of:named:)))
        ? unsafeBitCast(client, to: (any AccessibilityClient).self) : nil,
      "XCTest's accessibility client reads no attributes by their names", file: file, line: line)
    guard let actions = try reader.attributes(of: element, named: [customActions])[customActions]
    else { return [] }
    return try XCTUnwrap(
      actions as? [NSDictionary], "the actions are not a list: \(actions)", file: file, line: line
    ).map { action in
      try XCTUnwrap(
        action["CustomActionName"] as? String, "an action without a name: \(action)",
        file: file, line: line)
    }
  }
}

extension NSObject {
  /// The value of the object's property of that name, which is not public
  /// API: failing the test where the object has no such property, in place
  /// of the exception `value(forKey:)` raises.
  fileprivate func privateProperty(
    _ name: String, file: StaticString, line: UInt
  ) throws -> AnyObject {
    try XCTUnwrap(
      responds(to: NSSelectorFromString(name)) ? value(forKey: name).map { $0 as AnyObject } : nil,
      "\(type(of: self)) has no \(name)", file: file, line: line)
  }
}
