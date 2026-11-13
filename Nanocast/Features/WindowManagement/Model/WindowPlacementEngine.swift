import CoreGraphics
import Foundation

enum WindowPlacementEngine {
    enum DockEdge: String, Sendable {
        case bottom, left, right
    }

    struct Screen: Equatable, Sendable {
        let id: Int
        let frame: CGRect
        let visibleFrame: CGRect

        /// Stretches `visibleFrame` out to `frame` on `edge`, leaving the other three edges alone.
        func reclaiming(_ edge: DockEdge) -> Screen {
            var visible = visibleFrame
            switch edge {
            case .bottom: visible.size.height = frame.maxY - visible.minY
            case .left:
                visible.size.width = visible.maxX - frame.minX
                visible.origin.x = frame.minX
            case .right: visible.size.width = frame.maxX - visible.minX
            }
            return Screen(id: id, frame: frame, visibleFrame: visible)
        }
    }

    struct Anchor: Equatable, Sendable {
        /// `min` is left / top, since +Y points down here.
        enum Axis: Equatable, Sendable { case min, center, max }

        var horizontal: Axis
        var vertical: Axis

        static let topLeading = Anchor(horizontal: .min, vertical: .min)
        static let centered = Anchor(horizontal: .center, vertical: .center)

        func place(_ size: CGSize, in slot: CGRect) -> CGRect {
            func origin(
                _ axis: Axis, slotMin: CGFloat, slotLength: CGFloat, length: CGFloat
            )
                -> CGFloat
            {
                switch axis {
                case .min: return slotMin
                case .center: return slotMin + (slotLength - length) / 2
                case .max: return slotMin + slotLength - length
                }
            }
            return CGRect(
                x: origin(
                    horizontal, slotMin: slot.minX, slotLength: slot.width, length: size.width),
                y: origin(vertical, slotMin: slot.minY, slotLength: slot.height, length: size.height),
                width: size.width, height: size.height)
        }
    }

    struct Input: Equatable, Sendable {
        var command: WindowCommand.ID
        var windowFrame: CGRect
        var screens: [Screen]
        var gap: CGFloat
        var step: Int
        var cycle: WindowCycle
        var originScreenID: Int?
        var restoreFrame: CGRect?
        var lastTileCommand: WindowCommand.ID?
        var wrapsDisplays: Bool
        /// Off, a display move keeps the window's size in points.
        var keepsProportions: Bool

        init(
            command: WindowCommand.ID, windowFrame: CGRect, screens: [Screen], gap: CGFloat = 0,
            step: Int = 0, cycle: WindowCycle = .off, originScreenID: Int? = nil,
            restoreFrame: CGRect? = nil, lastTileCommand: WindowCommand.ID? = nil,
            wrapsDisplays: Bool = true, keepsProportions: Bool = true
        ) {
            self.command = command
            self.windowFrame = windowFrame
            self.screens = screens
            self.gap = gap
            self.step = step
            self.cycle = cycle
            self.originScreenID = originScreenID
            self.restoreFrame = restoreFrame
            self.lastTileCommand = lastTileCommand
            self.wrapsDisplays = wrapsDisplays
            self.keepsProportions = keepsProportions
        }
    }

    struct Placement: Equatable, Sendable {
        var frame: CGRect
        var screenID: Int
        var anchor: Anchor
        var resizes: Bool
        /// The tile the window now is, which a later display move re-derives instead of scaling.
        var tile: WindowCommand.ID?
    }

    private static let stepFraction: CGFloat = 0.05
    private static let almostMaximizeFraction: CGFloat = 0.9
    private static let reasonableSizeFraction: CGFloat = 0.6
    private static let reasonableSizeMax = CGSize(width: 1025, height: 900)

    static func placement(for input: Input) -> Placement? {
        guard var placement = geometry(for: input) else { return nil }
        placement.tile = tile(landedBy: input)
        return placement
    }

    /// Off, Keep aspect ratio moves the window in points, so it stops being the tile it was.
    private static func tile(landedBy input: Input) -> WindowCommand.ID? {
        switch input.command {
        case .nextDisplay, .previousDisplay:
            guard input.keepsProportions, let last = input.lastTileCommand, isTileCommand(last)
            else { return nil }
            return last
        default:
            return isTileCommand(input.command) ? input.command : nil
        }
    }

