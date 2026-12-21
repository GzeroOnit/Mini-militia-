import XCTest
import UIKit

final class EditorTests: XCTestCase {
    @MainActor
    func testWorkspaces() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launch()
        let projects = app.buttons["Projects"]
        XCTAssertTrue(projects.waitForExistence(timeout: 15))
        projects.tap()
        let example = app.buttons["OpenExample"].firstMatch
        XCTAssertTrue(example.waitForExistence(timeout: 15))
        example.tap()
        XCTAssertTrue(app.staticTexts["Saved"].waitForExistence(timeout: 20))
        for orientation in [UIDeviceOrientation.landscapeLeft, .portrait] {
            XCUIDevice.shared.orientation = orientation
            for label in ["Model", "Animate", "Preview"] {
                let button = app.buttons[label].firstMatch
                XCTAssertTrue(button.waitForExistence(timeout: 10), "Missing \(label)")
                XCTAssertTrue(button.isHittable, "Obscured \(label)")
                button.tap()
                if label == "Model" && orientation == .portrait {
                    app.buttons["Layers"].firstMatch.tap()
                    XCTAssertTrue(app.staticTexts["PARTS"].waitForExistence(timeout: 5))
                    app.buttons["Inspector"].firstMatch.tap()
                }
                if label == "Animate" {
                    XCTAssertTrue(app.staticTexts["MOTION"].waitForExistence(timeout: 5))
                }
                if label == "Preview" {
                    XCTAssertFalse(app.buttons["Layers"].firstMatch.exists)
                    let next = app.buttons["Next frame"].firstMatch
                    XCTAssertTrue(next.waitForExistence(timeout: 5))
                    next.tap()
                    XCTAssertTrue(app.staticTexts["F 1"].waitForExistence(timeout: 5))
                    app.buttons["Previous frame"].firstMatch.tap()
                }
                let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                image.name = "\(orientation.isLandscape ? "Landscape" : "Portrait")-\(label)"
                image.lifetime = .keepAlways
                add(image)
            }
        }
    }
}
