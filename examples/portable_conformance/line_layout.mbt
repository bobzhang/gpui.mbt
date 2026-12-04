///|
#derive(FromJson)
struct LineLayoutCase {
  id : String
  op : String
}

///|
fn layout_glyph(x : Double, index : Int32) -> @text_layout.Glyph {
  @text_layout.Glyph::new(0, x, 0.0, index)
}

///|
fn layout_with_glyphs(
  glyphs : Array[@text_layout.Glyph],
) -> @text_layout.LineLayout {
  @text_layout.LineLayout::new(16.0, 100.0, 12.0, 4.0, 0, [
    { font_id: 0, glyphs, },
  ])
}

///|
fn wrap_json(boundaries : Array[@text_layout.WrapBoundary]) -> Json {
  Json::array(
    boundaries.map(fn(boundary) {
      Json::array([
        Json::number(boundary.run_ix.to_double()),
        Json::number(boundary.glyph_ix.to_double()),
      ])
    }),
  )
}

///|
fn positions_json(layout : @text_layout.LineLayout) -> Json {
  Json::array(layout.runs[0].glyphs.map(fn(glyph) { Json::number(glyph.x) }))
}

///|
fn run_line_layout(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : LineLayoutCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "wrap_clusters" {
      let first_layout = layout_with_glyphs([
        layout_glyph(0.0, 0),
        layout_glyph(5.0, 0),
        layout_glyph(10.0, 3),
        layout_glyph(15.0, 3),
      ])
      let first = { ..first_layout, width: 20.0, len: "你好".length(), }
      let second_layout = layout_with_glyphs([
        layout_glyph(0.0, 0),
        layout_glyph(10.0, 0),
      ])
      let second = { ..second_layout, width: 20.0, len: 1, }
      results[c.id] = Json::object({
        "first": wrap_json(first.compute_wrap_boundaries("你好", 15.0, None)),
        "second": wrap_json(second.compute_wrap_boundaries("a", 10.0, None)),
      })
    } else if c.op == "wrap_rtl" {
      let hebrew_glyphs : Array[@text_layout.Glyph] = []
      let hebrew_indices = [11, 9, 7, 6, 4, 2, 0]
      for position = 0
          position < hebrew_indices.length()
          position = position + 1 {
        hebrew_glyphs.push(
          layout_glyph(position.to_double() * 10.0, hebrew_indices[position]),
        )
      }
      let hebrew = {
        ..layout_with_glyphs(hebrew_glyphs),
        width: 70.0,
        len: "אבג דהו".length(),
      }
      let mixed_glyphs : Array[@text_layout.Glyph] = []
      let mixed_indices = [0, 1, 6, 4, 2, 8, 9]
      for position = 0
          position < mixed_indices.length()
          position = position + 1 {
        mixed_glyphs.push(
          layout_glyph(position.to_double() * 10.0, mixed_indices[position]),
        )
      }
      let mixed = {
        ..layout_with_glyphs(mixed_glyphs),
        width: 70.0,
        len: "a אבג b".length(),
      }
      results[c.id] = Json::object({
        "hebrew": wrap_json(
          hebrew.compute_wrap_boundaries("אבג דהו", 40.0, None),
        ),
        "mixed": wrap_json(
          mixed.compute_wrap_boundaries("a אבג b", 40.0, None),
        ),
      })
    } else if c.op == "wrap_ignore_clusters" {
      let layout = layout_with_glyphs(
        [0, 1, 2, 5, 6, 7].map(fn(index) {
          layout_glyph(index.to_double() * 10.0, index)
        }),
      )
      let adjusted = { ..layout, width: 80.0, len: "x a-bcde".length(), }
      results[c.id] = Json::object({
        "boundaries": wrap_json(
          adjusted.compute_wrap_boundaries("x a-bcde", 60.0, None),
        ),
      })
    } else if c.op.has_prefix("force_width:") {
      let xs = c.op
        .replace(old="force_width:", new="")
        .split(",")
        .map(fn(part) { try! @string.parse_double(part) })
      let glyphs : Array[@text_layout.Glyph] = []
      let mut index = 0
      for x in xs {
        glyphs.push(layout_glyph(x, index))
        index = index + 1
      }
      let forced = layout_with_glyphs(glyphs).apply_force_width(8.0)
      results[c.id] = positions_json(forced)
    } else {
      abort("unknown line layout scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
