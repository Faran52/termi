extension MainActor {
    /// `assumeIsolated` for nonisolated AppKit overrides whose self or result is not Sendable.
    ///
    /// Cocoa scripting calls `performDefaultImplementation()` and `objectSpecifier` on the main
    /// thread, but `NSScriptCommand` is explicitly non-Sendable and `assumeIsolated` only returns
    /// Sendable values, so neither the command nor an `NSScriptObjectSpecifier` can cross it.
    /// This traps off the main actor, like `assumeIsolated`, and then runs `operation` in place.
    static func assumeIsolatedNonSendable<T>(_ operation: @MainActor () -> T) -> T {
        MainActor.preconditionIsolated()
        // Same technique as the standard library's assumeIsolated: the isolation was just
        // checked, so call the closure through its nonisolated representation.
        return withoutActuallyEscaping(operation) { operation in
            unsafeBitCast(operation, to: (() -> T).self)()
        }
    }

    /// Like `assumeIsolatedNonSendable(_:)`, but hands a non-Sendable value (usually `self` of an
    /// `NSScriptCommand`) to `operation` instead of letting it capture the value, which would
    /// count as sending it to the main actor.
    static func assumeIsolatedNonSendable<Value, T>(
        _ value: Value,
        _ operation: @MainActor (Value) -> T
    ) -> T {
        MainActor.preconditionIsolated()
        return withoutActuallyEscaping(operation) { operation in
            unsafeBitCast(operation, to: ((Value) -> T).self)(value)
        }
    }
}
