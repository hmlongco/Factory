import XCTest
@testable import FactoryKit

final class FactoryScopeTests: XCTestCase {

    override func setUp() {
        super.setUp()
        Container.shared.reset()
        CustomContainer.shared.reset()
    }

    func testUniqueScope() throws {
        let service1 = Container.shared.myServiceType()
        let service2 = Container.shared.myServiceType()
        XCTAssertTrue(service1.id != service2.id)
    }

    func testExplicitUniqueScope() throws {
        let service1 = Container.shared.uniqueServiceType()
        let service2 = Container.shared.uniqueServiceType()
        XCTAssertTrue(service1.id != service2.id)
    }

    func testCachedScope() throws {
        let service1 = Container.shared.cachedService()
        let service2 = Container.shared.cachedService()
        XCTAssertTrue(service1.id == service2.id)
        let service3 = Container.shared.cachedService()
        XCTAssertTrue(service2.id == service3.id)
    }

    func testOptionalCachedScope() throws {
        let service1: MyServiceType? = Container.shared.cachedOptionalService()
        let service2: MyServiceType? = Container.shared.cachedOptionalService()
        XCTAssertNotNil(service1)
        XCTAssertNotNil(service2)
        // Shared cached item ids should match
        XCTAssertTrue(service1?.id == service2?.id)
        let oldID = service1?.id
        XCTAssertNotNil(oldID)
        // Clear cache
        Container.shared.manager.reset()
        let service3: MyServiceType? = Container.shared.cachedOptionalService()
        XCTAssertNotNil(service3)
        // Shared instance should have released so new and old ids should not match
        XCTAssertTrue(oldID != service3?.id)
    }

    func testEmptyOptionalCachedScope() throws {
        let emptyService1: MyServiceType? = Container.shared.cachedEmptyOptionalService()
        let emptyService2: MyServiceType? = Container.shared.cachedEmptyOptionalService()
        XCTAssertNil(emptyService1)
        XCTAssertNil(emptyService2)
        // test caching after registration
        Container.shared.cachedEmptyOptionalService.register { MyService() }
        let service1: MyServiceType? = Container.shared.cachedOptionalService()
        let service2: MyServiceType? = Container.shared.cachedOptionalService()
        XCTAssertNotNil(service1)
        XCTAssertNotNil(service2)
        // Shared cached item ids should match
        XCTAssertTrue(service1?.id == service2?.id)
        let oldID = service1?.id
        XCTAssertNotNil(oldID)
        // Clear cache
        Container.shared.manager.reset()
        let service3: MyServiceType? = Container.shared.cachedOptionalService()
        XCTAssertNotNil(service3)
        // Shared instance should have released so new and old ids should not match
        XCTAssertTrue(oldID != service3?.id)
    }

    func testCachedScopeGlobalReset() throws {
        let service1 = Container.shared.cachedService()
        let service2 = Container.shared.cachedService()
        XCTAssertTrue(service1.id == service2.id)
        Container.shared.manager.reset()
        let service3 = Container.shared.cachedService()
        XCTAssertTrue(service2.id != service3.id)
    }

    func testCachedScopeAutoRelease() throws {
        let service1 = Container.shared.cachedService()
        let service2 = Container.shared.cachedService()
        XCTAssertTrue(service1.id == service2.id)
        Container.shared.cachedService.register { MyService() }
        let service3 = Container.shared.cachedService()
        XCTAssertTrue(service2.id != service3.id)
    }

    func testSharedScope() throws {
        var service1: MyServiceType? = Container.shared.sharedService()
        var service2: MyServiceType? = Container.shared.sharedService()
        XCTAssertNotNil(service1)
        XCTAssertNotNil(service2)
        // Shared cached item ids should match
        XCTAssertTrue(service1?.id == service2?.id)
        let oldID = service1?.id
        XCTAssertNotNil(oldID)
        service1 = nil
        service2 = nil
        let service3: MyServiceType? = Container.shared.sharedService()
        XCTAssertNotNil(service3)
        // Shared instance should have released so new and old ids should not match
        XCTAssertTrue(oldID != service3?.id)
    }

