//
// Registrations.swift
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

/// Shared registration type for Factory and ParameterFactory. Used internally to manage the registration and resolution process.
public nonisolated struct FactoryRegistration<P,T> {

    /// Key used to manage registrations and cached values.
    internal let key: FactoryKey
    /// A strong reference to the container supporting this Factory.
    internal let container: ManagedContainer
    /// Typed factory with scope and factory.
    internal let factory: ParameterFactoryType<P, T>

    /// Mutable once flag
    internal var once: Bool = false

    /// Initializer for registration sets passed values and default scope from container manager.
    internal init(key: StaticString, container: ManagedContainer, factory: @escaping ParameterFactoryType<P,T>) {
        self.key = FactoryKey(type: T.self, key: key)
        self.container = container
        self.factory = factory
    }

    /// Resolves a Factory, returning an instance of the desired type. All roads lead here.
    ///
    /// - Parameter parameters: Parameters to pass to the factory closure.
    /// - Returns: Instance of the desired type.
    internal func resolve(with parameters: P) -> T {
        let manager: ContainerManager = container.manager

        manager.lock.lock()

        if manager.state.autoRegistrationCheckNeeded {
            container.unsafeCheckAutoRegistration()
        }

        let options: FactoryOptions? = manager.options[key]
        let scope: Scope? = options?.scope ?? manager.defaultScope
        let hasGraphScope = manager.state.hasGraphScope
        let decorator: ((Any) -> ())? = manager.state.defaultDecorator

        #if DEBUG
        let globalLockRequired = hasGraphScope || globalTraceFlag || globalCircularDependencyTesting
        #else
        let globalLockRequired = hasGraphScope
        #endif

        manager.lock.unlock()

        let current: (P) -> T
        let (instance, instantiated): (T, Bool)

        if globalLockRequired {
            globalRecursiveLock.lock()
        }

        #if DEBUG
        let traceIndex: Int = globalTraceResolutions.count
        let traceLevel: Int = globalTraceDepth
        var traceNewType: String
        #endif

        if let found = options?.factory(for: FactoryContext.current) as? TypedFactory<P,T> {
            #if DEBUG
            traceNewType = "O" // .onTest, .onDebug, etc.
            #endif
            current = found.factory
        } else if let found = options?.registration as? TypedFactory<P,T> {
            #if DEBUG
            traceNewType = "R" // .register {}
            #endif
            current = found.factory
        } else {
            #if DEBUG
            traceNewType = "F" // Factory { ... }
            #endif

            if let warnings = options?.warnings {
                current = { p in
                    for warning in warnings where FactoryContext.current.isEnabled(warning) {
                        let message = "FACTORY: Default registration warning for \(type(of: container)).\(key.key)<\(T.self)>."
                        globalLogger?(message)
                    }
                    return factory(p)
                }
            } else {
                current = factory
            }
        }

        #if DEBUG
        if globalTraceFlag {
            globalTraceDepth += 1
            let indent = String(repeating: "    ", count: traceLevel)
            let entry = "\(traceLevel): \(indent)\(type(of: container)).\(key.key)<\(T.self)>"
            globalTraceResolutions.append(entry)
        }

        let recursiveKey = RecursiveKey(container: container, key: key)

        if globalCircularDependencyTesting, globalCircularDependencyKeys.insert(recursiveKey).0 == false {
            globalTraceResolutions.forEach { globalLogger?($0) }
            let message = "FACTORY: Circular dependency on \(type(of: container)).\(key.key)"
            resetAndTriggerFatalError(message, #file, #line)
        }
        #endif

        if hasGraphScope {
            Scope.graph.enter()
        }

        if let scope {
            let pKey = options?.scopeOnParameters == true ? CacheKey(key, parameter: parameters) : CacheKey(key)
            (instance, instantiated) = scope.resolve(using: manager.cache, key: pKey, ttl: options?.ttl, factory: { current(parameters) })
        } else {
            (instance, instantiated) = (current(parameters), true)
        }

        if hasGraphScope {
            Scope.graph.leave()
        }

        #if DEBUG
        if globalCircularDependencyTesting {
            globalCircularDependencyKeys.remove(recursiveKey)
        }

        if globalTraceFlag {
            let address = Int(bitPattern: ObjectIdentifier(instance as AnyObject))
            let type = type(of: instance as Any)
            let entry = globalTraceResolutions[traceIndex]
            globalTraceResolutions[traceIndex] = "\(entry) = \(instantiated ? traceNewType : "C"):\(address) \(type)"
            if traceLevel == 0 {
                globalTraceResolutions.forEach { globalLogger?($0) }
                globalTraceResolutions = []
            }
            globalTraceDepth -= 1
        }
        #endif

        if globalLockRequired {
            globalRecursiveLock.unlock()
        }

        if let decorator = options?.decorator as? (T, Bool) -> Void {
            decorator(instance, instantiated)
        } else {
            decorator?(instance)
        }

        return instance
    }

}





extension FactoryRegistration {

    /// Registers a new factory closure capable of producing an object or service of the desired type. This factory overrides the original factory and
    /// the next time this factory is resolved Factory will evaluate the newly registered factory instead.
    /// - Parameter factory: Factory closure called to create a new instance of the service when needed.
    internal func register(factory: @escaping (P) -> T) {
        defer { container.manager.lock.unlock()  }
        container.manager.lock.lock()
        container.unsafeCheckAutoRegistration()
        if unsafeCanUpdateOptions() {
            let manager = container.manager
            let scope: Scope?
            if var options = manager.options[key] {
                options.registration = TypedFactory(factory: factory)
                manager.options[key] = options
                scope = options.scope ?? manager.defaultScope
            } else {
                manager.options[key] = FactoryOptions(registration: TypedFactory(factory: factory))
                scope = manager.defaultScope
            }
            // change to fix small chance of defaultScope not being invalidated
            if manager.autoRegistering == false, let scope {
                let cache = (scope as? InternalScopeCaching)?.cache ?? manager.cache
                cache.removeValue(forKey: key)
            }
        }
    }

    /// Registers a new factory scope.
    /// - Parameter: - scope: New scope
    internal func register(scope: Scope?) {
        defer { container.manager.lock.unlock()  }
        container.manager.lock.lock()
        container.unsafeCheckAutoRegistration()
        let manager = container.manager
        if var options = manager.options[key] {
            if once == options.once && scope !== options.scope {
                options.scope = scope
                manager.options[key] = options
                manager.cache.removeValue(forKey: key)
            }
        } else {
            manager.options[key] = FactoryOptions(scope: scope)
        }
        if scope === Scope.graph && manager.state.hasGraphScope == false {
            globalLogger?("FACTORY: Graph scope requested on container where graphScopeEnabled was false. Results indeterminate.")
            manager.state.hasGraphScope = true
        }
    }

    /// Registers a new context.
    internal func register(context: FactoryContextType, key: FactoryKey, factory: @escaping (P) -> T) {
        options { options in
            switch context {
            case .arg(let arg):
                if options.argumentContexts == nil {
                    options.argumentContexts = [:]
                }
                options.argumentContexts?[arg] = TypedFactory(factory: factory)
            case .args(let args):
                if options.argumentContexts == nil {
                    options.argumentContexts = [:]
                }
                args.forEach { arg in
                    options.argumentContexts?[arg] = TypedFactory(factory: factory)
                }
            default:
                if options.contexts == nil {
                    options.contexts = [:]
                }
                options.contexts?["\(context)"] = TypedFactory(factory: factory)
            }
            // #146 container.manager.cache.removeValue(forKey: key)
        }
    }

    /// Registers a new decorator.
    internal func register(decorator: @escaping (T, Bool) -> Void) {
        options { options in
            options.decorator = decorator
        }
    }

    /// Support function resets the behavior for a specific Factory to its original state, removing any associated registrations and clearing
    /// any cached instances from the specified scope.
    /// - Parameter options: Reset option: .all, .registration, .scope, .none
    internal func reset(options: FactoryResetOptions) {
        defer { container.manager.lock.unlock()  }
        container.manager.lock.lock()
        let manager = container.manager
        switch options {
        case .all:
            let cache = (manager.options[key]?.scope as? InternalScopeCaching)?.cache ?? manager.cache
            cache.removeValue(forKey: key)
            manager.options.removeValue(forKey: key)
        case .context:
            var options = manager.options[key] ?? FactoryOptions()
            options.argumentContexts = nil
            options.contexts = nil
            manager.options[key] = options
        case .none:
            break
        case .registration:
            var options = manager.options[key] ?? FactoryOptions()
            options.registration = nil
            manager.options[key] = options
        case .scope:
            let cache = (manager.options[key]?.scope as? InternalScopeCaching)?.cache ?? manager.cache
            cache.removeValue(forKey: key)
        }
    }

    /// Support function for options mutation.
    internal func options(mutate: (_ options: inout FactoryOptions) -> Void) {
        defer { container.manager.lock.unlock()  }
        container.manager.lock.lock()
        container.unsafeCheckAutoRegistration()
        let manager = container.manager
        var options = manager.options[key] ?? FactoryOptions()
        if options.once == once {
            mutate(&options)
            manager.options[key] = options
        }
    }

    /// Support function for options mutation.
    internal func options<V: Equatable>(_ keyPath: WritableKeyPath<FactoryOptions, V>, value: V) {
        defer { container.manager.lock.unlock()  }
        container.manager.lock.lock()
        container.unsafeCheckAutoRegistration()
        let manager = container.manager
        if var options = manager.options[key] {
            if options.once == once, options[keyPath: keyPath] != value {
                options[keyPath: keyPath] = value
                manager.options[key] = options
            }
        } else if once == false {
            var options =  FactoryOptions()
            options[keyPath: keyPath] = value
            manager.options[key] = options
        }
    }

    /// Support function for one-time only option updates
    internal func unsafeCanUpdateOptions() -> Bool {
        let options = container.manager.options[key]
        return options == nil || options?.once == once
    }

}

extension FactoryRegistration: @unchecked Sendable where P: Sendable, T: Sendable {}

// MARK: - Protocols and Types

/// Reset options for Factory's and Container's
public enum FactoryResetOptions {
    /// Resets registration and scope caches
    case all
    /// Performs no reset actions on this container
    case none
    /// Resets registrations on this container
    case registration
    /// Resets context-based registrations on this container
    case context
    /// Resets all scope caches on this container
    case scope
}

internal struct FactoryOptions {
    /// Registered factory
    var registration: AnyFactory?
    /// Managed scope for this factory instance
    var scope: Scope?
    /// Scope cache value also based on ParameterFactory parameter
    var scopeOnParameters: Bool = false
    /// Time to live option for scopes
    var ttl: TimeInterval?
    /// Contexts
    var argumentContexts: [String:AnyFactory]?
    /// Contexts
    var contexts: [String:AnyFactory]?
    /// Context warnings
    var warnings: [FactoryContextType]?
    /// Decorator will be passed fully constructed instance for further configuration.
    var decorator: Any?
    /// Once flag for options
    var once: Bool = false
}

extension FactoryOptions {
    /// Internal function to return factory based on current context
    func factory(for context: borrowing FactoryContext) -> AnyFactory?  {
        if let contexts = argumentContexts, !contexts.isEmpty {
            for arg in context.arguments {
                if let found = contexts[arg] {
                    return found
                }
            }
            for (_, arg) in context.runtimeArguments {
                if let found = contexts[arg] {
                    return found
                }
            }
        }
        if let contexts = contexts, !contexts.isEmpty {
            if context.isPreview, let found = contexts["preview"] {
                return found
            }
            if context.isTest, let found = contexts["test"] {
                return found
            }
            if context.isSimulator, let found = contexts["simulator"] {
                return found
            }
            if !context.isSimulator, let found = contexts["device"] {
                return found
            }
            #if DEBUG
            if let found = contexts["debug"] {
                return found
            }
            #endif
        }
        return nil
    }
}

// Internal Factory type
internal protocol AnyFactory {}

internal struct TypedFactory<P,T>: AnyFactory {
    let factory: (P) -> T
}
