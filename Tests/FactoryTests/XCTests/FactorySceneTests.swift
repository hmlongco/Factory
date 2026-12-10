#if canImport(SwiftUI)
import XCTest
import Combine
import Observation
import SwiftUI
#if canImport(AppKit)
import AppKit
#endif

@testable import FactoryKit

// MARK: - Fixtures

@MainActor
private final class SceneObjectModel: ObservableObject {
    @Published var name: String
    init(name: String) { self.name = name }
}

@available(iOS 17, macOS 14, tvOS 17, watchOS 10, *)
@MainActor @Observable
private final class SceneObservableModel {
    var name: String
    init(name: String) { self.name = name }
}

private final class SceneTestContainer: SharedContainer {
    @TaskLocal static var shared = SceneTestContainer()
    let manager = ContainerManager()

    var sceneTestName: Factory<String> { self { "shared" } }

    @MainActor var objectModel: Factory<SceneObjectModel> {
        self { SceneObjectModel(name: self.sceneTestName()) }.cached
    }

    @available(iOS 17, macOS 14, tvOS 17, watchOS 10, *)
    @MainActor var observableModel: Factory<SceneObservableModel> {
        self { SceneObservableModel(name: self.sceneTestName()) }.cached
    }
}

private extension Container {
    var sceneTestName: Factory<String> { self { "default" } }
    @MainActor var sceneTestObjectModel: Factory<SceneObjectModel> {
        self { SceneObjectModel(name: self.sceneTestName()) }.cached
    }
}

// MARK: - Views

@MainActor
private final class Seen {
    var name = ""
    var renders = 0
    func record(_ name: String) {
        self.name = name
        renders += 1
    }
}

private struct ObjectProbe: View {
    let seen: Seen
    @InjectedObject(\SceneTestContainer.objectModel) var model
    var body: some View {
        let _ = seen.record(model.name)
        Text(model.name)
    }
}

private struct ContainerObjectProbe: View {
    let seen: Seen
    @InjectedObject(\.sceneTestObjectModel) var model
    var body: some View {
        let _ = seen.record(model.name)
        Text(model.name)
    }
}

@available(iOS 17, macOS 14, tvOS 17, watchOS 10, *)
private struct ObservableProbe: View {
    let seen: Seen
    @InjectedObservable(\SceneTestContainer.observableModel) var model
    var body: some View {
        let _ = seen.record(model.name)
        Text(model.name)
    }
}

private struct InjectedContainerProbe: View {
    let seen: Seen
    @InjectedContainer(SceneTestContainer.self) var container
    var body: some View {
        let _ = seen.record(container.sceneTestName())
        Text(container.sceneTestName())
    }
}

private struct DefaultInjectedContainerProbe: View {
    let seen: Seen
    @InjectedContainer var container
    var body: some View {
        let _ = seen.record(container.sceneTestName())
        Text(container.sceneTestName())
    }
}

private final class PlainContainerHolder {
    @InjectedContainer(SceneTestContainer.self) var container
}

// Mirrors FactoryDemo's ContentViewModel, which uses the wrapper in a MainActor class.
@MainActor
private final class MainActorContainerHolder {
    @InjectedContainer var container
    @InjectedContainer(SceneTestContainer.self) var custom
}

// MARK: - Tests

@MainActor
final class FactorySceneTests: XCTestCase {

    override func tearDown() {
        super.tearDown()
        SceneTestContainer.shared.manager.reset()
    }

    // MARK: SceneContainers

    func testSceneContainersFallBackToShared() {
        let containers = SceneContainers()
        XCTAssertTrue(containers[SceneTestContainer.self] === SceneTestContainer.shared)
        XCTAssertTrue(containers[Container.self] === Container.shared)
    }

    func testSceneContainersReturnInstalledContainerByType() {
        var containers = SceneContainers()
        let scene = SceneTestContainer()
        containers[SceneTestContainer.self] = scene
        XCTAssertTrue(containers[SceneTestContainer.self] === scene)
        XCTAssertTrue(containers[Container.self] === Container.shared)
    }

    func testSceneContainersEquality() {
        let scene = SceneTestContainer()
        var a = SceneContainers()
        var b = SceneContainers()
        XCTAssertEqual(a, b)
        a[SceneTestContainer.self] = scene
        XCTAssertNotEqual(a, b)
        b[SceneTestContainer.self] = scene
        XCTAssertEqual(a, b)
        b[SceneTestContainer.self] = SceneTestContainer()
        XCTAssertNotEqual(a, b)
    }