    private static func geometry(for input: Input) -> Placement? {
        guard let command = WindowCommandCatalog.command(id: input.command),
            command.kind == .geometry || command.kind == .restore,
            !input.screens.isEmpty
        else { return nil }

        if command.kind == .restore { return restorePlacement(input) }

        guard let host = screen(containing: input.windowFrame, in: input.screens),
            host.visibleFrame.width > 0, host.visibleFrame.height > 0
        else { return nil }

        switch input.command {
        case .nextDisplay, .previousDisplay:
            return displayPlacement(input, from: host)
        default:
            break
        }

        let gap = sanitizedGap(input.gap, in: host.visibleFrame)

        let step = wrapped(
            input.step,
            into: cycleLength(for: input.command, screens: input.screens, cycle: input.cycle))

        if let half = Half.of(input.command) {
            return halfPlacement(input, half: half, host: host, step: step)
        }
        let base =
            input.command == .centerHalf
            ? centeredFractions(sizeCycle[step]) : tileFractions(input.command)
        if let base {
            let fractions = oriented(base, for: input.command, on: host)
            return tilePlacement(fractions, on: host, gap: gap)
        }

        let canvas = canvas(host.visibleFrame, gap: gap)
        guard canvas.width > 0, canvas.height > 0 else { return nil }
        let current = input.windowFrame

        switch input.command {
        case .maximize:
            return Placement(
                frame: canvas, screenID: host.id, anchor: .topLeading, resizes: true)

        case .almostMaximize:
            let size = CGSize(
                width: canvas.width * almostMaximizeFraction,
                height: canvas.height * almostMaximizeFraction)
            return Placement(
                frame: rounded(Anchor.centered.place(size, in: canvas)), screenID: host.id,
                anchor: .centered, resizes: true)

        case .reasonableSize:
            let size = CGSize(
                width: min(canvas.width * reasonableSizeFraction, reasonableSizeMax.width),
                height: min(canvas.height * reasonableSizeFraction, reasonableSizeMax.height))
            return Placement(
                frame: rounded(Anchor.centered.place(size, in: canvas)), screenID: host.id,
                anchor: .centered, resizes: true)

        case .maximizeHeight:
            let frame = CGRect(
                x: current.minX, y: canvas.minY, width: current.width, height: canvas.height)
            return Placement(
                frame: rounded(clamped(frame, into: canvas)), screenID: host.id,
                anchor: .topLeading, resizes: true)

        case .maximizeWidth:
            let frame = CGRect(
                x: canvas.minX, y: current.minY, width: canvas.width, height: current.height)
            return Placement(
                frame: rounded(clamped(frame, into: canvas)), screenID: host.id,
                anchor: .topLeading, resizes: true)

        case .center:
            let size = CGSize(
                width: min(current.width, canvas.width), height: min(current.height, canvas.height))
            return Placement(
                frame: rounded(Anchor.centered.place(size, in: canvas)), screenID: host.id,
                anchor: .centered, resizes: true)

        case .makeLarger, .makeSmaller:
            return Placement(
                frame: resized(current, in: canvas, larger: input.command == .makeLarger),
                screenID: host.id, anchor: .centered, resizes: true)

        case .moveLeft, .moveRight, .moveUp, .moveDown, .moveToLeftEdge, .moveToRightEdge,
            .moveToTopEdge, .moveToBottomEdge:
            guard !current.isEmpty else { return nil }
            return Placement(
                frame: shifted(current, in: canvas, command: input.command), screenID: host.id,
                anchor: .topLeading, resizes: false)

        default:
            return nil
        }
    }

    static func screen(containing frame: CGRect, in screens: [Screen]) -> Screen? {
        guard !screens.isEmpty else { return nil }
        var best: (screen: Screen, area: CGFloat)?
        for screen in screens {
            let overlap = screen.frame.intersection(frame)
            let area = overlap.isNull ? 0 : overlap.width * overlap.height
            if area > (best?.area ?? 0) { best = (screen, area) }
        }
        if let best, best.area > 0 { return best.screen }
        let centre = CGPoint(x: frame.midX, y: frame.midY)
        return screens.first { $0.frame.contains(centre) } ?? screens.first
    }

    static func ordered(_ screens: [Screen]) -> [Screen] {
        screens.sorted {
            $0.frame.minX != $1.frame.minX
                ? $0.frame.minX < $1.frame.minX : $0.frame.minY < $1.frame.minY
        }
    }

    private static func displayPlacement(_ input: Input, from host: Screen) -> Placement? {
        let ordered = ordered(input.screens)
        guard ordered.count > 1, let index = ordered.firstIndex(where: { $0.id == host.id })
        else { return nil }
        let next = index + (input.command == .nextDisplay ? 1 : -1)
        guard input.wrapsDisplays || ordered.indices.contains(next) else { return nil }
        let destination = ordered[(next + ordered.count) % ordered.count]
        let frame = moved(input, from: host, to: destination)
        return Placement(
            frame: frame, screenID: destination.id, anchor: .centered, resizes: true)
    }

