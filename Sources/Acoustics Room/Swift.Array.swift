extension Swift.Array {
    mutating func merge<Other>(_ others: some Swift.Sequence<Other>, _ change: (inout Element, Other) -> Void) {
        var others = others.makeIterator()
        for place in indices {
            guard let other = others.next() else { return }
            change(&self[place], other)
        }
    }
}
