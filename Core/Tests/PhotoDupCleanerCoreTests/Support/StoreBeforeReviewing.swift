import Foundation
import SwiftData

/// The store as the app wrote it once it kept the Photo Groups, and before
/// reviewing (spec 0002): the file in its directory, with its Photo Groups
/// alone, and a copy of the model that held them then. The copy does not
/// change with the app's own model, so that a test opens a store as that
/// version of the app left it. That version encoded each Photo Group without
/// whether the User reviewed it with its Decision.
enum StoreBeforeReviewing {
  /// Writes such a store into the directory, with the Photo Groups given as
  /// that version encoded them, as JSON.
  static func write(to directory: URL, photoGroups json: String) throws {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let container = try ModelContainer(
      for: StoredPhotoGroups.self,
      configurations: ModelConfiguration(url: directory.appending(path: "PhotoDupCleaner.store")))
    let context = ModelContext(container)
    context.insert(StoredPhotoGroups(key: "photoGroups", encoded: Data(json.utf8)))
    try context.save()
  }

  @Model final class StoredPhotoGroups {
    @Attribute(.unique) var key: String
    var encoded: Data

    init(key: String, encoded: Data) {
      self.key = key
      self.encoded = encoded
    }
  }
}
