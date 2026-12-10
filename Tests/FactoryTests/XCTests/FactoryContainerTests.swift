import XCTest
@testable import FactoryKit

#if canImport(SwiftUI)
import SwiftUI
#endif

final class FactoryContainerTests: XCTestCase {

    override func setUp() {
        super.setUp()
        Container.shared.reset()
        CustomContainer.shared.reset()
    }

    func testDecorators() {
        CustomContainer.count = 0
        let _ = CustomContainer.shared.decorated()
        XCTAssertEqual(CustomContainer.shared.count, 2)
    }

    func testPushPop() throws {
        let service1 = Container.shared.myServiceType()
        XCTAssertTrue(service1.text() == "MyService")

        // add registration and test initial state
        Container.shared.myServiceType.register(factory: { MockServiceN(1) })
        let service2 = Container.shared.myServiceType()
        XCTAssertTrue(service2.text() == "MockService1")

        // push and test changed state
        Container.shared.manager.push()
        Container.shared.myServiceType.register(factory: { MockServiceN(2) })
        let service3 = Container.shared.myServiceType()
        XCTAssertTrue(service3.text() == "MockService2")

        // pop and ensure we're back to initial state
        Container.shared.manager.pop()
        let service4 = Container.shared.myServiceType()
        XCTAssertTrue(service4.text() == "MockService1")

        // pop again (which does nothing) and test for initial state
        Container.shared.manager.pop()
        let service5 = Container.shared.myServiceType()
        XCTAssertTrue(service5.text() == "MockService1")
    }

    func testReset() throws {
        let service1 = Container.shared.myServiceType()
        XCTAssertTrue(service1.text() == "MyService")

        Container.shared.myServiceType.register(factory: { MockService() })
        let service2 = Container.shared.myServiceType()
        XCTAssertTrue(service2.text() == "MockService")

        Container.shared.manager.reset()

        let service3 = Container.shared.myServiceType()
        XCTAssertTrue(service3.text() == "MyService")
    }

    func testWithFunction() throws {
        let service1 = Container.shared.myServiceType()
        XCTAssertTrue(service1.text() == "MyService")

        Container.shared {
            $0.myServiceType.register(factory: { MockService() })
        }

        let service2 = Container.shared.myServiceType()
        XCTAssertTrue(service2.text() == "MockService")
    }

    func testWithFunctionAsync() async throws {
        // a transform that awaits selects the async overload, which returns the container
        let container = await Container.shared { c in
            await Task.yield()
            c.myServiceType.register { MockService() }
        }
        XCTAssertTrue(container === Container.shared)
        XCTAssertEqual(Container.shared.myServiceType().text(), "MockService")
    }

    func testWithFunctionOnCustomContainer() throws {
        CustomContainer.shared { $0.test.register { MockServiceN(7) } }
        XCTAssertEqual(CustomContainer.shared.test().text(), "MockService7")
    }

    @available(*, deprecated)
    func testDeprecatedWithFunction() throws {
        let container = Container.shared.with { $0.myServiceType.register { MockService() } }
        XCTAssertTrue(container === Container.shared)
        XCTAssertEqual(Container.shared.myServiceType().text(), "MockService")
    }

    @available(*, deprecated)
    func testDeprecatedWithFunctionAsync() async throws {
        let container = await Container.shared.with { c in
            await Task.yield()
            c.myServiceType.register { MockServiceN(3) }
        }
        XCTAssertTrue(container === Container.shared)
        XCTAssertEqual(Container.shared.myServiceType().text(), "MockService3")
    }

    #if canImport(SwiftUI)
    func testPreviewFunction() throws {
        let service1 = Container.shared.myServiceType()
        XCTAssertTrue(service1.text() == "MyService")

        Container.shared {
            $0.myServiceType.register(factory: { MockService() })
        }

        let service2 = Container.shared.myServiceType()
        XCTAssertTrue(service2.text() == "MockService")

        Container.shared {
            $0.myServiceType.register(factory: { MockServiceN(9) })
        }

        let service3 = Container.shared.myServiceType()
        XCTAssertTrue(service3.text() == "MockService9")
    }

    func testPreviewFunctionReturnsEmptyView() throws {
        let view = Container.shared { $0.myServiceType.register { MockService() } }
        XCTAssertTrue(type(of: view) == EmptyView.self)
        XCTAssertEqual(Container.shared.myServiceType().text(), "MockService")
    }

    @available(*, deprecated)
    func testDeprecatedPreviewFunctions() throws {
        // instance version
        let view1 = Container.shared.preview { $0.myServiceType.register { MockServiceN(1) } }
        XCTAssertTrue(type(of: view1) == EmptyView.self)
        XCTAssertEqual(Container.shared.myServiceType().text(), "MockService1")
        // static version operates on shared
        let view2 = Container.preview { $0.myServiceType.register { MockServiceN(2) } }
        XCTAssertTrue(type(of: view2) == EmptyView.self)
        XCTAssertEqual(Container.shared.myServiceType().text(), "MockService2")
        // custom container
        CustomContainer.preview { $0.test.register { MockServiceN(3) } }
        XCTAssertEqual(CustomContainer.shared.test().text(), "MockService3")
    }
    #endif

    func testConvenienceFunctions() throws {
        XCTAssertNotNil(Container.shared.cachedCoverage())
        XCTAssertNotNil(Container.shared.graphCoverage())
        XCTAssertNotNil(Container.shared.scopeCoverage())
        XCTAssertNotNil(Container.shared.sharedCoverage())
        XCTAssertNotNil(Container.shared.singletonCoverage())
        XCTAssertNotNil(Container.shared.uniqueCoverage())
    }

    func testDefaultScopeGraphEnablesGraphScope() throws {
        let manager = ContainerManager()
        XCTAssertFalse(manager.graphScopeEnabled)
        manager.defaultScope = .graph
        XCTAssertTrue(manager.graphScopeEnabled)
    }

    func testIsEmpty() throws {
        XCTAssertTrue(Container.shared.manager.isEmpty(.all))
        XCTAssertTrue(Container.shared.manager.isEmpty(.registration))
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope))
        XCTAssertTrue(Container.shared.manager.isEmpty(.none))
        Container.shared.myServiceType.once() // coverage
        XCTAssertTrue(Container.shared.manager.isEmpty(.context))
    }

}

private extension Container {
    var cachedCoverage: Factory<MyService?> { self { MyService() }.cached }
    var graphCoverage: Factory<MyService?> { self { MyService() }.graph }
    var scopeCoverage: Factory<MyService?> { self { MyService() }.scope(.session) }
    var sharedCoverage: Factory<MyService?> { self { MyService() }.shared }
    var singletonCoverage: Factory<MyService?>  { self { MyService() }.singleton }
    var uniqueCoverage: Factory<MyService?>  { self { MyService() }.unique }
}
