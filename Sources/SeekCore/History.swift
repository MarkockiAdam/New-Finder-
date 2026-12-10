/// Back and forward, like a web browser.
public struct History<Place: Equatable & Sendable>: Sendable {
    public private(set) var back: [Place] = []
    public private(set) var forward: [Place] = []

    public init() {}

    public var canGoBack: Bool { !back.isEmpty }
    public var canGoForward: Bool { !forward.isEmpty }

    /// Leaving `current` for somewhere new: it joins "back", and "forward" is forgotten.
    public mutating func leave(_ current: Place) {
        back.append(current)
        forward.removeAll()
    }

    public mutating func goBack(from current: Place) -> Place? {
        guard let place = back.popLast() else { return nil }
        forward.append(current)
        return place
    }

    public mutating func goForward(from current: Place) -> Place? {
        guard let place = forward.popLast() else { return nil }
        back.append(current)
        return place
    }
}
