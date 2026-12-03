import CoreHaptics

/// Kanaf's success: felt, not heard. Three taps rising in strength and sharpness, then a short soft swell,
/// like a little rising tune played on the Taptic Engine. Written with Apple's Core Haptics.
/// Falls back to the standard success haptic on a phone without Core Haptics.
@MainActor
enum SuccessHaptic {
    private static var engine: CHHapticEngine?

    static var supported: Bool { CHHapticEngine.capabilitiesForHardware().supportsHaptics }

    static func play() {
        guard supported else { return }
        do {
            if engine == nil {
                let made = try CHHapticEngine()
                made.isAutoShutdownEnabled = true                 // sleeps between buzzes, saves battery
                made.resetHandler = { try? made.start() }
                engine = made
            }
            try engine?.start()
            let player = try engine?.makePlayer(with: pattern)
            try player?.start(atTime: CHHapticTimeImmediate)
        } catch {}
    }

    private static let pattern: CHHapticPattern = {
        func tap(_ time: TimeInterval, _ intensity: Float, _ sharpness: Float) -> CHHapticEvent {
            CHHapticEvent(eventType: .hapticTransient, parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
            ], relativeTime: time)
        }
        let swell = CHHapticEvent(eventType: .hapticContinuous, parameters: [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.45),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.2),
        ], relativeTime: 0.24, duration: 0.22)
        let fade = CHHapticParameterCurve(parameterID: .hapticIntensityControl, controlPoints: [
            .init(relativeTime: 0, value: 1), .init(relativeTime: 0.22, value: 0),
        ], relativeTime: 0.24)
        return try! CHHapticPattern(events: [tap(0, 0.55, 0.4), tap(0.09, 0.75, 0.6), tap(0.18, 1.0, 0.85), swell],
                                    parameterCurves: [fade])
    }()
}
