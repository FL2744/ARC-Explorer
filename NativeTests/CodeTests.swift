import XCTest
@testable import ARC_Explorer
final class CodeTests:XCTestCase {
 func testDotenvRoundTripAndPermissions()throws{
  let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString);try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true);defer{try? FileManager.default.removeItem(at:dir)}
  let file=dir.appendingPathComponent(".env");try "OTHER='keep me'\n".write(to:file,atomically:true,encoding:.utf8)
  let key="test-only-$quoted\\value\"with spaces";try EnvFile.save(key:key,base:"https://example.invalid/api/v1",to:file)
  XCTAssertEqual(EnvFile.read(file)["ARC_API_KEY"],key);XCTAssertEqual(EnvFile.read(file)["OTHER"],"keep me")
  XCTAssertEqual((try FileManager.default.attributesOfItem(atPath:file.path)[.posixPermissions] as? NSNumber)?.intValue,0o600)
 }
 @MainActor func testLocalTerminalRunsLocally()async throws{
  let c=ARCConsole(local:true);try c.startLocal(directory:NSTemporaryDirectory());XCTAssertTrue(c.running);XCTAssertEqual(c.session,"This Mac · local shell");c.stop()
 }
}
