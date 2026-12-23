// Adapted from FSRSKit (BSD-3-Clause). See NOTICE.

import Foundation

/// A reverse-mode tape local to a single fit. Reuse its capacity across cards.
final class Tape {
    private struct Node {
        let first: Int32
        let second: Int32
        let firstDerivative: Double
        let secondDerivative: Double
    }

    private var nodes: [Node] = []

    fileprivate func record(_ first: Int32, _ dx: Double, _ second: Int32, _ dy: Double) -> Int32 {
        nodes.append(Node(first: first, second: second, firstDerivative: dx, secondDerivative: dy))
        return Int32(nodes.count - 1)
    }

    func parameters(_ values: [Double]) -> [Tracked] {
        nodes.removeAll(keepingCapacity: true)
        return values.map { Tracked(value: $0, index: record(-1, 0, -1, 0), tape: self) }
    }

    func backward(from output: Tracked, into gradient: inout [Double]) {
        guard output.index >= 0 else { return }
        var adjoints = Array(repeating: 0.0, count: nodes.count)
        adjoints[Int(output.index)] = 1
        // The parameters are the first nodes, and have nothing to pass back to.
        for index in stride(from: Int(output.index), through: gradient.count, by: -1) {
            let adjoint = adjoints[index]
            guard adjoint != 0 else { continue }
            let node = nodes[index]
            if node.first >= 0 { adjoints[Int(node.first)] += adjoint * node.firstDerivative }
            if node.second >= 0 { adjoints[Int(node.second)] += adjoint * node.secondDerivative }
        }
        for index in gradient.indices {
            gradient[index] += adjoints[index]
        }
    }
}

/// A number recorded on a ``Tape``, or a constant if it has none.
struct Tracked: ModelNumber {
    var value: Double
    /// Its node on the tape, or -1 for a constant.
    var index: Int32
    /// The tape's nodes. The tape outlives every number recorded on it.
    var tape: Tape?

    init(_ constant: Double) {
        value = constant
        index = -1
        tape = nil
    }

    init(value: Double, index: Int32, tape: Tape?) {
        self.value = value
        self.index = index
        self.tape = tape
    }

    /// The result of an operation on one number, with its derivative.
    @inline(__always)
    private func unary(_ value: Double, _ derivative: Double) -> Tracked {
        guard let tape else { return Tracked(value) }
        return Tracked(value: value, index: tape.record(index, derivative, -1, 0), tape: tape)
    }

    /// The result of an operation on two numbers, with its derivative by each.
    @inline(__always)
    private static func binary(_ lhs: Tracked, _ rhs: Tracked, _ value: Double, _ lhsDerivative: Double, _ rhsDerivative: Double) -> Tracked {
        guard let tape = lhs.tape ?? rhs.tape else { return Tracked(value) }
        return Tracked(value: value, index: tape.record(lhs.index, lhsDerivative, rhs.index, rhsDerivative), tape: tape)
    }

    static func + (lhs: Tracked, rhs: Tracked) -> Tracked {
        binary(lhs, rhs, lhs.value + rhs.value, 1, 1)
    }

    static func - (lhs: Tracked, rhs: Tracked) -> Tracked {
        binary(lhs, rhs, lhs.value - rhs.value, 1, -1)
    }

    static func * (lhs: Tracked, rhs: Tracked) -> Tracked {
        binary(lhs, rhs, lhs.value * rhs.value, rhs.value, lhs.value)
    }

    static func / (lhs: Tracked, rhs: Tracked) -> Tracked {
        let quotient = lhs.value / rhs.value
        return binary(lhs, rhs, quotient, 1 / rhs.value, -quotient / rhs.value)
    }

    static func + (lhs: Tracked, rhs: Double) -> Tracked {
        lhs.unary(lhs.value + rhs, 1)
    }

    static func * (lhs: Tracked, rhs: Double) -> Tracked {
        lhs.unary(lhs.value * rhs, rhs)
    }

    static prefix func - (operand: Tracked) -> Tracked {
        operand.unary(-operand.value, -1)
    }

    func exp() -> Tracked {
        let result = Foundation.exp(value)
        return unary(result, result)
    }

    func log() -> Tracked {
        unary(Foundation.log(value), 1 / value)
    }

    func pow(_ exponent: Tracked) -> Tracked {
        let logBase = Foundation.log(value)
        let result = Foundation.exp(exponent.value * logBase)
        return Self.binary(self, exponent, result, exponent.value * result / value, result * logBase)
    }

    func clamped(to range: ClosedRange<Double>) -> Tracked {
        if value < range.lowerBound { return Tracked(range.lowerBound) }
        if value > range.upperBound { return Tracked(range.upperBound) }
        return self
    }

    func clamped(atLeast lowerBound: Double) -> Tracked {
        value < lowerBound ? Tracked(lowerBound) : self
    }

    func clamped(atMost upperBound: Double) -> Tracked {
        value > upperBound ? Tracked(upperBound) : self
    }
}
