import PhotoDupCleanerCore
import SwiftUI

/// Two Photos and how far apart they lie: both thumbnails, the earlier
/// first, and the pair's Distance and time gap. The Photo Group screen lists
/// each pair of its Photo Group's Photos so, and the Calibration panel each
/// Near Miss. It carries the accessibility identifier given, by which the UI
/// tests find it.
struct PairRow: View {
  let pair: PairWithTimeGap
  let model: LibraryModel
  var identifier = "Pair"

  var body: some View {
    HStack(spacing: 12) {
      HStack(spacing: 4) {
        ForEach([pair.earlier, pair.later]) { photo in
          PhotoThumbnail(photo: photo, model: model)
            .frame(width: 64, height: 64)
        }
      }
      VStack(alignment: .leading, spacing: 4) {
        Text("Distance \(pair.distance.value, format: .distance)")
        Text("Time gap \(Duration.seconds(pair.timeGap), format: .timeGap)")
          .foregroundStyle(.secondary)
      }
      .font(.subheadline.monospacedDigit())
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier(identifier)
  }
}

extension FormatStyle where Self == Duration.UnitsFormatStyle {
  /// How the screens show a time gap, and the time window: in days, hours,
  /// minutes and seconds, the two largest that it holds, as "1 minute, 30
  /// seconds" or "90 days".
  static var timeGap: Self {
    .units(allowed: [.days, .hours, .minutes, .seconds], width: .wide, maximumUnitCount: 2)
  }
}
