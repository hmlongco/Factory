import XCTest
@testable import FactoryKit

let key1String = StaticString(stringLiteral: "s1")
let key1StringDup = StaticString(stringLiteral: "s1")
let key2String = StaticString(stringLiteral: "s2")
let key3Unicode = MyStaticScalar("\u{1F600}").value
let key4Unicode = MyStaticScalar("\u{1F601}").value

final class FactoryComponentTests: XCTestCase {

    let key1 = FactoryKey(type: UUID.self, key: key1String)
    let key1D = FactoryKey(type: UUID.self, key: key1StringDup)
    let key1S = FactoryKey(type: String.self, key: key1String)
    let key2 = FactoryKey(type: UUID.self, key: key2String)
    let key3U = FactoryKey(type: UUID.self, key: key3Unicode)
    let key4U = FactoryKey(type: UUID.self, key: key4Unicode)

    override func setUp() {
        super.setUp()
        Container.shared.reset()
    }

    func testScopeCache() {
        let cache = Scope.Cache()
        let scopeID = UUID()
        let strongBox = StrongBox(scopeID: scopeID, timestamp: 0, boxed: { MyService() })
        let anotherBox = StrongBox(scopeID: UUID(), timestamp: 0, boxed: { MyService() })
        // Finds nothing
        XCTAssertNil(cache.value(forKey: CacheKey(key1)))
        XCTAssertNil(cache.value(forKey: CacheKey(key2)))
        XCTAssertTrue(cache.isEmpty)
        // Finds for  key
        cache.set(value: strongBox, forKey: CacheKey(key1))
        cache.set(value: anotherBox, forKey: CacheKey(key2))
        XCTAssertNotNil(cache.value(forKey: CacheKey(key1)))
        XCTAssertNotNil(cache.value(forKey: CacheKey(key2)))
        XCTAssertFalse(cache.isEmpty)
        // Remove works
        cache.removeValue(forKey: key1)
        XCTAssertNil(cache.value(forKey: CacheKey(key1)))
        XCTAssertNotNil(cache.value(forKey: CacheKey(key2)))
        XCTAssertFalse(cache.isEmpty)
        // Reset works
        cache.reset()
        XCTAssertNil(cache.value(forKey: CacheKey(key1)))
        XCTAssertNil(cache.value(forKey: CacheKey(key2)))
        XCTAssertTrue(cache.isEmpty)
        // Scope reset works
        cache.set(value: strongBox, forKey: CacheKey(key1))
        cache.set(value: anotherBox, forKey: CacheKey(key2))
        cache.reset(scopeID: scopeID)
        XCTAssertNil(cache.value(forKey: CacheKey(key1)))
        XCTAssertNotNil(cache.value(forKey: CacheKey(key2)))
        XCTAssertFalse(cache.isEmpty)
        // Resolution locks start empty
        XCTAssertTrue(cache.resolutionLocks.isEmpty)
        // First request creates lock
        let lock1 = cache.resolutionLock(forKey: CacheKey(key1))
        XCTAssertEqual(lock1.locks, 1)
        XCTAssertEqual(cache.resolutionLocks.count, 1)
        // Second request for same key shares lock and bumps count
        let lock1B = cache.resolutionLock(forKey: CacheKey(key1))
        XCTAssertTrue(lock1 === lock1B)
        XCTAssertEqual(lock1.locks, 2)
        XCTAssertEqual(cache.resolutionLocks.count, 1)
        // Different key gets its own lock
        let lock2 = cache.resolutionLock(forKey: CacheKey(key2))
        XCTAssertFalse(lock1 === lock2)
        XCTAssertEqual(cache.resolutionLocks.count, 2)
        // Cache reset leaves in-flight locks alone
        cache.reset()
        XCTAssertEqual(cache.resolutionLocks.count, 2)
        // Partial unlock keeps lock
        cache.resolution(unlock: lock1, forKey: CacheKey(key1))
        XCTAssertEqual(lock1.locks, 1)
        XCTAssertTrue(cache.resolutionLocks[CacheKey(key1)] === lock1)
        // Final unlock removes lock
        cache.resolution(unlock: lock1, forKey: CacheKey(key1))
        XCTAssertEqual(lock1.locks, 0)
        XCTAssertNil(cache.resolutionLocks[CacheKey(key1)])
        cache.resolution(unlock: lock2, forKey: CacheKey(key2))
        XCTAssertTrue(cache.resolutionLocks.isEmpty)
        // New request after release gets a fresh lock
        let lock1C = cache.resolutionLock(forKey: CacheKey(key1))
        XCTAssertFalse(lock1 === lock1C)
        XCTAssertEqual(lock1C.locks, 1)
        cache.resolution(unlock: lock1C, forKey: CacheKey(key1))
        XCTAssertTrue(cache.resolutionLocks.isEmpty)
        // Scope resolution releases its lock on both miss and hit paths
        var calls = 0
        _ = Scope.cached.resolve(using: cache, key: CacheKey(key1), ttl: nil) { calls += 1; return UUID() }
        XCTAssertTrue(cache.resolutionLocks.isEmpty)
        _ = Scope.cached.resolve(using: cache, key: CacheKey(key1), ttl: nil) { calls += 1; return UUID() }
        XCTAssertTrue(cache.resolutionLocks.isEmpty)
        XCTAssertEqual(calls, 1)
        // Uncacheable (nil) results always take the slow path and still release
        _ = Scope.cached.resolve(using: cache, key: CacheKey(key2), ttl: nil) { Optional<UUID>.none }
        _ = Scope.cached.resolve(using: cache, key: CacheKey(key2), ttl: nil) { Optional<UUID>.none }
        XCTAssertTrue(cache.resolutionLocks.isEmpty)
    }

