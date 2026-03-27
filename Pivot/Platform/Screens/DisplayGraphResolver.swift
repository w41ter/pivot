import CoreGraphics
import Foundation

protocol DisplayGraphResolving {
    func neighboringScreen(
        from source: ScreenDescriptor,
        direction: DisplayDirection,
        screens: [ScreenDescriptor]
    ) -> ScreenDescriptor?
}

struct DisplayGraphResolver: DisplayGraphResolving {
    func neighboringScreen(
        from source: ScreenDescriptor,
        direction: DisplayDirection,
        screens: [ScreenDescriptor]
    ) -> ScreenDescriptor? {
        let candidates = screens
            .filter { $0.id != source.id }
            .compactMap { screen in
                scoreCandidate(screen, from: source, direction: direction)
            }
            .sorted(by: compareCandidates)

        return candidates.first?.screen
    }

    private func scoreCandidate(
        _ candidate: ScreenDescriptor,
        from source: ScreenDescriptor,
        direction: DisplayDirection
    ) -> CandidateScore? {
        let sourceFrame = source.frame
        let candidateFrame = candidate.frame

        let primaryDistance: CGFloat
        let secondaryOffset: CGFloat
        let overlap: CGFloat

        switch direction {
        case .left:
            primaryDistance = sourceFrame.minX - candidateFrame.maxX
            guard primaryDistance >= 0 else { return nil }
            secondaryOffset = abs(sourceFrame.midY - candidateFrame.midY)
            overlap = overlapLength(sourceFrame.minY...sourceFrame.maxY, candidateFrame.minY...candidateFrame.maxY)
        case .right:
            primaryDistance = candidateFrame.minX - sourceFrame.maxX
            guard primaryDistance >= 0 else { return nil }
            secondaryOffset = abs(sourceFrame.midY - candidateFrame.midY)
            overlap = overlapLength(sourceFrame.minY...sourceFrame.maxY, candidateFrame.minY...candidateFrame.maxY)
        case .up:
            primaryDistance = candidateFrame.minY - sourceFrame.maxY
            guard primaryDistance >= 0 else { return nil }
            secondaryOffset = abs(sourceFrame.midX - candidateFrame.midX)
            overlap = overlapLength(sourceFrame.minX...sourceFrame.maxX, candidateFrame.minX...candidateFrame.maxX)
        case .down:
            primaryDistance = sourceFrame.minY - candidateFrame.maxY
            guard primaryDistance >= 0 else { return nil }
            secondaryOffset = abs(sourceFrame.midX - candidateFrame.midX)
            overlap = overlapLength(sourceFrame.minX...sourceFrame.maxX, candidateFrame.minX...candidateFrame.maxX)
        }

        return CandidateScore(
            screen: candidate,
            primaryDistance: primaryDistance,
            overlap: overlap,
            secondaryOffset: secondaryOffset
        )
    }

    private func compareCandidates(_ lhs: CandidateScore, _ rhs: CandidateScore) -> Bool {
        if lhs.primaryDistance != rhs.primaryDistance {
            return lhs.primaryDistance < rhs.primaryDistance
        }

        if lhs.overlap != rhs.overlap {
            return lhs.overlap > rhs.overlap
        }

        if lhs.secondaryOffset != rhs.secondaryOffset {
            return lhs.secondaryOffset < rhs.secondaryOffset
        }

        return lhs.screen.index < rhs.screen.index
    }

    private func overlapLength(_ lhs: ClosedRange<CGFloat>, _ rhs: ClosedRange<CGFloat>) -> CGFloat {
        max(0, min(lhs.upperBound, rhs.upperBound) - max(lhs.lowerBound, rhs.lowerBound))
    }
}

private struct CandidateScore {
    let screen: ScreenDescriptor
    let primaryDistance: CGFloat
    let overlap: CGFloat
    let secondaryOffset: CGFloat
}
