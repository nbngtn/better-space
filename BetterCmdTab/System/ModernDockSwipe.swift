import CoreGraphics
import Darwin
import Foundation

/// Synthetic horizontal Dock-swipe that macOS 27+ accepts.
///
/// From macOS 27 the Dock ignores a synthetic Dock-control event unless it
/// carries the raw IOHID payload a real trackpad swipe has, plus a companion
/// gesture event. Ported from InstantSpaceSwitcher (MIT, Copyright (c) 2026
/// jurplel): `iss_post_modern_dock_swipe` and `event_serialize.c`.
enum ModernDockSwipe {
    /// macOS 27 or later.
    static let isRequired: Bool = ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 27

    private enum Field {
        static let eventType: UInt32 = 55        // kCGSEventType
        static let hidType: UInt32 = 110         // kCGEventGestureHIDType
        static let swipeMask: UInt32 = 115
        static let motion: UInt32 = 123          // kCGEventGestureSwipeMotion
        static let progress: UInt32 = 124        // kCGEventGestureSwipeProgress
        static let positionX: UInt32 = 125
        static let positionY: UInt32 = 126
        static let velocityX: UInt32 = 129
        static let velocityY: UInt32 = 130
        static let phase: UInt32 = 132           // kCGEventGesturePhase
        static let phaseAlias: UInt32 = 134
        static let zoomDeltaY: UInt32 = 138
        static let sourcePidAlias: UInt32 = 169
    }

    private static let dockControl: Int64 = 30   // kCGSEventDockControl
    private static let gesture: Int64 = 29       // kCGSEventGesture
    private static let dockSwipe: Int64 = 23     // kIOHIDEventTypeDockSwipe
    private static let horizontal: Int64 = 1
    private static let phases: [Int64] = [1, 2, 4] // Began, Changed, Ended
    private static let phaseEnded: Int64 = 4

    /// Smallest non-zero 16.16 value: nothing left to animate.
    private static let progressMagnitude = 0.000016
    /// The fling on Ended commits the switch; the payload is 16.16 fixed point.
    private static let flingVelocity = 9999.0

    /// Post one full Began → Changed → Ended swipe one Space to the right or left.
    static func post(rightward: Bool) {
        let sign = swipeSign(rightward: rightward)
        for phase in phases {
            postPhase(phase, sign: sign)
        }
    }

    // MARK: - Event construction

    private static func postPhase(_ phase: Int64, sign: Double) {
        guard let base = CGEvent(source: nil) else { return }
        base.setIntegerValueField(field(Field.eventType), value: dockControl)
        base.setIntegerValueField(field(Field.hidType), value: dockSwipe)
        base.setIntegerValueField(field(Field.phase), value: phase)
        base.setIntegerValueField(field(Field.motion), value: horizontal)
        base.setDoubleValueField(field(Field.progress), value: sign * progressMagnitude)
        // Fields a real trackpad swipe carries.
        base.setIntegerValueField(field(Field.phaseAlias), value: phase)
        base.setDoubleValueField(field(Field.zoomDeltaY), value: 3.0)
        base.setDoubleValueField(field(Field.sourcePidAlias), value: Double(mach_absolute_time()))
        base.setDoubleValueField(field(Field.positionX), value: 0.1)
        if phase == phaseEnded {
            base.setDoubleValueField(field(Field.velocityX), value: sign * flingVelocity)
        }

        guard let augmented = augment(base) else { return }

        // The Dock ignores a Dock-control event without a companion gesture event.
        guard let companion = CGEvent(source: nil) else { return }
        companion.setIntegerValueField(field(Field.eventType), value: gesture)

        augmented.post(tap: .cgSessionEventTap)
        companion.post(tap: .cgSessionEventTap)
    }

    /// On macOS 27 "right" is negative, and the Dock reads the sign through the
    /// natural scrolling preference, so it flips again with natural scrolling off.
    private static func swipeSign(rightward: Bool) -> Double {
        let sign: Double = rightward ? -1 : 1
        return naturalScrolling ? sign : -sign
    }

    private static var naturalScrolling: Bool {
        var valid: DarwinBoolean = false
        let natural = CFPreferencesGetAppBooleanValue(
            "com.apple.swipescrolldirection" as CFString, kCFPreferencesAnyApplication, &valid)
        return !valid.boolValue || natural
    }

