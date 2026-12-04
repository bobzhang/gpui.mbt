///|
#derive(FromJson)
struct WrapFragment {
  text : String?
  element : ElementSpec?
}

///|
#derive(FromJson)
struct ElementSpec {
  width : Double
  len_utf8 : Int32
}

///|
#derive(FromJson)
struct WrapCase {
  id : String
  fragments : Array[WrapFragment]
  width : Double
  indent : String
}

///|
fn run_line_wrapper(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : WrapCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    let fragments : Array[@text_layout.LineFragment] = []
    for fragment in c.fragments {
      match fragment.text {
        Some(text) => fragments.push(@text_layout.LineFragment::Text(text))
        None =>
          match fragment.element {
            Some(element) =>
              fragments.push(
                @text_layout.LineFragment::Element(
                  element.width,
                  element.len_utf8,
                ),
              )
            None => abort("fragment without content")
          }
      }
    }
    let adjustment = match c.indent {
      "none" => @text_layout.IndentAdjustment::NoIndent
      "same" => @text_layout.IndentAdjustment::SameIndent
      _ => abort("unsupported indent in \{c.id}")
    }
    let wrapper = @text_layout.LineWrapper::with_char_width(fn(_ch) { 9.6 })
    let boundaries = wrapper
      .wrap_line(fragments, c.width, adjustment)
      .map(fn(boundary) {
        Json::object({
          "ix": Json::number(boundary.ix.to_double()),
          "next_indent": Json::number(boundary.next_indent.to_double()),
        })
      })
    results[c.id] = Json::array(boundaries)
  }
  println(Json::object(results).stringify())
}
