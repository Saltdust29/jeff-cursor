import AudioToolbox
import CoreAudio
import Foundation

enum VolumeReaction {
    case sing(level: Float)
    case loudShock(level: Float)
    case muted
}

/// Zero-permission CoreAudio monitor that tracks macOS default output volume & mute changes
/// (automatically follows audio device switches like speakers <-> AirPods).
final class SystemVolumeMonitor {
    private var lastVolume: Float?
    private var lastMuted: Bool?
    private var lastDeviceID: AudioDeviceID = 0

    func poll() -> VolumeReaction? {
        guard let deviceID = defaultOutputDeviceID() else { return nil }
        let vol = readVolume(deviceID: deviceID)
        let muted = readMuted(deviceID: deviceID)

        // First sample or device switch: record baseline silently without triggering a false reaction
        if lastVolume == nil || deviceID != lastDeviceID {
            lastDeviceID = deviceID
            lastVolume = vol
            lastMuted = muted
            return nil
        }

        let prevVol = lastVolume ?? vol
        let prevMuted = lastMuted ?? muted
        lastVolume = vol
        lastMuted = muted

        if muted != prevMuted {
            return muted ? .muted : .sing(level: vol)
        }

        let delta = vol - prevVol
        if abs(delta) >= 0.025 {
            if vol <= 0.01 {
                return .muted
            } else if vol >= 0.85 && delta > 0 {
                return .loudShock(level: vol)
            } else {
                return .sing(level: vol)
            }
        }
        return nil
    }

    private func defaultOutputDeviceID() -> AudioDeviceID? {
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let st = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &deviceID)
        return (st == noErr && deviceID != 0) ? deviceID : nil
    }

    private func readVolume(deviceID: AudioDeviceID) -> Float {
        var vol: Float32 = 0.5
        var size = UInt32(MemoryLayout<Float32>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        let st = AudioObjectGetPropertyData(deviceID, &addr, 0, nil, &size, &vol)
        return st == noErr ? vol : (lastVolume ?? 0.5)
    }

    private func readMuted(deviceID: AudioDeviceID) -> Bool {
        var muted: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        let st = AudioObjectGetPropertyData(deviceID, &addr, 0, nil, &size, &muted)
        return st == noErr ? (muted != 0) : false
    }
}
