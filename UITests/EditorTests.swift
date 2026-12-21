import XCTest
import UIKit

final class EditorTests: XCTestCase {
    @MainActor
    func testWorkspaces() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launch()
        for orientation in [UIDeviceOrientation.landscapeLeft, .portrait] {
            XCUIDevice.shared.orientation = orientation
            for label in ["Model", "Animate", "Preview"] {
                let button = app.buttons[label].firstMatch
                XCTAssertTrue(button.waitForExistence(timeout: 10), "Missing \(label)")
                XCTAssertTrue(button.isHittable, "Obscured \(label)")
                button.tap()
                let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                image.name = "\(orientation.isLandscape ? "Landscape" : "Portrait")-\(label)"
                image.lifetime = .keepAlways
                add(image)
            }
        }
    }
}