    private static func moved(_ input: Input, from: Screen, to: Screen) -> CGRect {
        let frame = input.windowFrame
        let targetGap = sanitizedGap(input.gap, in: to.visibleFrame)
        let source = canvas(from.visibleFrame, gap: sanitizedGap(input.gap, in: from.visibleFrame))
        let target = canvas(to.visibleFrame, gap: targetGap)
        guard input.keepsProportions else {
            let kept = CGRect(
                x: target.minX + frame.minX - source.minX,
                y: target.minY + frame.minY - source.minY,
                width: min(to.visibleFrame.width, frame.width),
                height: min(to.visibleFrame.height, frame.height))
            return rounded(clamped(kept, into: to.visibleFrame))
        }
        if let lastTile = input.lastTileCommand, let base = tileFractions(lastTile) {
            let fractions = oriented(base, for: lastTile, on: to)
            return tile(
                to.visibleFrame, x0: fractions.x0, x1: fractions.x1, y0: fractions.y0,
                y1: fractions.y1, gap: targetGap)
        }
        guard source.width > 0, source.height > 0 else { return frame }
        let relativeX = (frame.minX - source.minX) / source.width
        let relativeY = (frame.minY - source.minY) / source.height
        let scaled = CGRect(
            x: target.minX + relativeX * target.width,
            y: target.minY + relativeY * target.height,
            width: min(to.visibleFrame.width, frame.width / source.width * target.width),
            height: min(to.visibleFrame.height, frame.height / source.height * target.height))
        return rounded(clamped(scaled, into: to.visibleFrame))
    }

    private static func restorePlacement(_ input: Input) -> Placement? {
        guard let restoreFrame = input.restoreFrame,
            let host = screen(containing: restoreFrame, in: input.screens)
        else { return nil }
        let overlap = host.visibleFrame.intersection(restoreFrame)
        let stranded = overlap.isNull || overlap.width < 40 || overlap.height < 40
        let frame =
            stranded
            ? rounded(
                clamped(
                    Anchor.centered.place(restoreFrame.size, in: host.visibleFrame),
                    into: host.visibleFrame))
            : restoreFrame
        return Placement(frame: frame, screenID: host.id, anchor: .centered, resizes: true)
    }

    private struct Fractions {
        var x0: CGFloat
        var x1: CGFloat
        var y0: CGFloat
        var y1: CGFloat
        var anchor: Anchor

        var transposed: Fractions {
            Fractions(
                x0: y0, x1: y1, y0: x0, y1: x1,
                anchor: Anchor(horizontal: anchor.vertical, vertical: anchor.horizontal))
        }
    }

    private static let oneThird: CGFloat = 1.0 / 3.0
    private static let twoThirds: CGFloat = 2.0 / 3.0

    /// Named by order rather than by side, so a portrait screen stacks them top to bottom.
    private static let followsLongSide: Set<WindowCommand.ID> = [
        .firstThreeFourths, .lastThreeFourths, .firstThird, .centerThird, .lastThird,
        .firstTwoThirds, .lastTwoThirds, .centerHalf, .centerTwoThirds
    ]

    /// Reads the display's `frame`, so a side or bottom Dock never decides the orientation.
    private static func oriented(
        _ fractions: Fractions, for command: WindowCommand.ID, on screen: Screen
    ) -> Fractions {
        let portrait = screen.frame.height > screen.frame.width
        return portrait && followsLongSide.contains(command) ? fractions.transposed : fractions
    }

    private struct Half {
        enum Axis { case horizontal, vertical }
        enum Edge { case leading, trailing }

        var axis: Axis
        var edge: Edge

        static func of(_ command: WindowCommand.ID) -> Half? {
            switch command {
            case .leftHalf: Half(axis: .horizontal, edge: .leading)
            case .rightHalf: Half(axis: .horizontal, edge: .trailing)
            case .topHalf: Half(axis: .vertical, edge: .leading)
            case .bottomHalf: Half(axis: .vertical, edge: .trailing)
            default: nil
            }
        }