    func testGraphScope() throws {
        // Has base to graph scope
        let graph1 = CustomContainer.shared.graphWrapper()
        XCTAssertTrue(graph1.service1.id == graph1.service2.id)
        XCTAssertTrue(CustomContainer.shared.manager.isEmpty(.scope))
        // No base to the graph scope
        let graph2 = GraphWrapper()
        XCTAssertTrue(graph2.service1.id != graph2.service2.id)
        XCTAssertTrue(CustomContainer.shared.manager.isEmpty(.scope))
    }

    func testExplicitProtocolSharedScope() throws {
        var service1: MyServiceType? = Container.shared.sharedExplicitProtocol()
        var service2: MyServiceType? = Container.shared.sharedExplicitProtocol()
        XCTAssertNotNil(service1)
        XCTAssertNotNil(service2)
        // Shared cached item ids should match
        XCTAssertTrue(service1?.id == service2?.id)
        let oldID = service1?.id
        XCTAssertNotNil(oldID)
        service1 = nil
        service2 = nil
        let service3: MyServiceType? = Container.shared.sharedExplicitProtocol()
        XCTAssertNotNil(service3)
        // Shared instance should have released so new and old ids should not match
        XCTAssertTrue(oldID != service3?.id)
    }

    func testInferredProtocolSharedScope() throws {
        var service1: MyServiceType? = Container.shared.sharedInferredProtocol()
        var service2: MyServiceType? = Container.shared.sharedInferredProtocol()
        XCTAssertNotNil(service1)
        XCTAssertNotNil(service2)
        // Shared cached item ids should match
        XCTAssertTrue(service1?.id == service2?.id)
        let oldID = service1?.id
        XCTAssertNotNil(oldID)
        service1 = nil
        service2 = nil
        let service3: MyServiceType? = Container.shared.sharedInferredProtocol()
        XCTAssertNotNil(service3)
        // Shared instance should have released so new and old ids should not match
        XCTAssertTrue(oldID != service3?.id)
    }

    func testOptionalSharedScope() throws {
        var service1: MyServiceType? = Container.shared.sharedOptionalProtocol()
        var service2: MyServiceType? = Container.shared.sharedOptionalProtocol()
        XCTAssertNotNil(service1)
        XCTAssertNotNil(service2)
        // Shared cached item ids should match
        XCTAssertEqual(service1?.id, service2?.id)
        let oldID = service1?.id
        XCTAssertNotNil(oldID)
        service1 = nil
        service2 = nil
        let service3: MyServiceType? = Container.shared.sharedOptionalProtocol()
        XCTAssertNotNil(service3)
        // Shared instance should have released so new and old ids should not match
        XCTAssertTrue(oldID != service3?.id)
    }

    func testOptionalValueSharedScope() throws {
        var service1: MyServiceType? = Container.shared.optionalValueService()
        var service2: MyServiceType? = Container.shared.optionalValueService()
        XCTAssertNotNil(service1)
        XCTAssertNotNil(service2)
        // Value types aren't shared so cached item ids should NOT match
        XCTAssertTrue(service1?.id != service2?.id)
        let oldID = service1?.id
        XCTAssertNotNil(oldID)
        service1 = nil
        service2 = nil
        let service3: MyServiceType? = Container.shared.optionalValueService()
        XCTAssertNotNil(service3)
        // New and old ids should still not match
        XCTAssertTrue(oldID != service3?.id)
    }

    func testSharedScopeGlobalReset() throws {
        let service1: MyServiceType = Container.shared.sharedService()
        let service2: MyServiceType = Container.shared.sharedService()
        XCTAssertTrue(service1.id == service2.id)
        Container.shared.manager.reset()
        let service3: MyServiceType? = Container.shared.sharedService()
        XCTAssertTrue(service2.id != service3?.id)
    }

    func testSharedScopeAutoRelease() throws {
        let service1 = Container.shared.sharedService()
        let service2 = Container.shared.sharedService()
        XCTAssertTrue(service1.id == service2.id)
        Container.shared.sharedService.register { MyService() }
        let service3 = Container.shared.sharedService()
        XCTAssertTrue(service2.id != service3.id)
    }