    func testContainerEnvironmentValueRoundTrips() {
        var environment = EnvironmentValues()
        XCTAssertTrue(environment.container === Container.shared)
        let scene = Container()
        environment.container = scene
        XCTAssertTrue(environment.container === scene)
        XCTAssertTrue(environment.sceneContainers[Container.self] === scene)
    }

    // MARK: SceneContainerModifier

    func testSceneContainerModifierModifiedContainers() {
        // Outside a view @Environment yields its default, so the modifier acts on the shared container.
        var received: SceneTestContainer?
        let modifier = SceneContainerModifier<SceneTestContainer> { received = $0 }
        let containers = modifier.modifiedContainers()
        XCTAssertTrue(received === SceneTestContainer.shared)
        XCTAssertTrue(containers[SceneTestContainer.self] === SceneTestContainer.shared)
    }

    func testSceneContainerModifierRegistersOnContainer() {
        let modifier = SceneContainerModifier<SceneTestContainer> { $0.sceneTestName.register { "modified" } }
        _ = modifier.modifiedContainers()
        XCTAssertEqual(SceneTestContainer.shared.sceneTestName(), "modified")
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    func testSceneContainerModifierBody() {
        // ViewModifier.body can't be called directly (its Content can't be constructed), so render a view to evaluate it.
        var called = false
        let modifier = SceneContainerModifier<SceneTestContainer> { _ in called = true }
        let renderer = ImageRenderer(content: Text("Body").modifier(modifier))
        _ = renderer.cgImage
        XCTAssertTrue(called)
    }

    // MARK: InjectedContainer

    func testInjectedContainerInClassResolvesSharedContainer() {
        let holder = PlainContainerHolder()
        XCTAssertTrue(holder.container === SceneTestContainer.shared)
    }

    func testInjectedContainerInMainActorClassResolvesSharedContainers() {
        let holder = MainActorContainerHolder()
        XCTAssertTrue(holder.container === Container.shared)
        XCTAssertTrue(holder.custom === SceneTestContainer.shared)
    }

    func testInjectedContainerResetActsOnResolvedContainer() {
        var wrapper = InjectedContainer(SceneTestContainer.self)
        SceneTestContainer.shared.sceneTestName.register { "registered" }
        XCTAssertEqual(wrapper.wrappedValue.sceneTestName(), "registered")
        wrapper.reset(options: .registration)
        XCTAssertEqual(wrapper.wrappedValue.sceneTestName(), "shared")
    }

    #if canImport(AppKit)

    // MARK: InjectedObject

    func testInjectedObjectCustomContainerFallsBackToShared() {
        let seen = Seen()
        let window = host(ObjectProbe(seen: seen))
        spin()
        XCTAssertEqual(seen.name, "shared")
        _ = window
    }

    func testInjectedObjectResolvesInstalledCustomContainer() {
        let scene = SceneTestContainer()
        scene.sceneTestName.register { "scene" }
        let seen = Seen()
        let window = host(ObjectProbe(seen: seen).withContainer(scene))
        spin()
        XCTAssertEqual(seen.name, "scene")
        XCTAssertEqual(SceneTestContainer.shared.sceneTestName(), "shared")
        _ = window
    }

    func testInjectedObjectUpdatesFromInstalledCustomContainer() {
        let scene = SceneTestContainer()
        let seen = Seen()
        let window = host(ObjectProbe(seen: seen).withContainer(scene))
        spin()
        let rendersBefore = seen.renders
        scene.objectModel().name = "mutated"
        spin()
        XCTAssertEqual(seen.name, "mutated")
        XCTAssertGreaterThan(seen.renders, rendersBefore)
        _ = window
    }

    func testInjectedObjectStillResolvesContainerFromEnvironment() {
        let scene = Container()
        scene.sceneTestName.register { "scene-default" }
        let seen = Seen()
        let window = host(ContainerObjectProbe(seen: seen).environment(\.container, scene))
        spin()
        XCTAssertEqual(seen.name, "scene-default")
        _ = window
    }

    // MARK: InjectedObservable

    @available(iOS 17, macOS 14, tvOS 17, watchOS 10, *)
    func testInjectedObservableResolvesInstalledCustomContainer() {
        let scene = SceneTestContainer()
        scene.sceneTestName.register { "scene" }
        let seen = Seen()
        let window = host(ObservableProbe(seen: seen).withContainer(scene))
        spin()
        XCTAssertEqual(seen.name, "scene")
        _ = window
    }

    @available(iOS 17, macOS 14, tvOS 17, watchOS 10, *)
    func testInjectedObservableUpdatesFromInstalledCustomContainer() {
        let scene = SceneTestContainer()
        let seen = Seen()
        let window = host(ObservableProbe(seen: seen).withContainer(scene))
        spin()
        scene.observableModel().name = "mutated"
        spin()
        XCTAssertEqual(seen.name, "mutated")
        _ = window
    }

    // MARK: withContainer

    func testWithContainerClosureRegistersOnInstalledCustomContainer() {
        let scene = SceneTestContainer()
        let seen = Seen()
        let view = ObjectProbe(seen: seen)
            .withContainer(SceneTestContainer.self) { $0.sceneTestName.register { "closure" } }
            .withContainer(scene)
        let window = host(view)
        spin()
        XCTAssertEqual(seen.name, "closure")
        XCTAssertEqual(scene.sceneTestName(), "closure")
        XCTAssertEqual(SceneTestContainer.shared.sceneTestName(), "shared")
        _ = window
    }

    func testWithContainerKeyPathRegistersOnInstalledCustomContainer() {
        let scene = SceneTestContainer()
        let seen = Seen()
        let view = ObjectProbe(seen: seen)
            .withContainer(\SceneTestContainer.sceneTestName) { "keypath" }
            .withContainer(scene)
        let window = host(view)
        spin()
        XCTAssertEqual(seen.name, "keypath")
        XCTAssertEqual(SceneTestContainer.shared.sceneTestName(), "shared")
        _ = window
    }

    func testWithContainerAppliedOutsideRegistersOnShared() {
        let scene = SceneTestContainer()
        let seen = Seen()
        let view = ObjectProbe(seen: seen)
            .withContainer(scene)
            .withContainer(SceneTestContainer.self) { $0.sceneTestName.register { "leaked" } }
        let window = host(view)
        spin()
        XCTAssertEqual(SceneTestContainer.shared.sceneTestName(), "leaked")
        XCTAssertEqual(scene.sceneTestName(), "shared")
        _ = window
    }

    func testWithContainerImplicitKeyPathStillTargetsDefaultContainer() {
        let scene = Container()
        let seen = Seen()
        let view = ContainerObjectProbe(seen: seen)
            .withContainer(\.sceneTestName) { "implicit" }
            .environment(\.container, scene)
        let window = host(view)
        spin()
        XCTAssertEqual(seen.name, "implicit")
        XCTAssertEqual(scene.sceneTestName(), "implicit")
        XCTAssertEqual(Container.shared.sceneTestName(), "default")
        _ = window
    }

    func testWithContainerClosureTargetsDefaultSceneContainer() {
        let scene = Container()
        let seen = Seen()
        let view = ContainerObjectProbe(seen: seen)
            .withContainer { $0.sceneTestName.register { "default-closure" } }
            .environment(\.container, scene)
        let window = host(view)
        spin()
        XCTAssertEqual(seen.name, "default-closure")
        XCTAssertEqual(scene.sceneTestName(), "default-closure")
        XCTAssertEqual(Container.shared.sceneTestName(), "default")
        _ = window
    }

    // MARK: InjectedContainer in views

    func testInjectedContainerInViewResolvesInstalledCustomContainer() {
        let scene = SceneTestContainer()
        scene.sceneTestName.register { "scene" }
        let seen = Seen()
        let window = host(InjectedContainerProbe(seen: seen).withContainer(scene))
        spin()
        XCTAssertEqual(seen.name, "scene")
        _ = window
    }

    func testInjectedContainerInViewFallsBackToShared() {
        let seen = Seen()
        let window = host(InjectedContainerProbe(seen: seen))
        spin()
        XCTAssertEqual(seen.name, "shared")
        _ = window
    }

    func testInjectedContainerInViewResolvesDefaultSceneContainer() {
        let scene = Container()
        scene.sceneTestName.register { "scene-default" }
        let seen = Seen()
        let window = host(DefaultInjectedContainerProbe(seen: seen).environment(\.container, scene))
        spin()
        XCTAssertEqual(seen.name, "scene-default")
        _ = window
    }

    // MARK: Hosting

    private func host<V: View>(_ view: V) -> NSWindow {
        _ = NSApplication.shared
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.contentView = NSHostingView(rootView: view)
        window.orderBack(nil)
        return window
    }

    private func spin() {
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
    }

    #endif

}
#endif