        func fractions(_ fraction: CGFloat) -> Fractions {
            let leads = edge == .leading
            let span: (CGFloat, CGFloat) = leads ? (0, fraction) : (1 - fraction, 1)
            let along: Anchor.Axis = leads ? .min : .max
            switch axis {
            case .horizontal:
                return Fractions(
                    x0: span.0, x1: span.1, y0: 0, y1: 1,
                    anchor: Anchor(horizontal: along, vertical: .min))
            case .vertical:
                return Fractions(
                    x0: 0, x1: 1, y0: span.0, y1: span.1,
                    anchor: Anchor(horizontal: .min, vertical: along))
            }
        }
    }

    private static let sizeCycle: [CGFloat] = [0.5, oneThird, twoThirds]

    static func cycleLength(
        for command: WindowCommand.ID, screens: [Screen], cycle: WindowCycle
    ) -> Int {
        guard WindowCommandCatalog.command(id: command)?.cyclesOnRepeat == true else { return 1 }
        switch cycle {
        case .off: return 1
        case .sizes: return sizeCycle.count
        case .displays: return screens.count > 1 && Half.of(command) != nil ? screens.count * 2 : 1
        }
    }

    private static func halfPlacement(
        _ input: Input, half: Half, host: Screen, step: Int
    ) -> Placement {
        guard input.cycle == .displays else {
            return tilePlacement(half.fractions(sizeCycle[step]), on: host, gap: input.gap)
        }
        let strip = ordered(input.screens)
        guard strip.count > 1,
            let originIndex = strip.firstIndex(where: { $0.id == input.originScreenID })
                ?? strip.firstIndex(where: { $0.id == host.id })
        else {
            return tilePlacement(half.fractions(0.5), on: host, gap: input.gap)
        }
        let leads = half.edge == .leading
        let slot = wrapped(
            originIndex * 2 + (leads ? 0 : 1) + (leads ? -step : step), into: strip.count * 2)
        let edge: Half.Edge = slot.isMultiple(of: 2) ? .leading : .trailing
        return tilePlacement(
            Half(axis: half.axis, edge: edge).fractions(0.5), on: strip[slot / 2], gap: input.gap)
    }

    private static func tilePlacement(
        _ fractions: Fractions, on screen: Screen, gap: CGFloat
    ) -> Placement {
        let frame = tile(
            screen.visibleFrame, x0: fractions.x0, x1: fractions.x1, y0: fractions.y0,
            y1: fractions.y1, gap: sanitizedGap(gap, in: screen.visibleFrame))
        return Placement(
            frame: frame, screenID: screen.id, anchor: fractions.anchor, resizes: true)
    }

    private static func centeredFractions(_ width: CGFloat) -> Fractions {
        Fractions(
            x0: (1 - width) / 2, x1: (1 + width) / 2, y0: 0, y1: 1,
            anchor: Anchor(horizontal: .center, vertical: .min))
    }

    private static func tileFractions(_ command: WindowCommand.ID) -> Fractions? {
        if let half = Half.of(command) { return half.fractions(0.5) }
        switch command {
        case .topLeftQuarter:
            return Fractions(x0: 0, x1: 0.5, y0: 0, y1: 0.5, anchor: .topLeading)
        case .topRightQuarter:
            return Fractions(
                x0: 0.5, x1: 1, y0: 0, y1: 0.5, anchor: Anchor(horizontal: .max, vertical: .min))
        case .bottomLeftQuarter:
            return Fractions(
                x0: 0, x1: 0.5, y0: 0.5, y1: 1, anchor: Anchor(horizontal: .min, vertical: .max))
        case .bottomRightQuarter:
            return Fractions(
                x0: 0.5, x1: 1, y0: 0.5, y1: 1, anchor: Anchor(horizontal: .max, vertical: .max))

        case .firstThreeFourths:
            return Fractions(x0: 0, x1: 0.75, y0: 0, y1: 1, anchor: .topLeading)
        case .lastThreeFourths:
            return Fractions(
                x0: 0.25, x1: 1, y0: 0, y1: 1, anchor: Anchor(horizontal: .max, vertical: .min))

        case .firstThird:
            return Fractions(x0: 0, x1: oneThird, y0: 0, y1: 1, anchor: .topLeading)
        case .centerThird:
            return Fractions(
                x0: oneThird, x1: twoThirds, y0: 0, y1: 1,
                anchor: Anchor(horizontal: .center, vertical: .min))
        case .lastThird:
            return Fractions(
                x0: twoThirds, x1: 1, y0: 0, y1: 1,
                anchor: Anchor(horizontal: .max, vertical: .min))
        case .firstTwoThirds:
            return Fractions(x0: 0, x1: twoThirds, y0: 0, y1: 1, anchor: .topLeading)
        case .lastTwoThirds:
            return Fractions(
                x0: oneThird, x1: 1, y0: 0, y1: 1,
                anchor: Anchor(horizontal: .max, vertical: .min))

        case .centerHalf:
            return centeredFractions(0.5)
        case .centerTwoThirds:
            return Fractions(
                x0: oneThird / 2, x1: 1 - oneThird / 2, y0: 0, y1: 1,
                anchor: Anchor(horizontal: .center, vertical: .min))

        default:
            return nil
        }
    }

