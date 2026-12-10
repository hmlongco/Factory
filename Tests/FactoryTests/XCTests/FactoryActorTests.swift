import XCTest
@testable import FactoryKit

final class FactoryActorTests: XCTestCase {

    override func setUp() {
        super.setUp()
        Container.shared.reset()
    }

    func testResolveOnMainActor() async {
        let (a, b) = await Task.detached {
            await (Container.shared.coreMainActor.resolveOnMainActor(),
                   Container.shared.coreMainActor.resolveOnMainActor())
        }.value
        XCTAssertTrue(a !== b)
    }

    func testResolveOnMainActorWithParameter() async {
        let value = await Task.detached {
            await Container.shared.coreMainActorParameter.resolveOnMainActor(42).value
        }.value
        XCTAssertEqual(value, 42)
    }

    func testResolveOnGlobalActor() async {
        let (a, b) = await Task.detached {
            await (Container.shared.coreGlobalActor.resolveOnGlobalActor(TestActor.shared),
                   Container.shared.coreGlobalActor.resolveOnGlobalActor(TestActor.shared))
        }.value
        XCTAssertTrue(a !== b)
    }

    func testResolveOnGlobalActorWithParameter() async {
        let value = await Task.detached {
            await Container.shared.coreGlobalActorParameter.resolveOnGlobalActor(TestActor.shared, parameters: 42).value
        }.value
        XCTAssertEqual(value, 42)
    }

    @MainActor
    func testResolveOnActorHonorsRegistrations() async {
        Container.shared.coreMainActor.register { CoreMainActorService(registered: true) }
        let registered = await Task.detached {
            await Container.shared.coreMainActor.resolveOnMainActor().registered
        }.value
        XCTAssertTrue(registered)
    }

}

// resolveOnMainActor / resolveOnGlobalActor fixtures. Initializers assert isolation, so resolving without the hop traps.

@MainActor
private final class CoreMainActorService {
    let registered: Bool
    init(registered: Bool = false) {
        MainActor.assertIsolated()
        self.registered = registered
    }
}

@MainActor
private final class CoreMainActorParameterService {
    let value: Int
    init(value: Int) {
        MainActor.assertIsolated()
        self.value = value
    }
}

@TestActor
private final class CoreGlobalActorService {
    init() {
        TestActor.assertIsolated()
    }
}

@TestActor
private final class CoreGlobalActorParameterService {
    let value: Int
    init(value: Int) {
        TestActor.assertIsolated()
        self.value = value
    }
}

extension Container {
    @MainActor
    fileprivate var coreMainActor: Factory<CoreMainActorService> {
        self { CoreMainActorService() }
    }
    @MainActor
    fileprivate var coreMainActorParameter: ParameterFactory<Int, CoreMainActorParameterService> {
        self { CoreMainActorParameterService(value: $0) }
    }
    @TestActor
    fileprivate var coreGlobalActor: Factory<CoreGlobalActorService> {
        self { CoreGlobalActorService() }
    }
    @TestActor
    fileprivate var coreGlobalActorParameter: ParameterFactory<Int, CoreGlobalActorParameterService> {
        self { CoreGlobalActorParameterService(value: $0) }
    }
}
