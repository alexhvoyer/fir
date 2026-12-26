import SwiftUI

/// The address capsule's glass on its way to the overview's bar: round drops split off its left end.
/// Drawn by hand: in the system's `GlassEffectContainer` sheets grew out of a black shape.
struct BarGlass: Shape {
    /// How many drops split off.
    var drops = 0
    /// 0 is the whole capsule, 1 has every drop a full gap apart.
    var split: CGFloat = 0

    nonisolated static let gap: CGFloat = 10

    /// How far each drop has moved from the next.
    nonisolated static func step(_ split: CGFloat, height: CGFloat) -> CGFloat { split * (height + gap) }

    nonisolated func path(in rect: CGRect) -> Path {
        let r = rect.height / 2
        let step = Self.step(split, height: rect.height)
        // The system's own capsule path at rest, so the bar's glass is drawn as any other capsule.
        guard drops > 0, step > 1, r > 0 else { return Capsule().path(in: rect) }
        let y = rect.midY
        let last = rect.minX + r + step * CGFloat(drops)
        let right = max(last, rect.maxX - r)
        // The neck is a circle touching both drops from outside; it tightens as they part, then breaks.
        let neck = r * (0.58 - 0.46 * min(1, max(0, (step / r - 1) / 1.25)))
        let reach = r + neck
        let half = step / 2
        let lift = reach > half ? (reach * reach - half * half).squareRoot() : 0
        guard lift - neck > 0.5 else {
            var path = Path()
            for drop in 0..<drops {
                path.addEllipse(in: CGRect(x: rect.minX + step * CGFloat(drop), y: rect.minY, width: r * 2, height: r * 2))
            }
            path.addPath(Capsule().path(in: CGRect(x: last - r, y: rect.minY, width: right - last + r * 2, height: r * 2)))
            return path
        }
        let touch = atan2(lift, half)
        var path = Path()
        func arc(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, from: CGFloat, by delta: CGFloat) {
            path.addRelativeArc(center: CGPoint(x: x, y: y), radius: radius, startAngle: .radians(from), delta: .radians(delta))
        }
        // Clockwise on screen: the right end, the bottom to the left, the first drop, the top back.
        path.move(to: CGPoint(x: last, y: rect.minY))
        arc(right, y, r, from: -.pi / 2, by: .pi)
        arc(last, y, r, from: .pi / 2, by: .pi / 2 - touch)
        for drop in stride(from: drops - 1, through: 0, by: -1) {
            let x = rect.minX + r + step * CGFloat(drop)
            arc(x + half, y + lift, neck, from: -touch, by: 2 * touch - .pi)
            arc(x, y, r, from: touch, by: drop == 0 ? 2 * (.pi - touch) : .pi - 2 * touch)
        }
        for drop in 0..<drops {
            let x = rect.minX + r + step * CGFloat(drop)
            arc(x + half, y - lift, neck, from: .pi - touch, by: 2 * touch - .pi)
            arc(x + step, y, r, from: .pi + touch, by: drop == drops - 1 ? .pi / 2 - touch : .pi - 2 * touch)
        }
        path.closeSubpath()
        return path
    }
}

/// What the overview's bar shows, for the page's bar to turn into.
struct OverviewBar: Equatable {
    var labels: [String] = []
    var selected = 0
    var hasMore = false
}

extension View {
    /// Swaps a bar's symbols or text in place, one gone before the other can be read. `room`, 0 to 1, is how much
    /// the glass still holds: a flick splits it early.
    func barSwap(_ shown: Bool, room: CGFloat) -> some View {
        modifier(BarSwap(shown: shown ? 1 : 0, room: room))
            // Its own quarter of a second whatever moves the page, and at once when that is.
            .transaction(value: shown) { if $0.animation != nil { $0.animation = .easeOut(duration: 0.25) } }
    }
}

extension View {
    /// `barSwap` for the page's own symbols, in the page's `scheme`: they vanished as the glass turned dark for
    /// Private's overview.
    func pageSwap(_ shown: Bool, room: CGFloat, scheme: ColorScheme) -> some View {
        environment(\.colorScheme, scheme).barSwap(shown, room: room)
    }
}

/// Frame by frame: a plain opacity animation in the bar's glass drew only its last frame.
private struct BarSwap: ViewModifier, Animatable {
    var shown: CGFloat
    let room: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var animatableData: CGFloat {
        get { shown }
        set { shown = newValue }
    }

    func body(content: Content) -> some View {
        let presence = min(1, max(0, (shown - 0.35) / 0.65)) * min(1, max(0, room))
        content
            .scaleEffect(reduceMotion ? 1 : 0.7 + 0.3 * presence)
            // At rest a blur nobody sees still cost its pass.
            .blur(radius: reduceMotion || presence == 0 ? 0 : 4 * (1 - presence))
            // Never quite nothing: a view at zero is taken out of the glass, and put back while a finger presses it,
            // it kept the pressed size for good.
            .opacity(max(presence, 0.002))
    }
}
