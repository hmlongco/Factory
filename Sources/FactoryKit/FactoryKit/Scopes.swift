//
// Scopes.swift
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

// MARK: - Scope

/// Scopes are used to define the lifetime of resolved dependencies. Factory provides several scope types,
/// including `Singleton`, `Cached`, `Graph`, and `Shared`.
///
/// When a scope is associated with a Factory the first time the dependency is resolved a reference to that object
/// is cached. The next time that Factory is resolved a reference to the originally cached object will be returned.
///
/// That behavior can vary according to the scope type (e.g. Shared or Graph)
/// ```swift
/// extension Container {
///     var service: Factory<ServiceType> {
///         self { MyService() }
///             .singleton
///     }
/// }
/// ```
/// Scopes work hand in hand with Containers to managed object lifecycles. If the container ever goes our of scope, so
/// will all of its cached references.
///
/// If no scope is associated with a given Factory then the scope is considered to be unique and a new instance
/// of the dependency will be created each and every time that factory is resolved.
///
/// Class is @unchecked Sendable as all public state is managed via global locking mechanisms
public class Scope: @unchecked Sendable {

    fileprivate init() {}

    /// Internal function returns cached value if it exists. Otherwise it creates a new instance and caches that value for later reference.
    internal func resolve<T>(using cache: Cache, key: CacheKey, ttl: TimeInterval?, factory: () -> T) -> (T, Bool) {
        if let box = cache.value(forKey: key), let cached: T = unboxed(box: box) {
            if let ttl = ttl {
                let now = Date().timeIntervalSinceReferenceDate
                if (box.timestamp + ttl) > now {
                    cache.set(timestamp: now, forKey: key)
                    return (cached, false)
                }
            } else {
                return (cached, false)
            }
        }

        let keyLock = cache.resolutionLock(forKey: key)

        let result: (instance: T, cached: Bool) = keyLock.withLock {
            if let box = cache.value(forKey: key), let cached: T = unboxed(box: box) {
                if let ttl = ttl {
                    let now = Date().timeIntervalSinceReferenceDate
                    if (box.timestamp + ttl) > now {
                        cache.set(timestamp: now, forKey: key)
                        return (cached, false)
                    }
                } else {
                    return (cached, false)
                }
            }
            let instance = factory()
            if let box = box(instance) {
                if ttl == nil {
                    cache.set(value: box, forKey: key)
                } else {
                    var stampedBox = box
                    stampedBox.timestamp = Date().timeIntervalSinceReferenceDate
                    cache.set(value: stampedBox, forKey: key)
                }
            }
            return (instance, true)
        }

        cache.resolution(unlock: keyLock, forKey: key)

        return (result.instance, result.cached)
    }

    /// Internal function returns unboxed value if it exists
    fileprivate func unboxed<T>(box: AnyBox?) -> T? {
        (box as? StrongBox<T>)?.boxed
    }

    /// Internal function correctly boxes value depending upon scope type. A nil instance is never boxed.
    fileprivate func box<T>(_ instance: T) -> AnyBox? {
        guard case Optional<Any>.some = instance as Any else {
            return nil
        }
        return StrongBox<T>(scopeID: scopeID, timestamp: 0, boxed: instance)
    }

    internal let scopeID: UUID = UUID()
    internal let lock = CrossPlatformLock()

}

// MARK: - Scopes

extension Scope {

    /// A reference to the default cached scope manager.
    public static let cached = Cached()
    /// Defines a cached scope. The same instance will be returned by the factory until the cache is reset.
    public final class Cached: Scope, @unchecked Sendable {
        public override init() {
            super.init()
        }
    }

    /// A reference to the default graph scope manager.
    public static let graph = Graph()
    /// Defines the graph scope. A single instance of a given type will be returned during a given resolution cycle.
    ///
    /// This scope is managed and cleared by the main resolution function at the end of each resolution cycle.
    ///
    /// Graph scope must be enabled on the Container manager (`graphScopeEnabled`) or the Container's `defaultScope` must be set to `.graph`.`
    public final class Graph: Scope, @unchecked Sendable  {
        internal override init() {
            super.init()
        }
        internal override func resolve<T>(using cache: Cache, key: CacheKey, ttl: TimeInterval?, factory: () -> T) -> (T, Bool) {
            // ignore container's cache in favor of our own
            return super.resolve(using: self.cache, key: key, ttl: ttl, factory: factory)
        }
        // call to enter a new resolution level
        internal func enter() {
            lock.withLock {
                depth += 1
            }
        }
        // call to leave the current resolution level
        internal func leave() {
            lock.withLock {
                depth -= 1
                if depth == 0 {
                    cache.reset()
                }
            }
        }
        // reset graph scope
        internal func reset() {
            lock.withLock {
                cache.reset()
                depth = 0
            }
        }
        // depth of current resolution level
        public private(set) var depth: Int = 0
        /// Private shared cache
        internal var cache = Cache()
    }

    /// A reference to the default shared scope manager.
    public static let shared = Shared()
    /// Defines a shared (weak) scope. The same instance will be returned by the factory as long as someone maintains a strong reference.
    public final class Shared: Scope, @unchecked Sendable  {
        public override init() {
            super.init()
        }
        fileprivate override func unboxed<T>(box: AnyBox?) -> T? {
            // guard against weak optional types (double optionals)
            guard let box = box as? WeakBox, let instance = box.boxed as? T, case Optional<Any>.some = instance as Any else {
                return nil
            }
            return instance
        }
        /// Override function correctly boxes weak cache value
        fileprivate override func box<T>(_ instance: T) -> AnyBox? {
            // guard against weak optional types (double optionals) and ensure value is a reference type
            guard case Optional<Any>.some(let value) = instance as Any, type(of: value) is AnyObject.Type else {
                return nil
            }
            return WeakBox(scopeID: scopeID, timestamp: 0, boxed: value as AnyObject)
        }
    }

