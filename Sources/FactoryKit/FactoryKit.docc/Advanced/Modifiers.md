# Factory Modifiers

Considerations when defining and redefining a Factory's behavior.

## Overview

When Factory was redesigned for Factory 2.0 the decision was made to provide many of Factory's configuration options using a modifier syntax similar to that of SwiftUI.

Modifiers make it easy to define a Factory's options in the Factory registration...

```swift
extension Container {
    public func myService: Factory<MyServiceType>() {
        self { MyService() }
            .singleton
            .onTest { MockAnalyticsEngine() }
    }
}
```
Or after the fact, when the application runs...

```swift
extension Container: AutoRegistering {
    public func autoRegister() {
        #if DEBUG
        myService
            .onArg("mock0") { EmptyService() }
            .onArg("mock1") { MockServiceN(1) }
            .onArg("error") { MockError(404) }
        #endif
    }
}
```
Or even under direct program control...
```swift
func logout() {
    ...
    Container.shared.userProviding.register { nil }
    ...
}
```
All modify a given Factory's resolution behavior from the time they're applied and going forward into the future.

Any instances already resolved stay resolved, with no changes.

## Modifiers

Factory provides quite a few modifiers for your use, but they basically break down into a few different categories:

* Scopes: Defines just how long a particular dependency persists.
* Registrations: Updating or changing the dependency to be provided.
* Contexts: Defines Factory overrides that should occur when the app is running is a specific context.
* Decorators: Defines code to be run whenever a dependency is resolved.
* Resets: Resetting a Factory's registrations or scope cache.

Plus a few more, but that covers most of them. Scopes, Registrations, Resolutions and Context modifiers are covered in their own respective sections, but a few special case modifiers are covered here.

Before we do so, however, let's cover how they're used and evaluated.

## Resolving a Factory

As mentioned in <doc:GettingStarted>, there are many ways to resolve a Factory. Here's a simple example that resolves the `myService` Factory we defined above.
```swift
let myService = Container.shared.myService()
```
This code asks `Container.shared.myService` for a Factory, and then asks the Factory to resolve itself using its `callAsFunction` resolution shortcut.

But consider the original definition.
```swift
extension Container {
    public func myService: Factory<MyServiceType>() {
        self { MyService() }
            .singleton
            .onTest { MockAnalyticsEngine() }
    }
}
```
The `myService` variable is a computed function. 

When it's 'called, the `self { MyService() }` code asks the parent container to build a Factory with the passed closure. That Factory is modified with a scope option, and then again with an `onTest` context modifier.

That fully configure Factory is what's returned to the caller, either to be modified further, or resolved as we've done here.

That may seem like a lot of overhead, but it actually isn't. As we've mentioned elsewhere, Factory's are like SwiftUI Views. Its structs and modifiers are lightweight and transitory value types, created when needed and then immediately discarded once their purpose has been served.

There are, however, several things we need to consider.

## The Factory Wins

Let's say, for example, that we run the following code to change the factory context during a unit test.
```swift
Container.shared.myService.onTest { NullAnalyticsEngine() }
```
And then a bit further down we resolve our service.
```swift
let myService = Container.shared.myService()
```
Now the question is: Do we now have an instance of `NullAnalyticsEngine`, or `MockAnalyticsEngine`?

As may be apparent from the section title, we actually have an instance of `MockAnalyticsEngine`. But why? Didn't we just change it?

We did. But there are a couple of things going on here. 

First is that we told Factory to cache the instance in the singleton scope. So it's entirely possible that we could be seeing the cached value.

Second is that when we resolved `myService` we called `Container.shared.myService` again, which built a new Factory, which defined a scope, **and which once more defined `onTest`**.

And so Factory went with its most recent definition.

## SwiftUI
Similar behavior can be seen in SwiftUI itself.
```swift
struct innerView: View {
    var body: some View {
        Text("Hello")
            .foregroundColor(.red)
    }
}
struct outerView: View {
    var body: some View {
        innerView()
            .foregroundColor(.green)
    }
}
```
Here the color of the "Hello" text is red, despite our attempt to override it. The innermost bound property wins.

So what can we do?

## External Setup

One solution is to be careful what we put inside our factory definition.

```swift
extension Container {
    public func myService: Factory<MyServiceType>() {
        self { MyService() }
            .singleton
    }
}
```
And then we add anything we might want to change later as an externally defined option.

```swift
extension Container: AutoRegistering {
    public func autoRegister() {
        #if DEBUG
        myService
            .onTest { MockAnalyticsEngine() }
        #endif
    }
}
```
## Reset

