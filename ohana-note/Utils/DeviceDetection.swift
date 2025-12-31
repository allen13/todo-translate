//
//  DeviceDetection.swift
//  ohana-note
//
//  Created by Claude Code
//

import Foundation

#if targetEnvironment(simulator)
let isRunningOnSimulator = true
#else
let isRunningOnSimulator = false
#endif

struct DeviceCapabilities {
    /// Check if FoundationModels is available (iOS 26+ on physical device)
    static var supportsFoundationModels: Bool {
        if isRunningOnSimulator {
            return false
        }

        if #available(iOS 26.0, *) {
            return true
        }

        return false
    }

    /// Check if CloudKit sharing is available
    static var supportsCloudKitSharing: Bool {
        if #available(iOS 18.0, *) {
            return true
        }
        return false
    }
}