    func testSingletonScope() throws {
        let service1 = Container.shared.singletonService()
        let service2 = Container.shared.singletonService()
        XCTAssertTrue(service1.id == service2.id)
        let service3 = Container.shared.singletonService()
        XCTAssertTrue(service2.id == service3.id)
    }

    func testSingletonScopeGlobalReset() throws {
        let service1: MyServiceType = Container.shared.singletonService()
        let service2: MyServiceType = Container.shared.singletonService()
        XCTAssertTrue(service1.id == service2.id)
        Container.shared.manager.reset(scope: .singleton)
        let service3: MyServiceType? = Container.shared.singletonService()
        // Existing instance as scope not reset since container doesn't manage singletons
        XCTAssertTrue(service2.id == service3?.id)
        Scope.singleton.reset()
        let service4: MyServiceType? = Container.shared.singletonService()
        // Scope reset so new instance
        XCTAssertFalse(service2.id == service4?.id)
    }

    func testCustomCachedScope() throws {
        let service1 = Container.shared.sessionService()
        let service2 = Container.shared.sessionService()
        XCTAssertTrue(service1.id == service2.id)
        Container.shared.manager.reset(scope: .session)
        let service3 = Container.shared.sessionService()
        XCTAssertTrue(service2.id != service3.id)
    }

    func testValueCachedScope() throws {
        let service1 = Container.shared.valueService()
        let service2 = Container.shared.valueService()
        XCTAssertTrue(service1.id == service2.id)
        Container.shared.manager.reset(scope: .cached)
        let service3 = Container.shared.valueService()
        XCTAssertTrue(service2.id != service3.id)
    }

    func testValueSharedScope() throws {
        let service1 = Container.shared.sharedValueService()
        let service2 = Container.shared.sharedValueService()
        XCTAssertTrue(service1.id != service2.id) // value types can't be shared
    }

    func testNilService() throws {
        Container.shared.nilSService.reset()
        let service1 = Container.shared.nilSService()
        XCTAssertNil(service1)
        Container.shared.nilSService.register {
            MyService()
        }
        let service2 = Container.shared.nilSService()
        XCTAssertNotNil(service2)
    }

