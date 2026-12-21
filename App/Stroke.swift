import UIKit

final class Stroke: UIPanGestureRecognizer {
    private(set) var pressure = 1.0

    override func touchesMoved(_ touches:Set<UITouch>,with event:UIEvent) {
        if let pencil = touches.first(where:{$0.type == .pencil}),pencil.maximumPossibleForce > 0 {
            pressure = min(1,max(0.08,pencil.force/pencil.maximumPossibleForce))
        }
        super.touchesMoved(touches,with:event)
    }
    override func reset() {
        super.reset()
        pressure = 1
    }
}
