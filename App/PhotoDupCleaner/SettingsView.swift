import PhotoDupCleanerCore
import SwiftUI

/// The Settings screen, which the gear of either tab opens (spec 0002,
/// Settings; spec 0003, The tab bar): "How similar", a slider from stricter
/// to looser that shows no number, the similarity threshold, and reads as
/// how far along it lies, such as "40%"
/// (`GroupingSettings.similarityThresholdPosition`), where SwiftUI would
/// read the similarity threshold; and the switch that includes screenshots;
/// under Advanced, what ranks a Photo Group's Photos into its
/// Suggestion, the weight of each component, each as a slider that shows
/// its value, and the switch for edited Photos; and "Reset to Defaults", in
/// the app's danger red (`inDanger()`), which asks first, and then resets
/// every setting, those under Advanced too
/// (`LibraryModel.resetTheSettings()`); its question keeps iOS's red, as the
/// switches keep iOS's colors. Every change groups and ranks
/// again at once, without a Scan (`LibraryModel.settings`). The Settings
/// open over half the screen, where the tab above them can still be used,
/// so that the User sees its list change while the slider moves; pulled up,
/// they take the whole screen.
struct SettingsView: View {
  @Bindable var model: LibraryModel
  @Environment(\.dismiss) private var dismiss
  @State private var detent = PresentationDetent.medium
  /// Whether the question before a reset shows.
  @State private var asksBeforeResetting = false

  var body: some View {
    NavigationStack {
      Form {
        Section {
          VStack(alignment: .leading, spacing: 4) {
            Text("How similar")
            Slider(
              value: howSimilar, in: rangeOfValues(GroupingSettings.similarityThresholds),
              step: 0.01
            ) {
              Text("How similar")
            } minimumValueLabel: {
              Text("Stricter")
            } maximumValueLabel: {
              Text("Looser")
            }
            .accessibilityValue(
              Text(
                model.settings.grouping.similarityThresholdPosition,
                format: .percent.precision(.fractionLength(0))))
          }
        } footer: {
          Text(
            "Stricter groups only photos that look nearly the same. Looser also groups photos that differ a little."
          )
        }
        Section {
          Toggle("Include screenshots", isOn: $model.settings.grouping.groupsScreenshots)
        } footer: {
          Text("Screenshots join no group unless they are included.")
        }
        Section {
          NavigationLink("Advanced") {
            advanced
          }
        } footer: {
          Text("What the app goes by to suggest which photo of a group to keep.")
        }
        Section {
          Button(role: .destructive) {
            asksBeforeResetting = true
          } label: {
            Text("Reset to Defaults")
              .inDanger()
          }
        }
      }
      .navigationTitle("Settings")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar { doneButton }
      .alert("Reset to Defaults?", isPresented: $asksBeforeResetting) {
        Button("Reset", role: .destructive) {
          model.resetTheSettings()
        }
        Button("Cancel", role: .cancel) {}
      } message: {
        Text("Every setting returns to its default, those under Advanced too.")
      }
    }
    .presentationDetents([.medium, .large], selection: $detent)
    .presentationBackgroundInteraction(.enabled(upThrough: .medium))
  }

  /// Advanced: the weight of each component of a Photo's score, and the
  /// switch for edited Photos, which rank a Photo Group's Photos into its
  /// Suggestion.
  private var advanced: some View {
    Form {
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
      } footer: {
        Text("While preferred, edited photos come ahead of unedited ones, after the favorites.")
      }
    }
    .navigationTitle("Advanced")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar { doneButton }
  }

  /// The button that closes the Settings, from Advanced too.
  private var doneButton: some ToolbarContent {
    ToolbarItem(placement: .confirmationAction) {
      Button("Done") { dismiss() }
    }
  }

  /// "How similar": the similarity threshold, as the number its slider
  /// moves, from the strictest at its left to the loosest at its right.
  private var howSimilar: Binding<Float> {
    Binding(
      get: { model.settings.grouping.similarityThreshold.value },
      set: { model.settings.grouping.similarityThreshold = Distance($0) })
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
  /// The value as Advanced shows it.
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

extension FormatStyle where Self == FloatingPointFormatStyle<Double> {
  /// How Advanced shows a component's weight: with two decimals, as 0.35, as
  /// its slider moves it in steps of 0.05.
  fileprivate static var weight: Self {
    .number.precision(.fractionLength(2))
  }
}
