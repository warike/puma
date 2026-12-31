import Foundation
import Testing

/// Freed large blocks the allocator keeps for later, dirty: in a long call up to 300 MB more than the app used, and
/// `malloc_zone_pressure_relief` gives none of them back. The app asks for no such cache, from wherever it starts.
@Suite struct AllocatorTests {
    @Test func theAppKeepsNoFreedLargeBlocks() throws {
        let plist = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../../apps/macos/Info.plist")
        let info = try PropertyListSerialization.propertyList(from: Data(contentsOf: plist), format: nil) as? [String: Any]
        #expect((info?["LSEnvironment"] as? [String: String])?["MallocLargeCache"] == "0")
    }
}