Keep in mind that if  we want to change a Factory's context but that Factory defines a scope, then we're also going to need to manually clear the scope cache for that object. So given.
```swift
public func myService: Factory<MyServiceType>() {
    self { MyService() }
        .singleton
        .onTest { MockAnalyticsEngine() }
}
```
We'd probably want to add a reset modifier to our test code.
```swift
Container.shared.myService
    .onTest { NullAnalyticsEngine() }
    .reset(.scope)
```
> Warning: With `reset` make sure you specify that you only want to clear the scope. Calling `reset` without a parameter clears everything, including contexts like the one you just set! 

## Chaining

Another solution that might work in some circumstances is chaining.

```swift
let myService = Container.shared.myService
    .onTest { NullAnalyticsEngine() }
    .()
```
This way the internal definitions are applied, then onTest is updated, and then we immediately resolve the service using the latest definition.

Or we can use a new modifier added to Factory 2.1.

## Once

The `once` modifier basically tells the system that anything that occurs before it should only be done **once**
```swift
extension Container {
    public func myService: Factory<MyServiceType>() {
        self { MyService() }
            .singleton
            .onTest { MockAnalyticsEngine() }
            .once()
    }
}
```
So when we do:
```swift
Container.shared.myService.onTest { NullAnalyticsEngine() }
```
Our Factory is constructed, the singleton is applied, the internal onTest is applied, and then the new onTest is applied.

And then later, when we resolve our service.
```swift
let myService = Container.shared.myService()
```
Our Factory is constructed, but the internal singleton modifier has already occurred once, so it's ignored, keeping the current value. Similarly, the internal onTest has already occurred once, so it too is ignored, again maintaining the current value.

Which means that we get our `NullAnalyticsEngine`, just like we wanted.

Once is a useful tool to have around, but in reality it's probably best simply to be careful in regard to what goes into our basic Factory definition. 

Contexts, in particular, should probably be defined in the Container's autoRegister function.

## Decorators

The `decorator` modifier hands a Factory's dependency to a closure each time it's resolved, so you can examine it or finish configuring it.

```swift
extension Container {
    public var parentChildService: Factory<ParentChildService> {
        self { ParentChildService() }
            .cached
            .decorator { $0.child.parent = $0 }
    }
}
```
There's also a version that tells you whether the instance is new.

```swift
extension Container {
    public var parentChildService: Factory<ParentChildService> {
        self { ParentChildService() }
        .cached
        .decorator { (instance, instantiated) in
            if instantiated {
                logger.logNewInstance(instance)
            }
        }
    }
}
```
The second parameter is `true` for an instance that was just created and `false` for one returned from a scope's cache.

Which brings up the first thing to know. The decorator is called on *every* resolution, cached or not. If you only want to configure an instance once, check `instantiated`, or put the setup in the Factory's closure instead.

A few other details.

A container can have a decorator of its own, and the two work together. Factory calls the Factory's decorator first and then the container's, so the container sees the instance after the Factory's decorator has had its turn. See <doc:Containers>.

A Factory holds only one decorator. Adding a second replaces the first.

The decorator runs after resolution has finished, so it's free to resolve other dependencies if it needs to.

And, as with every other modifier, the Factory wins. If the Factory definition adds a decorator, then a decorator you add from the outside is replaced the next time the Factory is built. Either leave the decorator out of the definition and add it in `autoRegister`, or follow the definition with `.once()` as described above. A Factory whose definition has no decorator doesn't have this problem, since nothing is there to overwrite yours.

## Time to Live

The `timeToLive` modifier gives a Factory's scope an expiration period.

```swift
extension Container {
    public var authenticatedUser: Factory<AuthenticatedUser> {
        self { AuthenticatedUser() }
            .cached
            .timeToLive(60 * 20) // 20 minutes
    }
}
```
Once the period has passed, the next request for that dependency discards the cached instance, builds a new one, and caches that instead.

A few things worth knowing, since `timeToLive` is a modifier like any other.

It only matters on a scope that caches. A Factory that's `unique` never stores anything, so there's nothing to expire.

Nothing is watching the clock. Expiration is checked when the Factory is resolved, so an expired instance stays in the cache, and stays alive, until the next resolution replaces it.

Every cached hit restarts the clock. A dependency that's requested more often than its time to live never expires.

And like every other modifier, the Factory wins. If the Factory definition says `.timeToLive(60 * 20)`, then a test that calls `Container.shared.authenticatedUser.timeToLive(1)` is overwritten the next time the Factory is built. Either leave `timeToLive` out of the definition and set it in `autoRegister`, or follow it with `.once()` as described above.

See <doc:Scopes> for more on scopes and expiration.