    func testScopeTTLRecheckInsideResolutionLock() {
        let cache = Scope.Cache()
        let expected = UUID()
        // Hold the key lock so the resolving thread blocks after its first (missed) cache check.
        let keyLock = cache.resolutionLock(forKey: CacheKey(key1))
        keyLock.lock()
        let outcome = ResolutionOutcome()
        let done = expectation(description: "resolved")
        Thread.detachNewThread { [key1] in
            outcome.result = Scope.cached.resolve(using: cache, key: CacheKey(key1), ttl: 60) {
                outcome.factoryCalled = true
                return UUID()
            }
            done.fulfill()
        }
        // The resolving thread bumps the lock count when it queues on the lock.
        let deadline = Date().addingTimeInterval(5)
        while keyLock.locks < 2 && Date() < deadline { usleep(1000) }
        XCTAssertEqual(keyLock.locks, 2)
        // Store a fresh value while it waits, then release it. Its second check should find it.
        let box = StrongBox(scopeID: Scope.cached.scopeID, timestamp: Date().timeIntervalSinceReferenceDate, boxed: expected)
        cache.set(value: box, forKey: CacheKey(key1))
        keyLock.unlock()
        wait(for: [done], timeout: 5)
        cache.resolution(unlock: keyLock, forKey: CacheKey(key1))
        XCTAssertEqual(outcome.result?.0, expected)
        XCTAssertEqual(outcome.result?.1, false)
        XCTAssertFalse(outcome.factoryCalled)
    }

    func testScopeTimestampOnlyStampedWhenTTLExists() {
        let cache = Scope.Cache()
        _ = Scope.cached.resolve(using: cache, key: CacheKey(key1), ttl: nil) { UUID() }
        XCTAssertEqual(cache.value(forKey: CacheKey(key1))?.timestamp, 0)
        _ = Scope.cached.resolve(using: cache, key: CacheKey(key2), ttl: 60) { UUID() }
        XCTAssertGreaterThan(cache.value(forKey: CacheKey(key2))?.timestamp ?? 0, 0)
    }

    func testSharedScopeTimestampOnlyStampedWhenTTLExists() {
        // same check for the WeakBox path in Scope.Shared.box
        let cache = Scope.Cache()
        let a = Scope.shared.resolve(using: cache, key: CacheKey(key1), ttl: nil) { MyService() }
        let b = Scope.shared.resolve(using: cache, key: CacheKey(key2), ttl: 60) { MyService() }
        XCTAssertEqual(cache.value(forKey: CacheKey(key1))?.timestamp, 0)
        XCTAssertGreaterThan(cache.value(forKey: CacheKey(key2))?.timestamp ?? 0, 0)
        withExtendedLifetime((a, b)) {}
    }

    func testScopeTTLHitRestartsClock() {
        let cache = Scope.Cache()
        let key = CacheKey(key1)
        _ = Scope.cached.resolve(using: cache, key: key, ttl: 60) { UUID() }
        let stamped = cache.value(forKey: key)?.timestamp ?? 0
        Thread.sleep(forTimeInterval: 0.02)
        let (_, instantiated) = Scope.cached.resolve(using: cache, key: key, ttl: 60) { UUID() }
        XCTAssertFalse(instantiated)
        XCTAssertGreaterThan(cache.value(forKey: key)?.timestamp ?? 0, stamped)
    }

