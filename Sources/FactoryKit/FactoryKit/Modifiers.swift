//
// Modifiers.swift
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

#if canImport(SwiftUI)
import SwiftUI
#endif

/// Public protocol with functionality common to all Factory's. Used to add scope and decorator modifiers to Factory.
public protocol FactoryModifying {

    /// The parameter type of the Factory, if any. Will be `Void` on the standard Factory.
    associatedtype P

    /// The return type of the Factory's dependency.
    associatedtype T

    /// Internal information that describes this Factory.
    var registration: FactoryRegistration<P,T> { get set }

}

// FactoryModifying Scope Functionality

extension FactoryModifying {

    /// Defines a dependency scope for this Factory. See ``Scope``.
    /// ```swift
    /// var service: Factory<ServiceType> {
    ///     self { MyService() }
    ///         .scope(.session)
    /// }
    /// ```
    /// Primarily used to assign custom scopes.
    @discardableResult
    public func scope(_ scope: Scope) -> Self {
        registration.register(scope: scope)
        return self
    }

    /// Syntactic sugar defines this Factory's dependency scope to be cached. See ``Scope/Cached-swift.class``.
    /// ```swift
    /// var service: Factory<ServiceType> {
    ///     factory { MyService() }
    ///         .cached
    /// }
    /// ```
    public var cached: Self {
        registration.register(scope: .cached)
        return self
    }

    /// Syntactic sugar defines this Factory's dependency scope to be graph. See ``Scope/Graph-swift.class``.
    /// ```swift
    /// var service: Factory<ServiceType> {
    ///     factory { MyService() }
    ///         .graph
    /// }
    /// ```
    public var graph: Self {
        registration.register(scope: .graph)
        return self
    }

    /// Syntactic sugar defines this Factory's dependency scope to be shared. See ``Scope/Shared-swift.class``.
    /// ```swift
    /// var service: Factory<ServiceType> {
    ///     self { MyService() }
    ///         .shared
    /// }
    /// ```
    public var shared: Self {
        registration.register(scope: .shared)
        return self
    }

    /// Syntactic sugar defines this Factory's dependency scope to be singleton. See ``Scope/Singleton-swift.class``.
    /// ```swift
    /// var service: Factory<ServiceType> {
    ///     self { MyService() }
    ///         .singleton
    /// }
    /// ```
    public var singleton: Self {
        registration.register(scope: .singleton)
        return self
    }

    /// Syntactic sugar defines defines unique scope. See ``Scope``.
    /// ```swift
    /// var service: Factory<ServiceType> {
    ///     self { MyService() }
    ///         .unique
    /// }
    /// ```
    /// While you can add the modifier, Factory's are unique by default.
    public var unique: Self {
        registration.register(scope: .unique)
        return self
    }
  
    /// Adds time to live option for scopes. If the dependency has been cached for longer than the timeToLive period the
    /// cached item will be discarded and a new instance created.
    @discardableResult
    public func timeToLive(_ seconds: TimeInterval) -> Self {
        registration.options(\.ttl, value: seconds)
        return self
    }

}

// FactoryModifying Decorator Functionality

extension FactoryModifying {

    /// Adds a factory specific decorator. The decorator will *always* be called with the resolved dependency
    /// for further examination or manipulation.
    ///
    /// This includes previously created items that may have been cached by a scope.
    /// ```swift
    /// var decoratedService: Factory<ParentChildService> {
    ///    self { ParentChildService() }
    ///        .decorator {
    ///            $0.child.parent = $0
    ///        }
    /// }
    /// ```
    /// As shown, decorator can come in handy when you need to perform some operation or manipulation after the fact.
    ///
    /// Note that Factory-specific decorators override the global decorator for the container, if any.
    @discardableResult
    public func decorator(_ decorator: @escaping @Sendable (_ instance: T) -> Void) -> Self {
        registration.register(decorator: { (instance, _) in decorator(instance) })
        return self
    }

    /// Adds a factory specific decorator. The decorator will *always* be called with the resolved dependency
    /// for further examination or manipulation.
    ///
    /// This includes previously created items that may have been cached by a scope.
    ///
    /// The second boolean parameter is true for new instances, false if Factory is returning a cached instance.
    /// ```swift
    /// var decoratedService: Factory<ParentChildService> {
    ///    self { ParentChildService() }
    ///        .decorator { (instance, instantiated) in
    ///            if instantiated {
    ///                 logger.logNewInstance(instance)
    ///            }
    ///        }
    /// }
    /// ```
    /// As shown, decorator can come in handy when you need to perform some operation or manipulation after the fact.
    ///
    /// Note that Factory-specific decorators override the global decorator for the container, if any.
    @discardableResult
    public func decorator(_ decorator: @escaping @Sendable (_ instance: T, _ instantiated: Bool) -> Void) -> Self {
        registration.register(decorator: decorator)
        return self
    }
}

// FactoryModifying Context Functionality
extension FactoryModifying {

    /// Registers a factory closure to be used only when running in a specific context.
    ///
    /// A context might be be when running in SwiftUI preview mode, or when running unit tests.
    ///
    /// See <doc:Contexts>
    @discardableResult
    public func context(_ contexts: FactoryContextType..., factory: @escaping ParameterFactoryType<P, T>) -> Self {
        for context in contexts {
            switch context {
            case .arg, .args, .device, .simulator:
                registration.register(context: context, key: registration.key, factory: factory)
            default:
                #if DEBUG
                registration.register(context: context, key: registration.key, factory: factory)
                #endif
                break
            }
        }
        return self
    }

