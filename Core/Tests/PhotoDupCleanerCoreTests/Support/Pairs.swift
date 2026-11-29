/// Every pair of two of the elements, each pair once and in the elements'
/// order: of [a, b, c], (a, b), (a, c) and (b, c).
func pairs<Element>(of elements: [Element]) -> [(Element, Element)] {
  elements.enumerated().flatMap { index, element in
    elements.dropFirst(index + 1).map { (element, $0) }
  }
}
