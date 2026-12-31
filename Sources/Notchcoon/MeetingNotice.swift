import SwiftUI

/// The notice of a meeting with a link to join, in place of the closed notch. Its color is its own and not the style's: it has to stand out from everything.
struct MeetingNotice: View {
    let meeting: Meeting
    let layout: NotchLayout
    let onJoin: () -> Void
    let onDismiss: () -> Void

    /// Of the outline, its glow and the bell. Seen on black and on a white wallpaper.
    static let color = RGB(0xFF6000)

    static var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(bottomLeadingRadius: sized(28), bottomTrailingRadius: sized(28), style: .continuous)
    }

    var body: some View {
        HStack(spacing: sized(14)) {
            RingingBell().foregroundStyle(Self.color.color)
            VStack(alignment: .leading, spacing: sized(2)) {
                Text(meeting.title).font(.system(size: sized(19), weight: .bold)).lineLimit(2)
                MeetingCountdown(meeting: meeting).font(.system(size: sized(16), weight: .semibold))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button(action: onJoin) {
                Text("Join").font(.system(size: sized(18), weight: .bold)).foregroundStyle(.black).fixedSize()
                    .padding(.horizontal, sized(26))
                    .frame(height: sized(48))
                    .background(.white, in: .capsule)
                    .contentShape(.capsule)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Join \(meeting.title)")
            .help(meeting.joinURL?.host() ?? "")
            IconButton("Dismiss \(meeting.title)", symbol: "xmark", size: sized(14), area: max(28, sized(32)), action: onDismiss)
                .fontWeight(.bold)
                .background(.white.opacity(0.2), in: .rect(cornerRadius: 8, style: .continuous))
        }
        .padding(.leading, sized(20))
        .padding(.trailing, sized(18))
        .frame(height: layout.noticeHeight)
        .padding(.top, layout.notch.height)
        .frame(maxWidth: .infinity)
        .overlay {
            // No line along the edge of the screen: it stays past it.
            Self.shape.strokeBorder(Self.color.color, lineWidth: 4).padding(.top, -4).allowsHitTesting(false)
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }
}

/// Changes to "now" exactly when it starts.
struct MeetingCountdown: View {
    let meeting: Meeting

    var body: some View {
        TimelineView(.periodic(from: meeting.start - 60, by: 60)) { context in
            Text(meeting.countdown(at: context.date) ?? "now").monospacedDigit()
        }
    }
}

/// Light around the notice, in a window of its own that lets the clicks through.
struct NoticeGlow: View {
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        // Gently, once a second. Faster than three times a second could cause seizures.
        light.phaseAnimator(reducesMotion ? [1] : [0.6, 1]) { $0.opacity($1) } animation: { _ in .easeInOut(duration: 0.5) }
            .accessibilityHidden(true)
    }

    private var light: some View {
        MeetingNotice.shape.fill(MeetingNotice.color.color)
            .padding(.horizontal, NotchLayout.glowMargin - 6)
            .padding(.bottom, NotchLayout.glowMargin - 6)
            // Past the edge of the screen, or it would fade there too.
            .padding(.top, -NotchLayout.glowMargin)
            .blur(radius: 14)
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