    /// Factory builder shortcut for context(.arg("test") { .. }
    @discardableResult
    public func onArg(_ argument: String, factory: @escaping ParameterFactoryType<P, T>) -> Self {
        context(.arg(argument), factory: factory)
    }

    /// Factory builder shortcut for context(.args["test1","test2") { .. }
    @discardableResult
    public func onArgs(_ args: [String], factory: @escaping ParameterFactoryType<P, T>) -> Self {
        context(.args(args), factory: factory)
    }

    /// Factory builder shortcut for context(.preview) { .. }
    @discardableResult
    public func onPreview(factory: @escaping ParameterFactoryType<P, T>) -> Self {
        context(.preview, factory: factory)
    }

    /// Factory builder shortcut for context(.test) { .. }
    @discardableResult
    public func onTest(factory: @escaping ParameterFactoryType<P, T>) -> Self {
        context(.test, factory: factory)
    }

    /// Factory builder shortcut for context(.debug) { .. }
    @discardableResult
    public func onDebug(factory: @escaping ParameterFactoryType<P, T>) -> Self {
        context(.debug, factory: factory)
    }

    /// Factory builder shortcut for context(.simulator) { .. }
    @discardableResult
    public func onSimulator(factory: @escaping ParameterFactoryType<P, T>) -> Self {
        context(.simulator, factory: factory)
    }

    /// Factory builder shortcut for context(.device) { .. }
    @discardableResult
    public func onDevice(factory: @escaping ParameterFactoryType<P, T>) -> Self {
        context(.device, factory: factory)
    }

    /// Issues a warning if default factory registration is not overridden when executing in a given context.
    /// ```swift
    /// var analyticsService: Factory<AnalyticsService> {
    ///    self { DefaultAnalyticsService() }
    ///        .defaultRegistrationWarning(in: .preview, .test)
    /// }
    /// ```
    /// Above warns if default registration for `DefaultAnalyticsService` is created in a Preview or Test context.
    ///
    /// `FACTORY: Default registration warning for Container.analyticsService<DefaultAnalyticsService>`
    @discardableResult
    public func defaultRegistrationWarning(in contexts: FactoryContextType...) -> Self {
        registration.options(\.warnings, value: contexts)
        return self
    }
}

// FactoryModifying Once Functionality

extension FactoryModifying {

    /// Adds ability to mutate Factory on first instantiation only.
    @discardableResult
    public func once() -> Self {
        registration.options(\.once, value: true)
        var mutable = self
        mutable.registration.once = true
        return mutable
    }

}

// FactoryModifying Common Functionality

extension FactoryModifying {

    /// Resets the Factory's behavior to its original state, removing any registrations and clearing any cached items from the specified scope.
    /// - Parameter options: options description
    @discardableResult
    public func reset(_ options: FactoryResetOptions = .all) -> Self {
        registration.reset(options: options)
        return self
    }
    
}

// ParameterFactory Functionality

extension FactoryModifying where P: Hashable {

    /// By default, ParameterFactory scopes will cache the first requested value and then return that value, even if other values are
    /// passed on future requests.
    ///
    /// The behavior can be changed with the `.scopeOnParameters` modifier.
    /// ```swift
    /// var parameterService: ParameterFactory<Int, ParameterService> {
    ///     self { ParameterService(value: $0) }.scopeOnParameters.cached
    /// }
    /// ```
    /// The passed parameter must be Hashable for this modifier to appear and for the per-parameter caching functionality to occur.
    public var scopeOnParameters: Self {
        registration.options(\.scopeOnParameters, value: true)
        return self
    }

}

// Defines the preview factory helpers
#if canImport(SwiftUI)
extension Factory {
    /// Defines a convenience function that allows easy mocking in SwiftUI Previews.
    /// ```swift
    /// #Preview {
    ///     Container.shared.requestUsers.preview { MockAsyncRequest { User.mockUsers } }
    ///     MainView()
    /// }
    /// ```
    /// Without it you'd need...
    /// ```swift
    /// #Preview {
    ///     let _ = Container.shared.requestUsers.register { MockAsyncRequest { User.mockUsers } }
    ///     MainView()
    /// }
    /// ```
    /// Not a lot, but every little bit helps.
    @discardableResult
    public func preview(factory: @escaping VoidFactoryType<T>) -> EmptyView {
        registration.register(factory: factory)
        return EmptyView()
    }
}

extension ParameterFactory {
    /// Defines a convenience function that allows easy mocking in SwiftUI Previews.
    /// ```swift
    /// #Preview {
    ///     Container.shared.requestUsers.preview { MockAsyncRequest { User.dummy($0) } }
    ///     MainView()
    /// }
    /// ```
    /// Without it you'd need...
    /// ```swift
    /// #Preview {
    ///     let _ = Container.shared.requestUsers.register { MockAsyncRequest { User.dummy($0) } }
    ///     MainView()
    /// }
    /// ```
    /// Not a lot, but every little bit helps.
    @discardableResult
    public func preview(factory: @escaping ParameterFactoryType<P,T>) -> EmptyView {
        registration.register(factory: factory)
        return EmptyView()
    }
}

#endif
