import CoreGraphics
import Foundation
import Testing
@testable import BetterCmdTab

@Suite("ModernDockSwipe")
struct ModernDockSwipeTests {

    @Test("16.16 fixed point keeps the sign of tiny non-zero values")
    func fixedPoint() {
        #expect(ModernDockSwipe.fixed1616(1.0) == 65536)
        #expect(ModernDockSwipe.fixed1616(-0.5) == -32768)
        #expect(ModernDockSwipe.fixed1616(0.000001) == 1)
        #expect(ModernDockSwipe.fixed1616(-0.000001) == -1)
        #expect(ModernDockSwipe.fixed1616(0) == 0)
    }

    @Test("payload is header + gesture, plus velocity on Ended")
    func payloadLayout() throws {
        let event = try #require(CGEvent(source: nil))
        let phaseField = unsafeBitCast(UInt32(132), to: CGEventField.self)

        event.setIntegerValueField(phaseField, value: 2) // Changed, no velocity
        #expect(ModernDockSwipe.iohidPayload(for: event).count == 28 + 40)

        event.setIntegerValueField(phaseField, value: 4) // Ended carries velocity
        #expect(ModernDockSwipe.iohidPayload(for: event).count == 28 + 40 + 28)
    }
}