    func testScopeTTLExpiresAndRestamps() {
        let cache = Scope.Cache()
        let key = CacheKey(key1)
        let first = Scope.cached.resolve(using: cache, key: key, ttl: 0.01) { UUID() }
        Thread.sleep(forTimeInterval: 0.05)
        let second = Scope.cached.resolve(using: cache, key: key, ttl: 0.01) { UUID() }
        XCTAssertTrue(second.1)
        XCTAssertNotEqual(first.0, second.0)
        XCTAssertGreaterThan(cache.value(forKey: key)?.timestamp ?? 0, 0)
    }

    /// Documents 3.7.0 behavior: an entry cached before any TTL existed carries timestamp 0, so the
    /// first resolution that supplies a TTL treats it as expired and rebuilds it once.
    func testScopeCachedWithoutTTLRebuildsOnceWhenTTLAdded() {
        let cache = Scope.Cache()
        let key = CacheKey(key1)
        let first = Scope.cached.resolve(using: cache, key: key, ttl: nil) { UUID() }
        let second = Scope.cached.resolve(using: cache, key: key, ttl: 60) { UUID() }
        XCTAssertTrue(second.1)
        XCTAssertNotEqual(first.0, second.0)
        let third = Scope.cached.resolve(using: cache, key: key, ttl: 60) { UUID() }
        XCTAssertFalse(third.1)
        XCTAssertEqual(second.0, third.0)
    }

    func testFactoryKey() {
        // All should match
        XCTAssertEqual(key1, key1)
        XCTAssertEqual(key1S, key1S)
        XCTAssertEqual(key1, key1D)
        XCTAssertEqual(key1S, key1S)
        XCTAssertEqual(key2, key2)
        XCTAssertEqual(key3U, key3U)
        // Dup should match
        XCTAssertEqual(key1, key1D)
        // All should not match
        XCTAssertNotEqual(key1, key1S)
        XCTAssertNotEqual(key1, key3U)
        XCTAssertNotEqual(key1, key2)
        XCTAssertNotEqual(key3U, key4U)
    }

    func testFactoryKeyEdgeCases() {
        let f1 = FactoryKey(type: Int.self, key: key1String)
        XCTAssertEqual(f1, f1)
        let f2a = FactoryKey(type: Int.self, key: key1String)
        let f2b = FactoryKey(type: Int.self, key: key1StringDup)
        XCTAssertEqual(f2a, f2b)
        let f3 = FactoryKey(type: Int.self, key: key3Unicode)
        XCTAssertEqual(f3, f3)
        let f3a = FactoryKey(type: Int.self, key: key3Unicode)
        let f3b = FactoryKey(type: Int.self, key: key3Unicode)
        XCTAssertEqual(f3a, f3b)
        let f4a = FactoryKey(type: Int.self, key: key1String)
        let f4b = FactoryKey(type: Int.self, key: key3Unicode)
        XCTAssertNotEqual(f4a, f4b)
        var hasher = Hasher()
        let h1 = FactoryKey(type: Int.self, key: key1String)
        h1.hash(into: &hasher)
        let h2 = FactoryKey(type: Int.self, key: key3Unicode)
        h2.hash(into: &hasher)
    }

    func testParameterizedCacheKey() {
        let f1 = CacheKey(FactoryKey(type: Int.self, key: key1String))
        let f2 = CacheKey(FactoryKey(type: Int.self, key: key1String))
        XCTAssertEqual(f1, f2)
        let f1f = CacheKey(f1.key, parameter: "foo")
        XCTAssertNotEqual(f1f, f2)
        let f2f = CacheKey(f2.key, parameter: "foo")
        XCTAssertEqual(f1f, f2f)
        let f1b = CacheKey(f2.key, parameter: "bar")
        XCTAssertNotEqual(f1b, f2f)
        let f1v = CacheKey(f1.key, parameter: ())
        XCTAssertEqual(f1v, f1)
        XCTAssertEqual(f1f.key, f1.key)
        XCTAssertEqual(f1b.key, f2.key)
    }

}

struct MyStaticScalar: ExpressibleByUnicodeScalarLiteral {
    typealias UnicodeScalarLiteralType = StaticString
    let value: StaticString
    init(unicodeScalarLiteral value: StaticString) {
        self.value = value
    }
}

private final class ResolutionOutcome: @unchecked Sendable {
    var result: (UUID, Bool)?
    var factoryCalled = false
}
