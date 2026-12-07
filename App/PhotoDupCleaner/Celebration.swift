import SwiftUI

/// A Celebration (spec 0006, The Celebrations), with which the app marks the
/// end of a chore: the burst, rays in the yellow of the Celebrations, the sun
/// of the app's icon, around a disc of it with a checkmark (`Burst`); the
/// title given, where it has one; and under it a count in large rounded
/// numbers, at the size of the large title, which scale with Dynamic Type as
/// it does, over its words. Every other text keeps its text style.
/// VoiceOver reads it as one element, the title and then the count with its
/// words, as "All groups reviewed, 37 groups on the Reviewed tab", and not
/// the burst. Both Celebrations of the spec draw it: right after the last
/// review, on the Similar Photos tab, and after a Deletion that deleted
/// Photos.
///
/// The burst plays where it is due, once: as the Celebration shows, or at
/// once where it shows already; and then it is marked as played, so that it
/// is no longer due. Otherwise, and under Reduce Motion, it shows still, as
/// it ends.
struct Celebration: View {
  /// The title above the count, such as "All groups reviewed"; nil where it
  /// has none.
  var title: LocalizedStringKey?
  /// What the Celebration counts, which is never 0.
  let count: Int
  /// The words under the count, which VoiceOver reads after it, such as
  /// "groups on the Reviewed tab".
  let words: LocalizedStringKey
  /// Whether the burst is yet to play.
  let burstIsDue: Bool
  /// Marks the burst as played, as it plays, or would but for Reduce
  /// Motion, so that it is no longer due.
  let markTheBurstPlayed: @MainActor () -> Void

  var body: some View {
    VStack(spacing: 8) {
      Burst(isDue: burstIsDue, markPlayed: markTheBurstPlayed)
      if let title {
        Text(title)
          .font(.headline)
      }
      VStack(spacing: 2) {
        Text(count, format: .number)
          .font(.system(.largeTitle, design: .rounded, weight: .bold))
        Text(words)
          .font(.subheadline)
          .foregroundStyle(.secondary)
      }
    }
    .multilineTextAlignment(.center)
    .frame(maxWidth: .infinity)
    .accessibilityElement(children: .combine)
    .accessibilityLabel(spoken)
  }

  /// What VoiceOver reads: the title, where there is one, and the count with
  /// its words.
  private var spoken: Text {
    guard let title else { return Text("\(count) \(Text(words))") }
    return Text("\(Text(title)), \(count) \(Text(words))")
  }
}

/// The burst of a Celebration: twelve rays around a disc with a checkmark,
/// in the yellow of the Celebrations with the label on it, the same in light
/// and dark (`Fill.celebration`). Where it is due, it plays once as it shows,
/// or at once where it shows already: the rays spring out from the disc and
/// turn into place, as the disc pops, growing and settling. Otherwise, and
/// under Reduce Motion, it shows still, as it ends.
private struct Burst: View {
  /// Whether the burst is yet to play.
  let isDue: Bool
  /// Marks the burst as played, so that it is no longer due.
  let markPlayed: @MainActor () -> Void
  @Environment(\.accessibilityReduceMotion) private var reducesMotion
  /// How many times the burst played, each change of which plays it.
  @State private var plays = 0

  /// How many rays the burst has.
  private static let rays = 12

  var body: some View {
    KeyframeAnimator(initialValue: Frame.still, trigger: plays) { frame in
      ZStack {
        ForEach(0..<Self.rays, id: \.self) { ray in
          Capsule()
            .frame(width: 6, height: 18)
            .offset(y: -46 * frame.spread)
            .rotationEffect(.degrees(Double(ray) * 360 / Double(Self.rays)) + frame.turn)
        }
        .opacity(frame.opacity)
        Circle()
          .frame(width: 60, height: 60)
          .overlay {
            Image(systemName: "checkmark")
              .font(.system(size: 28, weight: .bold))
              .foregroundStyle(Fill.celebration.label)
          }
          .scaleEffect(frame.pop)
      }
      .foregroundStyle(Fill.celebration.color)
    } keyframes: { _ in
      KeyframeTrack(\.spread) {
        MoveKeyframe(0.45)
        SpringKeyframe(1, duration: 0.8, spring: .bouncy(extraBounce: 0.15))
      }
      KeyframeTrack(\.turn) {
        MoveKeyframe(.degrees(-30))
        SpringKeyframe(.zero, duration: 0.9, spring: .smooth)
      }
      KeyframeTrack(\.opacity) {
        MoveKeyframe(0)
        LinearKeyframe(1, duration: 0.2)
      }
      KeyframeTrack(\.pop) {
        MoveKeyframe(0.6)
        SpringKeyframe(1, duration: 0.6, spring: .bouncy(extraBounce: 0.2))
      }
    }
    .frame(width: 120, height: 120)
    .accessibilityHidden(true)
    .onAppear(perform: playWhereDue)
    .onChange(of: isDue) { playWhereDue() }
  }

  /// Plays the burst where it is due, but under Reduce Motion, and marks it
  /// as played.
  private func playWhereDue() {
    guard isDue else { return }
    markPlayed()
    if !reducesMotion { plays += 1 }
  }

  /// How the burst shows at a moment of its play: how far out its rays lie,
  /// from 1, how far they are turned from where they rest, how opaque they
  /// are, and how large the disc is, from 1.
  private struct Frame {
    var spread: Double
    var turn: Angle
    var opacity: Double
    var pop: Double

    /// The burst still, as it shows where it does not play, and as its play
    /// ends.
    static let still = Frame(spread: 1, turn: .zero, opacity: 1, pop: 1)
  }
}
