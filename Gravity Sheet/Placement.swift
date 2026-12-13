// Copyright © 2026 Wouldn’t It Be Great

import Foundation

enum Side: String, Codable, CaseIterable { case left = "Left", right = "Right" }
enum Origin: String, Codable, CaseIterable { case left = "Left", hinge = "Hinge", right = "Right" }

func placement(origin: Origin, follow: Bool, tilt: Bool, level: Side?, baseline: Side?) -> Side? {
    if follow, let side = Side(rawValue: origin.rawValue) { return side }
    if tilt { return level ?? baseline }
    return baseline
}

// Portrait, inward book fold, hinge along device Y. Compare absolute normal projections.
func estimatedLevel(x: Double, z: Double, opening: Double, reference: Side) -> Side? {
    let bend = (180 - opening) * .pi / 180
    let other = abs(z * cos(bend) + (reference == .left ? -x : x) * sin(bend))
    guard abs(abs(z) - other) > 0.08 else { return nil }
    if abs(z) > other { return reference }
    return reference == .left ? .right : .left
}
