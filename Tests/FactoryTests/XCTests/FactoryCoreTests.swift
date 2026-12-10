import XCTest
@testable import FactoryKit

#if canImport(SwiftUI)
import SwiftUI
#endif

final class FactoryCoreTests: XCTestCase {

    override func setUp() {
        Container.shared.reset()
        CustomContainer.shared.reset()
        CustomContainer.shared.count = 0
    }

    func testBasicResolution() throws {
        let service1 = Container.shared.myServiceType()
        XCTAssertTrue(service1.text() == "MyService")
        let service2 = Container.shared.mockService()
        XCTAssertTrue(service2.text() == "MockService")
    }

    func testGlobalResolutionFunctions() throws {
        let service1 = dependency(\.myServiceType)
        XCTAssertEqual(service1.text(), "MyService")
        let service2 = dependency(\CustomContainer.test)
        XCTAssertEqual(service2.text(), "MockService32")
    }

    func testBasicResolutionOverride() throws {
        let service1 = Container.shared.myServiceType()
        XCTAssertTrue(service1.text() == "MyService")
        Container.shared.myServiceType.register(factory: { MockService() })
        let service2 = Container.shared.myServiceType()
        XCTAssertTrue(service2.text() == "MockService")
    }

    func testBasicResolutionOverrideReset() throws {
        Container.shared.myServiceType.register { MockService() }
        let service1 = Container.shared.myServiceType()
        XCTAssertTrue(service1.text() == "MockService")
        Container.shared.myServiceType.reset()
        let service2 = Container.shared.myServiceType()
        XCTAssertTrue(service2.text() == "MyService")
    }

    func testOptionalResolution() throws {
        let service1: MyServiceType? = Container.shared.optionalService()
        XCTAssertTrue(service1?.text() == "MyService")
        Container.shared.optionalService.register { nil }
        let service2: MyServiceType? = Container.shared.optionalService()
        XCTAssertNil(service2)
        Container.shared.optionalService.register { MockService() }
        let service3: MyServiceType? = Container.shared.optionalService()
        XCTAssertTrue(service3?.text() == "MockService")
    }

    func testExplicitlyUnrwappedOptionalResolution() throws {
        Container.shared.optionalService.register { MyService() }
        let service1: MyServiceType = Container.shared.optionalService()!
        XCTAssertTrue(service1.text() == "MyService")
    }

    func testPromisedRegistrationAndOptionalResolution() throws {
        let service1: MyServiceType? = Container.shared.promisedService()
        XCTAssertTrue(service1?.text() == nil)
        Container.shared.promisedService.register { MyService() }
        let service2: MyServiceType? = Container.shared.promisedService()
        XCTAssertEqual(service2?.text(), "MyService")
    }

    func testPromisedParameterRegistrationAndOptionalResolution() throws {
        let service1: ParameterService? = Container.shared.promisedParameterService(23)
        XCTAssertTrue(service1?.text() == nil)
        Container.shared.promisedParameterService.register { ParameterService(value: $0) }
        let service2: ParameterService? = Container.shared.promisedParameterService(23)
        XCTAssertEqual(service2?.text(), "ParameterService23")
   }

    func testUnsugaredResolution() throws {
        let service1 = Container.shared.myServiceType.resolve()
        XCTAssertEqual(service1.text(), "MyService")
        let service2 = Container.shared.parameterService.resolve(23)
        XCTAssertEqual(service2.text(), "ParameterService23")
    }