    private static func field(_ raw: UInt32) -> CGEventField {
        unsafeBitCast(raw, to: CGEventField.self)
    }

    // MARK: - IOHID payload (event_serialize.c)

    private static let iohidTypeVelocity: UInt32 = 9
    private static let iohidTypeFluidTouchGesture: UInt32 = 23
    private static let gestureFlavorDockPrimary: UInt16 = 3
    private static let payloadFieldID: UInt16 = 4205

    /// Returns a copy of `event` with the raw IOHID payload appended, or nil.
    static func augment(_ event: CGEvent) -> CGEvent? {
        guard let cfData = event.data else { return nil }
        let data = cfData as Data
        // Serialized format version 2: first four bytes 00 00 00 02.
        guard data.count >= 4, data.prefix(4) == Data([0, 0, 0, 2]) else { return nil }

        let payload = iohidPayload(for: event)
        var bytes = data
        bytes.append(UInt8((payload.count >> 8) & 0xFF))
        bytes.append(UInt8(payload.count & 0xFF))
        bytes.append(UInt8((payloadFieldID >> 8) & 0xFF))
        bytes.append(UInt8(payloadFieldID & 0xFF))
        bytes.append(payload)

        return CGEvent(withDataAllocator: kCFAllocatorDefault, data: bytes as CFData)
    }

    static func fixed1616(_ value: Double) -> Int32 {
        let fixed = Int32(clamping: Int64(value * 65536.0))
        if fixed == 0 && value != 0 {
            return value > 0 ? 1 : -1
        }
        return fixed
    }

    static func iohidPayload(for event: CGEvent) -> Data {
        let phase = event.getIntegerValueField(field(Field.phase))
        let motion = event.getIntegerValueField(field(Field.motion))
        let progress = event.getDoubleValueField(field(Field.progress))
        let posX = event.getDoubleValueField(field(Field.positionX))
        let posY = event.getDoubleValueField(field(Field.positionY))
        let velX = event.getDoubleValueField(field(Field.velocityX))
        let velY = event.getDoubleValueField(field(Field.velocityY))
        let swipeMask = event.getIntegerValueField(field(Field.swipeMask))

        let includeVelocity = velX != 0 || velY != 0 || phase == phaseEnded
        var timestamp = event.timestamp
        if timestamp == 0 { timestamp = mach_absolute_time() }

        var out = Data()
        // IOHIDSystemQueueElementHeader (28 bytes, packed)
        out.appendLE(UInt64(timestamp))
        out.appendLE(UInt64(0))                          // sender id
        out.appendLE(UInt32(0))                          // options
        out.appendLE(UInt32(0))                          // attribute length
        out.appendLE(UInt32(includeVelocity ? 2 : 1))    // event count

        // IOHIDFluidTouchGestureData (40 bytes)
        out.appendLE(UInt32(40))                         // base.size
        out.appendLE(iohidTypeFluidTouchGesture)         // base.type
        out.appendLE(UInt32(truncatingIfNeeded: (phase & 0xFF) << 24)) // base.options
        out.append(contentsOf: [0, 0, 0, 0])             // depth + reserved
        out.appendLE(fixed1616(posX))
        out.appendLE(fixed1616(posY))
        out.appendLE(Int32(0))
        out.appendLE(UInt32(truncatingIfNeeded: swipeMask))
        out.appendLE(UInt16(truncatingIfNeeded: motion))
        out.appendLE(gestureFlavorDockPrimary)
        out.appendLE(fixed1616(progress))

        if includeVelocity {
            // IOHIDVelocityEventData (28 bytes)
            out.appendLE(UInt32(28))
            out.appendLE(iohidTypeVelocity)
            out.appendLE(UInt32(0))
            out.append(contentsOf: [1, 0, 0, 0])         // depth 1 + reserved
            out.appendLE(fixed1616(velX))
            out.appendLE(fixed1616(velY))
            out.appendLE(Int32(0))
        }
        return out
    }
}

private extension Data {
    mutating func appendLE<T: FixedWidthInteger>(_ value: T) {
        // Qualified: inside a Data extension the bare name finds Data.withUnsafeBytes.
        Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) }
    }
}