    func testNilScopedServiceCaching() throws {
        Container.shared.nilCachedService.reset()
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope))
        let service1 = Container.shared.nilCachedService()
        XCTAssertNil(service1)
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope)) // nothing caches
        let service2 = Container.shared.nilCachedService()
        XCTAssertNil(service2)
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope)) // nothing caches
        Container.shared.nilCachedService.register {
            MyService()
        }
        let service3 = Container.shared.nilCachedService()
        XCTAssertNotNil(service3)
        XCTAssertFalse(Container.shared.manager.isEmpty(.scope)) // cached value
        Container.shared.nilCachedService.register {
            nil
        }
        let service4 = Container.shared.nilCachedService()
        XCTAssertNil(service4) // cache was reset by registration
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope)) // nothing cached
    }

    func testNilSharedServiceCaching() throws {
        Container.shared.nilSharedService.reset()
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope))
        let service1 = Container.shared.nilSharedService()
        XCTAssertNil(service1)
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope)) // nothing caches
        let service2 = Container.shared.nilSharedService()
        XCTAssertNil(service2)
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope)) // nothing caches
        Container.shared.nilSharedService.register {
            MyService()
        }
        let service3 = Container.shared.nilSharedService()
        XCTAssertNotNil(service3)
        let service4 = Container.shared.nilSharedService()
        XCTAssertNotNil(service4)
        XCTAssertTrue(service3?.id == service4?.id)
        XCTAssertFalse(Container.shared.manager.isEmpty(.scope)) // cached value
        Container.shared.nilSharedService.register {
            nil
        }
        let service5 = Container.shared.nilSharedService()
        XCTAssertNil(service5) // cache was reset by registration
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope)) // nothing cached
    }

    func testImplementsGraphScope() throws {
        // Temporarily enable
        Container.shared.manager.graphScopeEnabled = true
        // Has base to graph scope
        let consumer = Container.shared.consumer()
        XCTAssertTrue(consumer.ids.id == consumer.values.id)
        // No base to the graph scope
        let consumer2 = ProtocolConsumer()
        XCTAssertTrue(consumer2.ids.id != consumer2.values.id)
        // reset
        Container.shared.manager.graphScopeEnabled = false
    }

    func testRegisteringNewScope() throws {
        Container.shared.manager.reset()
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope))
        let service1 = Container.shared.nilSService()
        XCTAssertNil(service1)
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope)) // nothing caches
        Container.shared.nilSService.register {
            MyService()
        }
        let service2 = Container.shared.nilSService()
        XCTAssertNotNil(service2)
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope)) // nothing caches
        Container.shared.nilSService
            .register { MyService() }
            .scope(.cached)
        let service3 = Container.shared.nilSService()
        XCTAssertNotNil(service3)
        XCTAssertFalse(Container.shared.manager.isEmpty(.scope)) // should be cached
        let service4 = Container.shared.nilSService()
        XCTAssertNotNil(service4)
        XCTAssertTrue(service3?.id == service4?.id) // should be cached
    }

    func testDeprecatedRegisteringNewScope() throws {
        Container.shared.manager.reset()
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope))
        let service1 = Container.shared.nilSService()
        XCTAssertNil(service1)
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope)) // nothing caches
        Container.shared.nilSService.register {
            MyService()
        }
        let service2 = Container.shared.nilSService()
        XCTAssertNotNil(service2)
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope)) // nothing caches
        Container.shared.nilSService
            .scope(.cached)
            .register { MyService() }
        let service3 = Container.shared.nilSService()
        XCTAssertNotNil(service3)
        XCTAssertFalse(Container.shared.manager.isEmpty(.scope)) // should be cached
        let service4 = Container.shared.nilSService()
        XCTAssertNotNil(service4)
        XCTAssertTrue(service3?.id == service4?.id) // should be cached
    }

    func testSingletonSameContainerType() throws {
        let container1 = FirstSingletonContainer()
        //container1.manager.trace.toggle()
        let service1 = container1.myServiceType()
        let service2 = container1.myServiceType()
        XCTAssertTrue(service1.id == service2.id)
        let container2 = FirstSingletonContainer()
        let service3 = container2.myServiceType()
        let service4 = container2.myServiceType()
        XCTAssertTrue(service3.id == service4.id)
        XCTAssertTrue(service1.id == service3.id)
    }

    func testSingletonAcrossContainerTypes() throws {
        let container1 = FirstSingletonContainer()
        container1.manager.trace.toggle()
        let service1 = container1.sharedContainerService()
        let container2 = SecondSingletonContainer()
        let service2 = container2.sharedContainerService()
        XCTAssertTrue(service1.id == service2.id)
        container1.manager.trace.toggle()
    }

    @available(iOS 15, *)
    func testSingletonScopeTimeToLive() async throws {
        Container.shared.singletonService.timeToLive(0.01)
        let service1 = Container.shared.singletonService()
        let service2 = Container.shared.singletonService()
        XCTAssertTrue(service1.id == service2.id)
        // delay
        try await Task.sleep(nanoseconds: 10_100_000)
        // resolution should fail ttl test and return new instance
        let service3 = Container.shared.singletonService()
        XCTAssertTrue(service2.id != service3.id)
    }
    
    func testUniqueResolutionOnCachedContainer() throws {
        let service1 = CachedContainer.shared.uniqueService()
        let service2 = CachedContainer.shared.uniqueService()
        XCTAssertTrue(service1 !== service2)
        XCTAssertTrue(service1.id != service2.id)
    }

    // MARK: - register invalidates defaultScope caches

    func testRegisterInvalidatesDefaultScopeCache() {
        let container = CachedContainer()
        let service1 = container.defaultScopedService()
        // proves the default scope really is caching
        XCTAssertEqual(service1.id, container.defaultScopedService().id)
        container.defaultScopedService.register { MyService() }
        let service2 = container.defaultScopedService()
        XCTAssertNotEqual(service1.id, service2.id)
        // and the replacement is itself cached
        XCTAssertEqual(service2.id, container.defaultScopedService().id)
    }

    func testRegisterInvalidatesDefaultScopeCacheWhenFactoryHasOptions() {
        let container = CachedContainer()
        let service1 = container.defaultScopedContextService()
        XCTAssertEqual(service1.id, container.defaultScopedContextService().id)
        container.defaultScopedContextService.register { MyService() }
        let service2 = container.defaultScopedContextService()
        XCTAssertNotEqual(service1.id, service2.id)
        XCTAssertEqual(service2.id, container.defaultScopedContextService().id)
    }

    func testRegisterInvalidatesDefaultSingletonScopeCache() {
        // singleton scope owns its cache (InternalScopeCaching), a different branch from manager.cache
        addTeardownBlock { Scope.singleton.reset() }
        let container = FirstSingletonContainer()
        let service1 = container.myServiceType()
        XCTAssertEqual(service1.id, container.myServiceType().id)
        container.myServiceType.register { MyService() }
        XCTAssertNotEqual(service1.id, container.myServiceType().id)
    }

    // MARK: - timeToLive as a modifier

    func testFactoryDefinedTimeToLiveOverridesExternalValue() {
        let container = TTLContainer()
        container.ttlInFactory.timeToLive(0.01)
        // building the factory again re-applies 60, so the 10 ms value is gone
        let service1 = container.ttlInFactory()
        Thread.sleep(forTimeInterval: 0.05)
        XCTAssertEqual(service1.id, container.ttlInFactory().id)
    }

    func testOnceKeepsExternalTimeToLive() {
        let container = TTLContainer()
        container.ttlInFactoryOnce.timeToLive(0.01)
        let service1 = container.ttlInFactoryOnce()
        Thread.sleep(forTimeInterval: 0.05)
        XCTAssertNotEqual(service1.id, container.ttlInFactoryOnce().id)
    }

    func testRegisterIgnoredAndCacheKeptWhenOnceDoesNotMatch() {
        let container = TTLContainer()
        // first access marks this key's options as once
        let service1 = container.ttlInFactoryOnce()
        // a Factory for the same key that was built without once() can't register over it
        let plain = Factory<MyService>(container, key: "ttlInFactoryOnce") { MyService() }
        plain.register { MyService() }
        XCTAssertEqual(service1.id, container.ttlInFactoryOnce().id)
    }

}

