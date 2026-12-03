import PhotoDupCleanerCore
import SwiftUI

/// The Calibration panel, which the Photo Groups screen opens: every setting
/// (`LibraryModel.settings`) — the Duplicate and Similar thresholds and the
/// time window, and the weight of each component of the score, each as a
/// slider that shows its value, and the switches for edited Photos and
/// screenshots — and below them the Near Misses, each with both thumbnails
/// and its Distance, and its time gap besides, since the panel shows each as
/// the Photo Group screen shows a pair (`PairRow`): spec 0001 asks for no
/// time gap there, and it tells the User how far apart in time the two Photos
/// lie, in a panel that sets the time window. Every change groups and ranks
/// again at once. The panel opens over half the screen, where the
/// Photo Groups screen above it can still be used, so that the User sees the
/// Photo Groups change while a slider moves; pulled up, it takes the whole
/// screen.
struct CalibrationView: View {
  @Bindable var model: LibraryModel
  @Environment(\.dismiss) private var dismiss
  @State private var detent = PresentationDetent.medium

  var body: some View {
    NavigationStack {
      Form {
        Section {
          SettingSlider(
            "Duplicate threshold", value: threshold(\.duplicateThreshold),
            in: rangeOfValues(GroupingSettings.duplicateThresholds), step: 0.005
          ) { Text($0, format: .distance) }
          SettingSlider(
            "Similar threshold", value: threshold(\.similarThreshold),
            in: rangeOfValues(GroupingSettings.similarThresholds), step: 0.01
          ) { Text($0, format: .distance) }
          SettingSlider(
            "Time window", value: $model.settings.grouping.timeWindow,
            in: GroupingSettings.timeWindows, step: 10
          ) { Text(Duration.seconds($0), format: .timeGap) }
        } header: {
          Text("Grouping")
        } footer: {
          Text(
            "Two Photos closer than the Duplicate threshold count as the same picture, whenever they were taken; closer than the Similar threshold, as two shots of a series, if taken within the time window of each other. The Duplicate threshold never lies above the Similar threshold: moving either one past the other moves both."
          )
        }
        Section {
          ForEach(Suggestion.Component.allCases, id: \.self) { component in
            SettingSlider(
              component.name, value: $model.settings.ranking.weights[component],
              in: RankingSettings.Weights.range, step: 0.05
            ) { Text($0, format: .weight) }
          }
        } header: {
          Text("Weights")
        } footer: {
          Text(
            "How much each component counts in a Photo's score. The weights need not add up to 1."
          )
        }
        Section {
          Toggle("Prefer edited Photos", isOn: $model.settings.ranking.prefersEditedPhotos)
          Toggle("Group screenshots", isOn: $model.settings.grouping.groupsScreenshots)
        } footer: {
          Text(
            "Edited Photos rank ahead of unedited ones, after the favorites, while preferred. Screenshots join Clusters only while grouped."
          )
        }
        Section {
          if model.nearMisses.isEmpty {
            Text("No Near Misses")
              .foregroundStyle(.secondary)
          }
          ForEach(model.nearMisses) { nearMiss in
            PairRow(pair: nearMiss, model: model, identifier: "Near Miss")
          }
        } header: {
          Text("^[\(model.nearMisses.count) Near Miss](inflect: true)")
        } footer: {
          Text(
            "Pairs of neighbours, Photos taken one soon after the other, just too far apart to be Similar: at most \(GroupingSettings.nearMissBand.value, format: .distance) above the Similar threshold, closest first, and at most \(GroupingSettings.nearMissLimit). They show what a looser Similar threshold would add."
          )
        }
      }
      .navigationTitle("Calibration")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") { dismiss() }
        }
      }
    }
    .presentationDetents([.medium, .large], selection: $detent)
    .presentationBackgroundInteraction(.enabled(upThrough: .medium))
  }

  /// The threshold the key path names, as the number its slider moves.
  private func threshold(_ keyPath: WritableKeyPath<GroupingSettings, Distance>) -> Binding<Float> {
    Binding(
      get: { model.settings.grouping[keyPath: keyPath].value },
      set: { model.settings.grouping[keyPath: keyPath] = Distance($0) })
  }

  /// The numbers of the Distances of the range given.
  private func rangeOfValues(_ range: ClosedRange<Distance>) -> ClosedRange<Float> {
    range.lowerBound.value...range.upperBound.value
  }
}

/// A setting as a slider, below its name and its value, which reads as the
/// slider's value too.
private struct SettingSlider<Value: BinaryFloatingPoint>: View
where Value.Stride: BinaryFloatingPoint {
  let name: LocalizedStringKey
  @Binding var value: Value
  let range: ClosedRange<Value>
  let step: Value.Stride
  /// The value as the panel shows it.
  let shown: (Value) -> Text

  init(
    _ name: LocalizedStringKey, value: Binding<Value>, in range: ClosedRange<Value>,
    step: Value.Stride, shown: @escaping (Value) -> Text
  ) {
    self.name = name
    _value = value
    self.range = range
    self.step = step
    self.shown = shown
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(alignment: .firstTextBaseline) {
        Text(name)
        Spacer()
        shown(value)
          .monospacedDigit()
          .foregroundStyle(.secondary)
      }
      Slider(value: $value, in: range, step: step) {
        Text(name)
      }
      .accessibilityValue(shown(value))
    }
  }
}

extension FormatStyle where Self == FloatingPointFormatStyle<Double> {
  /// How the Calibration panel shows a component's weight: with two
  /// decimals, as 0.35, as its slider moves it in steps of 0.05.
  static var weight: Self {
    .number.precision(.fractionLength(2))
  }
}
