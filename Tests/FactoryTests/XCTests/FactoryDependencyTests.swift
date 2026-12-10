import XCTest
@testable import FactoryKit

final class FactoryDependencyTests: XCTestCase {

    override func setUp() {
        super.setUp()
        Container.shared.reset()
        DependencyTestContainer.shared.reset()
    }

    // MARK: dependency(_:) on Container.shared

    func testDependencyResolvesFromSharedContainer() {
        let service = dependency(\.dependencyService)
        XCTAssertEqual(service.text(), "MyService")
    }

    func testDependencyHonorsRegistrations() {
        Container.shared.dependencyService.register { MockService() }
        let service = dependency(\.dependencyService)
        XCTAssertEqual(service.text(), "MockService")
    }

    func testDependencyHonorsScope() {
        let service1 = dependency(\.dependencyCachedService)
        let service2 = dependency(\.dependencyCachedService)
        XCTAssertEqual(service1.id, service2.id)
        let service3 = dependency(\.dependencyService)
        let service4 = dependency(\.dependencyService)
        XCTAssertNotEqual(service3.id, service4.id)
    }

    // MARK: dependency(_:) on custom shared container

    func testDependencyResolvesFromCustomContainer() {
        let service = dependency(\DependencyTestContainer.customService)
        XCTAssertEqual(service.text(), "MockService32")
    }

    func testDependencyOnCustomContainerIsIndependentOfDefaultContainer() {
        DependencyTestContainer.shared.customService.register { MockService() }
        XCTAssertEqual(dependency(\DependencyTestContainer.customService).text(), "MockService")
        // default container unaffected
        XCTAssertEqual(dependency(\.dependencyService).text(), "MyService")
    }

    // MARK: dependency(_:parameter:)

    func testDependencyWithParameterFromSharedContainer() {
        let service = dependency(\.dependencyParameterService, parameter: 42)
        XCTAssertEqual(service.value, 42)
        let other = dependency(\.dependencyParameterService, parameter: 7)
        XCTAssertEqual(other.value, 7)
    }

    func testDependencyWithParameterHonorsRegistrations() {
        Container.shared.dependencyParameterService.register { ParameterService(value: $0 * 2) }
        let service = dependency(\.dependencyParameterService, parameter: 21)
        XCTAssertEqual(service.value, 42)
    }

    func testDependencyWithParameterFromCustomContainer() {
        let service = dependency(\DependencyTestContainer.customParameterService, parameter: 99)
        XCTAssertEqual(service.value, 99)
    }

    // MARK: Container swapping

    func testDependencyUsesTaskLocalContainer() {
        let container = Container()
        container.dependencyService.register { MockService() }
        Container.$shared.withValue(container) {
            XCTAssertEqual(dependency(\.dependencyService).text(), "MockService")
        }
        XCTAssertEqual(dependency(\.dependencyService).text(), "MyService")
    }

    // MARK: deprecated resolve(_:)

    @available(*, deprecated)
    func testDeprecatedResolveFunctions() {
        XCTAssertEqual(resolve(\.dependencyService).text(), "MyService")
        XCTAssertEqual(resolve(\DependencyTestContainer.customService).text(), "MockService32")
        Container.shared.dependencyService.register { MockService() }
        XCTAssertEqual(resolve(\.dependencyService).text(), "MockService")
    }

}

// MARK: Test fixtures

private final class DependencyTestContainer: SharedContainer {
    @TaskLocal static var shared = DependencyTestContainer()
    let manager = ContainerManager()

    var customService: Factory<MyServiceType> {
        self { MockServiceN(32) }
    }
    var customParameterService: ParameterFactory<Int, ParameterService> {
        self { ParameterService(value: $0) }
    }
}

extension Container {
    fileprivate var dependencyService: Factory<MyServiceType> {
        self { MyService() }
    }
    fileprivate var dependencyCachedService: Factory<MyServiceType> {
        self { MyService() }.cached
    }
    fileprivate var dependencyParameterService: ParameterFactory<Int, ParameterService> {
        self { ParameterService(value: $0) }
    }
}