    /// A reference to the default singleton scope manager.
#if swift(>=5.5)
    @TaskLocal public static var singleton = Singleton()
#else
    public static let singleton = Singleton()
#endif
    /// Defines the singleton scope. The same instance will always be returned by the factory.
    public final class Singleton: Scope, InternalScopeCaching, @unchecked Sendable  {
        public override init() {
            self.cache = Cache()
            super.init()
        }
        internal init(from: Singleton) {
            self.cache = from.cache.clone()
            super.init()
        }
        internal override func resolve<T>(using cache: Cache, key: CacheKey, ttl: TimeInterval?, factory: () -> T) -> (T, Bool) {
            // ignore container's cache in favor of our own
            return super.resolve(using: self.cache, key: key, ttl: ttl, factory: factory)
        }
        /// Private shared cache
        internal var cache: Cache
        /// Reset
        public func reset() {
            cache.reset()
        }
        /// For testing
        public func clone() -> Singleton {
            .init(from: self)
        }
    }

    /// A reference to the default unique scope.
    ///
    /// If no scope cache is specified then Factory is running in unique mode.
    public static let unique = Unique()

    /// Defines the unique scope. A new instance of a given type will be returned on every resolution cycle.
    public final class Unique: Scope, @unchecked Sendable  {
        public override init() {
            super.init()
        }
        internal override final func resolve<T>(using cache: Cache, key: CacheKey, ttl: TimeInterval?, factory: () -> T) -> (T, Bool) {
            (factory(), true)
        }
    }

}

// MARK: - Caching

extension Scope {
    /// Internal class that manages scope caching for containers and scopes.
    ///
    /// Class is @unchecked Sendable as all mutable state (`cache` and `resolutionLocks`) is only accessed under `lock`.
    internal final class Cache: @unchecked Sendable {
        typealias CacheMap = [CacheKey:AnyBox]
        // locals
        var cache: CacheMap
        var resolutionLocks: [CacheKey: CrossPlatformLock] = [:]
        let lock = ReadWriteLock()
        /// internal cache support functions
        @inlinable @inline(__always) func value(forKey key: CacheKey) -> AnyBox? {
            lock.withReadLock { cache[key] }
        }
        @inlinable @inline(__always) func set(value: AnyBox, forKey key: CacheKey)  {
            lock.withWriteLock { cache[key] = value }
        }
        @inlinable @inline(__always) func set(timestamp: Double, forKey key: CacheKey)  {
            lock.withWriteLock { cache[key]?.timestamp = timestamp }
        }
        @inlinable @inline(__always) func removeValue(forKey key: FactoryKey) {
            lock.withWriteLock {
                for cacheKey in cache.keys.filter({ $0.key == key }) {
                    cache.removeValue(forKey: cacheKey)
                }
            }
        }
        internal func reset(scopeID: UUID) {
            lock.withWriteLock { cache = cache.filter { $1.scopeID != scopeID } }
        }
        /// Internal function to clear cache if needed
        internal func reset() {
            lock.withWriteLock {
                if !cache.isEmpty {
                    cache.removeAll(keepingCapacity: true)
                }
            }
        }
        // track locks per key, ensuring the same instance isn't instantiated more than once
        internal func resolutionLock(forKey key: CacheKey) -> CrossPlatformLock {
            lock.withWriteLock {
                if let keyLock = resolutionLocks[key] {
                    keyLock.locks += 1
                    return keyLock
                }
                let newLock = CrossPlatformLock()
                resolutionLocks[key] = newLock
                return newLock
            }
        }
        internal func resolution(unlock keyLock: CrossPlatformLock, forKey key: CacheKey) {
            lock.withWriteLock {
                keyLock.locks -= 1
                if keyLock.locks == 0 {
                    resolutionLocks.removeValue(forKey: key)
                }
            }
        }
        // lifecycle
        internal init(minimumCapacity: Int = 1024) {
            self.cache = .init(minimumCapacity: minimumCapacity)
        }
        internal init(copy: CacheMap) {
            self.cache = copy
        }
        internal func clone() -> Cache {
            lock.withReadLock { .init(copy: cache) }
        }
        internal func assign(map: CacheMap) {
            lock.withWriteLock { self.cache = map }
        }
#if DEBUG
        internal var isEmpty: Bool {
            lock.withReadLock { cache.isEmpty }
        }
#endif
    }
}

// MARK: - Scope Protocols

internal protocol InternalScopeCaching {
    var cache: Scope.Cache { get }
}

/// Internal box protocol for scope functionality
internal protocol AnyBox {
    var scopeID: UUID { get }
    var timestamp: Double { get set }
}

/// Strong box for strong references to a type
internal struct StrongBox<T>: AnyBox {
    let scopeID: UUID
    var timestamp: Double
    let boxed: T
}

/// Weak box for shared scope
internal struct WeakBox: AnyBox {
    let scopeID: UUID
    var timestamp: Double
    weak var boxed: AnyObject?
}
