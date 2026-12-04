///|
test "line wrapper wraps text and reports continuation indents" {
  let wrapper = LineWrapper::with_char_width(fn(_ch) { 9.6 })
  let boundaries = wrapper.wrap_line(
    [LineFragment::Text("aa bbb cccc ddddd eeee")],
    72.0,
    IndentAdjustment::SameIndent,
  )
  assert_eq(boundaries.map(fn(boundary) { boundary.ix }), [7, 12, 18])
  let indented = wrapper.wrap_line(
    [LineFragment::Text("     aaaaaaa")],
    72.0,
    IndentAdjustment::SameIndent,
  )
  assert_eq(indented.map(fn(boundary) { boundary.next_indent }), [5, 5, 5])
  let elements = wrapper.wrap_line(
    [
      LineFragment::Text("short text "),
      LineFragment::Element(100.0, 1),
      LineFragment::Text(" more text"),
    ],
    72.0,
    IndentAdjustment::NoIndent,
  )
  assert_eq(elements.map(fn(boundary) { boundary.ix }), [6, 11, 12, 18])
}
