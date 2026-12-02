import PhotoDupCleanerCore
import SwiftUI

/// The Calibration panel, which the Photo Groups screen opens: every setting
/// (`LibraryModel.settings`) — the Duplicate and Similar thresholds and the
/// time window, and the weight of each component of the score, each as a
/// slider that shows its value, and the switches for edited Photos and
/// screenshots. Every change groups and ranks again at once. The panel opens
/// over half the screen, where the Photo Groups screen above it can still be
/// used, so that the User sees the Photo Groups change while a slider moves;
/// pulled up, it takes the whole screen.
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
          ) { Text(Duration.seconds($0), format: .timeWindow) }
        } header: {
          Text("Grouping")
        } footer: {
          Text(
            "Two photos under the Duplicate threshold count as the same picture, whenever they were taken; under the Similar threshold, as two shots of a series, if taken within the time window of each other. The Duplicate threshold never lies above the Similar threshold: moving either one past the other moves both."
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
            "How much each of these counts when the app suggests which photo to keep. The weights need not add up to 1."
          )
        }
        Section {
          Toggle("Prefer edited photos", isOn: $model.settings.ranking.prefersEditedPhotos)
          Toggle("Group screenshots", isOn: $model.settings.grouping.groupsScreenshots)
        } footer: {
          Text(
            "While preferred, edited photos come ahead of unedited ones, after the favorites. Screenshots count as similar photos only while grouped."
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

extension Suggestion.Component {
  /// The component's name beside the slider of its weight.
  fileprivate var name: LocalizedStringKey {
    switch self {
    case .faceQuality: "Face quality"
    case .sharpness: "Sharpness"
    case .aesthetics: "Aesthetics"
    case .pixelCount: "Pixel count"
    }
  }
}

extension FormatStyle where Self == FloatingPointFormatStyle<Float> {
  /// How the Calibration panel shows a threshold, a Distance: with three
  /// decimals, as 0.105, as the slider of the Duplicate threshold moves it in
  /// steps of 0.005.
  fileprivate static var distance: Self {
    .number.precision(.fractionLength(3))
  }
}

extension FormatStyle where Self == Duration.UnitsFormatStyle {
  /// How the Calibration panel shows the time window: in minutes and seconds,
  /// as "1 minute, 30 seconds".
  fileprivate static var timeWindow: Self {
    .units(allowed: [.minutes, .seconds], width: .wide)
  }
}

extension FormatStyle where Self == FloatingPointFormatStyle<Double> {
  /// How the Calibration panel shows a component's weight: with two
  /// decimals, as 0.35, as its slider moves it in steps of 0.05.
  fileprivate static var weight: Self {
    .number.precision(.fractionLength(2))
  }
}