extension SharedContainer {
    fileprivate var sharedContainerService: Factory<MyServiceType> {
        self { MyService() }
    }
}

fileprivate final class FirstSingletonContainer: SharedContainer, AutoRegistering {
    static let shared = FirstSingletonContainer()
    func autoRegister() {
        manager.defaultScope = .singleton
    }
    var myServiceType: Factory<MyServiceType> {
        self { MyService() }
    }
    let manager = ContainerManager()
}

fileprivate final class SecondSingletonContainer: SharedContainer, AutoRegistering {
    static let shared = SecondSingletonContainer()
    func autoRegister() {
        manager.defaultScope = .singleton
    }
    var myServiceType: Factory<MyServiceType> {
        self { MyService() }
    }
    let manager = ContainerManager()
}


fileprivate final class CachedContainer: SharedContainer, AutoRegistering {
    static let shared: CachedContainer = CachedContainer()
    let manager: ContainerManager = ContainerManager()
    func autoRegister() {
        manager.defaultScope = .cached
    }
    var uniqueService: Factory<MyService> {
        self { MyService() }.unique
    }
    /// No options at all: takes the "no options entry yet" branch in register(factory:).
    var defaultScopedService: Factory<MyService> {
        self { MyService() }
    }
    /// Has an options entry (an argument context that never matches) but no scope of its own:
    /// takes the "options exist, scope is nil" branch.
    var defaultScopedContextService: Factory<MyService> {
        self { MyService() }
            .onArg("factory.tests.never.set") { MyService() }
    }
}

fileprivate final class TTLContainer: SharedContainer {
    static let shared = TTLContainer()
    let manager = ContainerManager()
    var ttlInFactory: Factory<MyService> {
        self { MyService() }.cached.timeToLive(60)
    }
    var ttlInFactoryOnce: Factory<MyService> {
        self { MyService() }.cached.timeToLive(60).once()
    }
}
