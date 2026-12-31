import SwiftUI

/// The notice of a meeting, in place of the closed notch. Its colors are its own and not the style's: it has to stand out from everything.
struct MeetingNotice: View {
    let meeting: Meeting
    let layout: NotchLayout
    let onJoin: () -> Void
    let onDismiss: () -> Void

    /// Dark enough for white text.
    static let fill = RGB(0xD93A00)
    static let glow = RGB(0xFF6A00)

    static var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(bottomLeadingRadius: sized(28), bottomTrailingRadius: sized(28), style: .continuous)
    }

    var body: some View {
        HStack(spacing: sized(14)) {
            RingingBell()
            VStack(alignment: .leading, spacing: sized(2)) {
                Text(meeting.title).font(.system(size: sized(19), weight: .bold)).lineLimit(2)
                // Changes to "now" exactly when it starts.
                TimelineView(.periodic(from: meeting.start - 60, by: 60)) { context in
                    Text(meeting.countdown(at: context.date) ?? "now").font(.system(size: sized(16), weight: .semibold)).monospacedDigit()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if let url = meeting.joinURL {
                Button(action: onJoin) {
                    Text("Join").font(.system(size: sized(18), weight: .bold)).foregroundStyle(.black).fixedSize()
                        .padding(.horizontal, sized(26))
                        .frame(height: sized(48))
                        .background(.white, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Join \(meeting.title)")
                .help(url.host() ?? "")
            }
            IconButton("Dismiss \(meeting.title)", symbol: "xmark", size: sized(14), area: max(28, sized(32)), action: onDismiss)
                .fontWeight(.bold)
                .background(.black.opacity(0.25), in: .rect(cornerRadius: 8, style: .continuous))
        }
        .padding(.leading, sized(20))
        .padding(.trailing, sized(18))
        .frame(height: layout.noticeHeight)
        .padding(.top, layout.notch.height)
        .frame(maxWidth: .infinity)
        .background {
            // Black beside the camera, so it grows out of the notch.
            LinearGradient(stops: [
                .init(color: .black, location: 0.7 * layout.notch.height / (layout.notch.height + layout.noticeHeight)),
                .init(color: Self.fill.color, location: (layout.notch.height + sized(14)) / (layout.notch.height + layout.noticeHeight)),
            ], startPoint: .top, endPoint: .bottom)
        }
        .overlay {
            Self.shape.strokeBorder(Color(.sRGB, red: 1, green: 0.85, blue: 0.6), lineWidth: 3)
                .mask(LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .center))
                .pulsing()
                .allowsHitTesting(false)
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }
}

/// Light around the notice, in a window of its own that lets the clicks through.
struct NoticeGlow: View {
    var body: some View {
        MeetingNotice.shape.fill(MeetingNotice.glow.color)
            .padding(.horizontal, NotchLayout.glowMargin - 6)
            .padding(.bottom, NotchLayout.glowMargin - 6)
            // Past the edge of the screen, or it would fade there too.
            .padding(.top, -NotchLayout.glowMargin)
            .blur(radius: 14)
            .pulsing()
            .accessibilityHidden(true)
    }
}

private struct RingingBell: View {
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        Group {
            if reducesMotion {
                bell
            } else {
                bell.keyframeAnimator(initialValue: 0.0, repeating: true) { bell, angle in
                    bell.rotationEffect(.degrees(angle), anchor: .top)
                } keyframes: { _ in
                    KeyframeTrack {
                        CubicKeyframe(28, duration: 0.1)
                        CubicKeyframe(-26, duration: 0.17)
                        CubicKeyframe(24, duration: 0.17)
                        CubicKeyframe(-20, duration: 0.17)
                        CubicKeyframe(13, duration: 0.16)
                        CubicKeyframe(-6, duration: 0.15)
                        CubicKeyframe(0, duration: 0.13)
                        LinearKeyframe(0, duration: 0.6)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private var bell: some View { Image(systemName: "bell.fill").font(.system(size: sized(40))).frame(width: sized(50)) }
}

private extension View {
    func pulsing() -> some View { modifier(Pulse()) }
}

/// Once a second. Faster than three times a second could cause seizures.
private struct Pulse: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    func body(content: Content) -> some View {
        if reducesMotion {
            content
        } else {
            content.phaseAnimator([0.3, 1]) { $0.opacity($1) } animation: { _ in .easeInOut(duration: 0.5) }
        }
    }
}
