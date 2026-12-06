/// What went wrong, in words the person who wrote the scene can act on.
public struct LivenError: Error, CustomStringConvertible {
    public let description: String
    public init(_ description: String) { self.description = description }
}
