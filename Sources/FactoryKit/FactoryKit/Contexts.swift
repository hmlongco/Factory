//
// Contexts.swift
//
// GitHub Repo and Documentation: https://github.com/hmlongco/Factory
//
// Copyright © 2022-2025 Michael Long. All rights reserved.
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in
// all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NON-INFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
// THE SOFTWARE.
//

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

/// Context types available for special purpose factory registrations.
public enum FactoryContextType: Equatable {
    /// Context used when application is launched with a particular argument.
    case arg(String)
    /// Context used when application is launched with a particular argument or arguments.
    case args([String])
    /// Context used when application is running in Xcode Preview mode.
    case preview
    /// Context used when application is running in Xcode Unit Test mode.
    case test
    /// Context used when application is running in Xcode DEBUG mode.
    case debug
    /// Context used when application is running within an Xcode simulator.
    case simulator
    /// Context used when application is running on an actual device.
    case device
}

public struct FactoryContext {
    /// Proxy for application arguments.
    public var arguments: [String] = ProcessInfo.processInfo.arguments
    /// Runtime arguments
    public var runtimeArguments: [String:String] = [:]
    /// Proxy check for application running in preview mode.
    public var isPreview: Bool = ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    /// Proxy check for application running in test mode.
    public var isTest: Bool = {
        var testing = false
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            testing = true
        }
        if ProcessInfo.processInfo.processName.contains("xctest") {
            testing = true
        }
        if ProcessInfo.processInfo.processName.contains("swiftpm-testing-helper") {
            testing = true
        }
        return testing
    }()
    /// Proxy check for application running in simulator.
    public var isSimulator: Bool = ProcessInfo.processInfo.environment["SIMULATOR_UDID"] != nil
    #if DEBUG
    /// Proxy checks for application running in DEBUG mode.
    public var isDebug: Bool = true
    #else
    /// Proxy check for application running in DEBUG mode.
    public var isDebug: Bool = false
    #endif

    /// Returns true if the given context type is active in this context.
    ///
    /// For `.args`, returns true if any of the arguments is present.
    public func isEnabled(_ context: FactoryContextType) -> Bool {
        switch context {
        case .arg(let arg):
            return hasArgument(arg)
        case .args(let args):
            return args.contains(where: hasArgument)
        case .preview:
            return isPreview
        case .test:
            return isTest
        case .debug:
            return isDebug
        case .simulator:
            return isSimulator
        case .device:
            return !isSimulator
        }
    }

    private func hasArgument(_ arg: String) -> Bool {
        arguments.contains(arg) || runtimeArguments.values.contains(arg)
    }
}

extension FactoryContext {
    /// Global current context.
    nonisolated(unsafe) public static var current = FactoryContext()
}

extension FactoryContext {
    /// Add argument to global context.
    public static func setArg(_ arg: String, forKey key: String) {
        FactoryContext.current.runtimeArguments[key] = arg
    }
    /// Add argument to global context.
    public static func removeArg(forKey key: String) {
        FactoryContext.current.runtimeArguments.removeValue(forKey: key)
    }
}
