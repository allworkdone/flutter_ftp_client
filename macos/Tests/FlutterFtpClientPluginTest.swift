import Cocoa
import FlutterMacOS
import XCTest

@testable import flutter_ftp_client

class FlutterFtpClientPluginTest: XCTestCase {

  func testEcho() {
    let plugin = FlutterFtpClientPlugin()

    let call = FlutterMethodCall(methodName: "getPlatformVersion", arguments: [])

    let resultExpectation = expectation(description: "result block is called")
    var result: Any?
    plugin.handle(call) { value in
      result = value
      resultExpectation.fulfill()
    }

    waitForExpectations(timeout: 1)
    XCTAssertNotNil(result)
 }
}