    func testResetOptions() {
        func registerAndResolve() {
            // Sneak in code coverage on with as well
            Container.shared {
                $0.cachedService.register {
                    MyService()
                }
            }
            let _ = Container.shared.cachedService()
        }

        XCTAssertTrue(Container.shared.manager.isEmpty(.registration))
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope))

        registerAndResolve()

        Container.shared.cachedService.reset(.none)

        XCTAssertFalse(Container.shared.manager.isEmpty(.registration))
        XCTAssertFalse(Container.shared.manager.isEmpty(.scope))

        Container.shared.cachedService.reset(.all)

        XCTAssertTrue(Container.shared.manager.isEmpty(.registration))
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope))

        registerAndResolve()

        Container.shared.manager.reset(options: .none)

        XCTAssertFalse(Container.shared.manager.isEmpty(.registration))
        XCTAssertFalse(Container.shared.manager.isEmpty(.scope))

        Container.shared.cachedService.reset(.registration)

        XCTAssertTrue(Container.shared.manager.isEmpty(.registration))
        XCTAssertFalse(Container.shared.manager.isEmpty(.scope))

        registerAndResolve()

        Container.shared.cachedService.reset(.scope)

        XCTAssertFalse(Container.shared.manager.isEmpty(.registration))
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope))

        Container.shared.manager.reset(options: .registration)

        XCTAssertTrue(Container.shared.manager.isEmpty(.registration))
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope))

        registerAndResolve()

        Container.shared.manager.reset(options: .scope)

        XCTAssertFalse(Container.shared.manager.isEmpty(.registration))
        XCTAssertTrue(Container.shared.manager.isEmpty(.scope))

    }

    func testResetContextAndRegistrationWithoutOptions() {
        // factories that have never been configured have no options to clear
        Container.shared.myServiceType.reset(.context)
        Container.shared.mockService.reset(.registration)
        XCTAssertEqual(Container.shared.myServiceType().text(), "MyService")
        XCTAssertEqual(Container.shared.mockService().text(), "MockService")
    }

    func testFactoryDecorators() {
        XCTAssertEqual(CustomContainer.shared.count, 0)
        let _ = CustomContainer.shared.decorated()
        XCTAssertEqual(CustomContainer.shared.count, 2)
        let _ = CustomContainer.shared.decorated()
        XCTAssertEqual(CustomContainer.shared.count, 3)
        let _ = CustomContainer.shared.decorated()
        XCTAssertEqual(CustomContainer.shared.count, 4)
    }

    func testFactoryDecoratorsNew() {
        XCTAssertEqual(CustomContainer.shared.count, 0)
        let _ = CustomContainer.shared.decoratedNew()
        XCTAssertEqual(CustomContainer.shared.count, 2)
        let _ = CustomContainer.shared.decoratedNew()
        XCTAssertEqual(CustomContainer.shared.count, 2)
        let _ = CustomContainer.shared.decoratedNew()
        XCTAssertEqual(CustomContainer.shared.count, 2)
    }

    func testFactoryOnce() {
        XCTAssertEqual(CustomContainer.shared.count, 0)
        let service1 = CustomContainer.shared.once()
        XCTAssertEqual(CustomContainer.shared.count, 2)
        let service2 = CustomContainer.shared.once()
        XCTAssertEqual(CustomContainer.shared.count, 3)
        XCTAssertEqual(service1.id, service2.id)
        CustomContainer.shared.once
            .scope(.unique)
            .decorator { _ in }
        let service3 = CustomContainer.shared.once()
        XCTAssertEqual(CustomContainer.shared.count, 3)
        let service4 = CustomContainer.shared.once()
        XCTAssertEqual(CustomContainer.shared.count, 3)
        XCTAssertNotEqual(service3.id, service4.id)
    }

    func testFactoryOnceOnTest() {
        print("Test testFactoryOnceOnTest running in \(ProcessInfo.processInfo.processName)")
        guard FactoryContext.current.isTest else {
            print("This test can only run in a known test environment")
            return
        }
        let service1 = CustomContainer.shared.onceOnTest()
        XCTAssertEqual(service1.value, 1)
        CustomContainer.shared.onceOnTest.onTest {
            MockServiceN(2)
        }
        let service2 = CustomContainer.shared.onceOnTest()
        XCTAssertEqual(service2.value, 2)
    }

    @MainActor
    func testCircularDependencyFailure() {
        Container.shared.manager.trace = true
        let message = "FACTORY: Circular dependency on Container.recursiveA"
        expectFatalError(expectedMessage: message) {
            let _ = Container.shared.recursiveA()
        }
        Container.shared.manager.trace = false
    }

    @MainActor
    func testCrossContainerCircularDependencyFalsePositive() {
        Container.shared.manager.trace = true
        let service: MyServiceType = CustomContainer.shared.crossServiceType()
        XCTAssertNotNil(service)
        Container.shared.manager.trace = false
    }

    @MainActor
    func testCircularDependencyToggle() {
        Container.shared.manager.circularDependencyTesting.toggle()
        var valid: Bool = false
        let _ = Container.shared.myServiceType.register {
            valid = globalCircularDependencyTesting == false && globalCircularDependencyKeys.isEmpty
            return MyService()
        }
        let _ = Container.shared.myServiceType()
        XCTAssert(valid)
        Container.shared.manager.circularDependencyTesting.toggle()
    }

    @MainActor
    func testStrictPromise() {
        // Expect non fatal error when strict and NOT in debug mode
        Container.shared.manager.promiseTriggersError = false
        expectNonFatalError {
            let _ = Container.shared.strictPromisedService()
        }
        // Expect fatal error when strict and in debug mode
        Container.shared.manager.promiseTriggersError = true
        expectFatalError(expectedMessage: "MyServiceType was not registered") {
            let _ = Container.shared.strictPromisedService()
        }
    }

    @MainActor
    func testStrictParameterPromise() {
        // Expect non fatal error when strict and NOT in debug mode
        Container.shared.manager.promiseTriggersError = false
        expectNonFatalError {
            let _ = Container.shared.strictPromisedParameterService(23)
        }
        // Expect fatal error when strict and in debug mode
        Container.shared.manager.promiseTriggersError = true
        expectFatalError(expectedMessage: "ParameterService was not registered") {
            let _ = Container.shared.strictPromisedParameterService(23)
        }
    }

    func testTrace() {
        var log: [String] = []
        // Temporarily enable
        Container.shared.manager.graphScopeEnabled = true
        Container.shared.manager.logger = {
            log.append($0)
            print($0)
        }
        Container.shared.manager.trace.toggle()
        Container.shared.consumer.onDebug {
            ProtocolConsumer()
        }
        let _ = Container.shared.consumer()
        XCTAssertNotNil(Container.shared.manager.logger)
        XCTAssertEqual(log.count, 5)
        if log.count == 5 {
            XCTAssert(log[0].contains("0:")) // level 0
            XCTAssert(log[0].contains("O:")) // onDebug
            XCTAssert(log[0].contains("consumer"))
            XCTAssert(log[1].contains("1:")) // level 1
            XCTAssert(log[1].contains("F:")) // Factory
            XCTAssert(log[1].contains("idProvider"))
            XCTAssert(log[2].contains("2:")) // level 2
            XCTAssert(log[2].contains("F:")) // Factory
            XCTAssert(log[2].contains("commonProvider"))
            XCTAssert(log[3].contains("1:")) // level 1
            XCTAssert(log[3].contains("F:")) // Factory
            XCTAssert(log[3].contains("valueProvider"))
            XCTAssert(log[4].contains("2:")) // level 2
            XCTAssert(log[4].contains("C:")) // graph
            XCTAssert(log[4].contains("commonProvider"))
        }
        let _ = Container.shared.consumer()
        XCTAssertEqual(log.count, 6)
        if log.count == 6 {
            XCTAssert(log[5].contains("0:")) // level 0
            XCTAssert(log[5].contains("C:")) // cached
            XCTAssert(log[5].contains("consumer"))
        }
        Container.shared.manager.trace.toggle()
        Container.shared.manager.logger = {
            print($0)
        }
        // Reset
        Container.shared.manager.graphScopeEnabled = false
    }

    func testDefaultRegistrationWarning() {
        let saved = FactoryContext.current
        let savedLogger = Container.shared.manager.logger
        defer {
            FactoryContext.current = saved
            Container.shared.manager.logger = savedLogger
        }
        var log: [String] = []
        Container.shared.manager.logger = { log.append($0) }

        // default registration in a warned context logs once per enabled context
        FactoryContext.current.isPreview = false
        FactoryContext.current.isTest = true
        _ = Container.shared.warningService()
        XCTAssertEqual(log.count, 1)
        XCTAssertTrue(log.first?.contains("Default registration warning") == true)
        XCTAssertTrue(log.first?.contains("warningService") == true)
        XCTAssertTrue(log.first?.contains("MyServiceType") == true)

        // multiple enabled contexts log multiple warnings
        log.removeAll()
        FactoryContext.current.isPreview = true
        _ = Container.shared.warningService()
        XCTAssertEqual(log.count, 2)

        // context not enabled, no warning
        log.removeAll()
        FactoryContext.current.isPreview = false
        FactoryContext.current.isTest = false
        _ = Container.shared.warningService()
        XCTAssertTrue(log.isEmpty)
    }

    func testDefaultRegistrationWarningNotIssuedWhenOverridden() {
        let saved = FactoryContext.current
        let savedLogger = Container.shared.manager.logger
        defer {
            FactoryContext.current = saved
            Container.shared.manager.logger = savedLogger
        }
        var log: [String] = []
        Container.shared.manager.logger = { log.append($0) }
        FactoryContext.current.isPreview = false
        FactoryContext.current.isTest = true

        // explicit registration
        Container.shared.warningService.register { MockService() }
        XCTAssertEqual(Container.shared.warningService().text(), "MockService")
        XCTAssertTrue(log.isEmpty)

        // context registration
        Container.shared.warningService.reset()
        Container.shared.warningService.onTest { MockService() }
        XCTAssertEqual(Container.shared.warningService().text(), "MockService")
        XCTAssertTrue(log.isEmpty)

        // reset restores default behavior and the warning
        Container.shared.warningService.reset()
        XCTAssertEqual(Container.shared.warningService().text(), "MyService")
        XCTAssertEqual(log.count, 1)
    }

    func testDefaultRegistrationWithoutWarningModifier() {
        let saved = FactoryContext.current
        let savedLogger = Container.shared.manager.logger
        defer {
            FactoryContext.current = saved
            Container.shared.manager.logger = savedLogger
        }
        var log: [String] = []
        Container.shared.manager.logger = { log.append($0) }
        FactoryContext.current.isTest = true
        _ = Container.shared.myServiceType()
        XCTAssertTrue(log.isEmpty)
        // coverage only
        globalLogger = nil
        XCTAssertNotNil(Container.shared.manager.logger)
    }

#if canImport(SwiftUI)
    func testCallAsFunctionRegistration() {
        XCTAssertEqual(Container.shared.myServiceType().text(), "MyService")
        let view = Container.shared.myServiceType { MockService() }
        XCTAssertTrue(type(of: view) == EmptyView.self)
        XCTAssertEqual(Container.shared.myServiceType().text(), "MockService")
    }

    func testParameterCallAsFunctionRegistration() {
        XCTAssertEqual(Container.shared.parameterService(1).value, 1)
        let view = Container.shared.parameterService { ParameterService(value: $0 * 2) }
        XCTAssertTrue(type(of: view) == EmptyView.self)
        XCTAssertEqual(Container.shared.parameterService(21).value, 42)
    }

    func testPreviewFunction() throws {
        let service1 = Container.shared.myServiceType()
        XCTAssertTrue(service1.text() == "MyService")

        Container.shared.myServiceType.preview { MockService() }

        let service2 = Container.shared.myServiceType()
        XCTAssertTrue(service2.text() == "MockService")
    }
#endif

}

extension Container {
    fileprivate var warningService: Factory<MyServiceType> {
        self { MyService() }
            .defaultRegistrationWarning(in: .preview, .test)
    }
}
