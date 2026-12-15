import XCTest

final class SuishengHostIntegrationTests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func testInjectedSuishengEntryOpensComponentAndReturns() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-reset-languages"]
        app.launch()

        let entry = app.buttons["随声"]
        XCTAssertTrue(entry.waitForExistence(timeout: 20), "注入的随声悬浮按钮没有出现")

        entry.tap()

        let close = app.buttons["关闭随声同传"]
        XCTAssertTrue(close.waitForExistence(timeout: 20), "随声组件页面没有打开")
        close.tap()

        XCTAssertTrue(entry.waitForExistence(timeout: 20), "关闭组件后悬浮按钮没有恢复")
    }
}