    static func isTileCommand(_ command: WindowCommand.ID) -> Bool {
        tileFractions(command) != nil
    }

    static func tile(
        _ visible: CGRect, x0: CGFloat, x1: CGFloat, y0: CGFloat, y1: CGFloat, gap: CGFloat
    ) -> CGRect {
        let left = visible.minX + x0 * visible.width + (x0 == 0 ? gap : gap / 2)
        let right = visible.minX + x1 * visible.width - (x1 == 1 ? gap : gap / 2)
        let top = visible.minY + y0 * visible.height + (y0 == 0 ? gap : gap / 2)
        let bottom = visible.minY + y1 * visible.height - (y1 == 1 ? gap : gap / 2)
        return rounded(
            CGRect(
                x: left, y: top, width: max(1, right - left), height: max(1, bottom - top)))
    }

    static func canvas(_ visible: CGRect, gap: CGFloat) -> CGRect {
        rounded(visible.insetBy(dx: gap, dy: gap))
    }

    private static func minimumSize(in canvas: CGRect) -> CGSize {
        CGSize(
            width: min(canvas.width, max(200, canvas.width * 0.15)),
            height: min(canvas.height, max(150, canvas.height * 0.15)))
    }

    private static func evenStep(_ dimension: CGFloat) -> CGFloat {
        max(2, (dimension * stepFraction / 2).rounded() * 2)
    }

    private static func resized(_ frame: CGRect, in canvas: CGRect, larger: Bool) -> CGRect {
        let direction: CGFloat = larger ? 1 : -1
        let floorSize = minimumSize(in: canvas)
        let width = min(
            canvas.width, max(floorSize.width, frame.width + direction * evenStep(canvas.width)))
        let height = min(
            canvas.height, max(floorSize.height, frame.height + direction * evenStep(canvas.height)))
        let centred = CGRect(
            x: frame.minX - (width - frame.width) / 2, y: frame.minY - (height - frame.height) / 2,
            width: width, height: height)
        return rounded(clamped(centred, into: canvas))
    }

    private static func shifted(
        _ frame: CGRect, in canvas: CGRect, command: WindowCommand.ID
    )
        -> CGRect
    {
        let dx = (canvas.width * stepFraction).rounded()
        let dy = (canvas.height * stepFraction).rounded()
        var moved = frame
        switch command {
        case .moveLeft: moved.origin.x -= dx
        case .moveRight: moved.origin.x += dx
        case .moveUp: moved.origin.y -= dy
        case .moveDown: moved.origin.y += dy
        case .moveToLeftEdge: moved.origin.x = canvas.minX
        case .moveToRightEdge: moved.origin.x = canvas.maxX - frame.width
        case .moveToTopEdge: moved.origin.y = canvas.minY
        case .moveToBottomEdge: moved.origin.y = canvas.maxY - frame.height
        default: break
        }
        return rounded(clamped(moved, into: canvas))
    }

    static func rounded(_ rect: CGRect) -> CGRect {
        let minX = rect.minX.rounded()
        let minY = rect.minY.rounded()
        let maxX = rect.maxX.rounded()
        let maxY = rect.maxY.rounded()
        return CGRect(x: minX, y: minY, width: max(0, maxX - minX), height: max(0, maxY - minY))
    }

    static func clamped(_ frame: CGRect, into box: CGRect) -> CGRect {
        let x = min(max(frame.minX, box.minX), max(box.minX, box.maxX - frame.width))
        let y = min(max(frame.minY, box.minY), max(box.minY, box.maxY - frame.height))
        return CGRect(x: x, y: y, width: frame.width, height: frame.height)
    }

    static let gapRange = 0...64

    static func sanitizedGap(_ gap: CGFloat, in visible: CGRect) -> CGFloat {
        guard gap.isFinite, gap > 0, visible.width > 0, visible.height > 0 else { return 0 }
        return min(gap, min(visible.width, visible.height) / 10)
    }

    private static func wrapped(_ value: Int, into length: Int) -> Int {
        ((value % length) + length) % length
    }
}
