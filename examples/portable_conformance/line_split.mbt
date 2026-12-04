///|
#derive(FromJson)
struct LineSplitCase {
  id : String
  op : String
}

///|
fn split_probe_line() -> @text_layout.ShapedLine {
  let glyphs : Array[@text_layout.Glyph] = []
  for i = 0; i < 6; i = i + 1 {
    glyphs.push(@text_layout.Glyph::new(0, i.to_double() * 10.0, 0.0, i))
  }
  let layout = @text_layout.LineLayout::new(16.0, 60.0, 12.0, 4.0, 6, [
    { font_id: 0, glyphs, },
  ])
  @text_layout.ShapedLine::new(layout, "abcdef", [])
}

///|
fn run_line_split(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : LineSplitCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    let line = split_probe_line()
    if c.op == "invariants" {
      let mut all_true = true
      for i = 0; i <= 6; i = i + 1 {
        let (left, right) = line.split_at(i)
        if left.width() + right.width() != line.width() ||
          left.len() + right.len() != line.len() ||
          left.text() + right.text() != line.text() ||
          left.layout().font_size != line.layout().font_size ||
          right.layout().ascent != line.layout().ascent ||
          right.layout().descent != line.layout().descent {
          all_true = false
        }
      }
      let (left0, right0) = line.split_at(0)
      let (left6, right6) = line.split_at(6)
      results[c.id] = Json::object({
        "all_true": Json::boolean(all_true),
        "left_runs_at_0": Json::number(left0.layout().runs.length().to_double()),
        "right_glyphs_at_0": Json::number(
          right0.layout().runs[0].glyphs.length().to_double(),
        ),
        "left_glyphs_at_6": Json::number(
          left6.layout().runs[0].glyphs.length().to_double(),
        ),
        "right_runs_at_6": Json::number(
          right6.layout().runs.length().to_double(),
        ),
      })
    } else if c.op == "rebasing" {
      let run_a : Array[@text_layout.Glyph] = []
      for i = 0; i < 3; i = i + 1 {
        run_a.push(@text_layout.Glyph::new(0, i.to_double() * 10.0, 0.0, i))
      }
      let run_b : Array[@text_layout.Glyph] = []
      for i = 3; i < 6; i = i + 1 {
        run_b.push(@text_layout.Glyph::new(0, i.to_double() * 10.0, 0.0, i))
      }
      let layout = @text_layout.LineLayout::new(16.0, 60.0, 12.0, 4.0, 6, [
        { font_id: 0, glyphs: run_a, },
        { font_id: 1, glyphs: run_b, },
      ])
      let rebased = @text_layout.ShapedLine::new(layout, "abcdef", [])
      let (first, remainder) = rebased.split_at(2)
      let (second, final_part) = remainder.split_at(2)
      results[c.id] = Json::object({
        "first_text": Json::string(first.text()),
        "first_runs": Json::number(first.layout().runs.length().to_double()),
        "first_font": Json::number(first.layout().runs[0].font_id.to_double()),
        "remainder_text": Json::string(remainder.text()),
        "remainder_runs": Json::number(
          remainder.layout().runs.length().to_double(),
        ),
        "rem0_font": Json::number(
          remainder.layout().runs[0].font_id.to_double(),
        ),
        "rem0_glyphs": Json::number(
          remainder.layout().runs[0].glyphs.length().to_double(),
        ),
        "rem0_index": Json::number(
          remainder.layout().runs[0].glyphs[0].index.to_double(),
        ),
        "rem0_x": Json::number(remainder.layout().runs[0].glyphs[0].x),
        "rem1_font": Json::number(
          remainder.layout().runs[1].font_id.to_double(),
        ),
        "rem1_first_index": Json::number(
          remainder.layout().runs[1].glyphs[0].index.to_double(),
        ),
        "rem1_first_x": Json::number(remainder.layout().runs[1].glyphs[0].x),
        "second_text": Json::string(second.text()),
        "final_text": Json::string(final_part.text()),
        "final_first_index": Json::number(
          final_part.layout().runs[0].glyphs[0].index.to_double(),
        ),
        "final_first_x": Json::number(final_part.layout().runs[0].glyphs[0].x),
        "width_sum_ok": Json::boolean(
          first.width() + second.width() + final_part.width() == rebased.width(),
        ),
      })
    } else if c.op == "decorations" {
      let layout = @text_layout.LineLayout::new(16.0, 60.0, 12.0, 4.0, 6, [
        { font_id: 0, glyphs: split_probe_line().layout().runs[0].glyphs, },
      ])
      let decorated = @text_layout.ShapedLine::new(layout, "abcdef", [
        {
          len: 2,
          color: 1,
          background_color: None,
          underline: false,
          strikethrough: false,
        },
        {
          len: 3,
          color: 2,
          background_color: None,
          underline: false,
          strikethrough: false,
        },
        {
          len: 1,
          color: 3,
          background_color: None,
          underline: false,
          strikethrough: false,
        },
      ])
      let (left, right) = decorated.split_at(3)
      let left_lens : Array[Json] = []
      let left_colors : Array[Json] = []
      for decoration in left.decorations() {
        left_lens.push(Json::number(decoration.len.to_double()))
        left_colors.push(Json::number(decoration.color.to_double()))
      }
      let right_lens : Array[Json] = []
      let right_colors : Array[Json] = []
      for decoration in right.decorations() {
        right_lens.push(Json::number(decoration.len.to_double()))
        right_colors.push(Json::number(decoration.color.to_double()))
      }
      results[c.id] = Json::object({
        "left_lens": Json::array(left_lens),
        "left_colors": Json::array(left_colors),
        "right_lens": Json::array(right_lens),
        "right_colors": Json::array(right_colors),
      })
    } else if c.op == "cursor_metadata" {
      let glyphs_a : Array[@text_layout.Glyph] = [
        { id: 11, x: 0.0, y: 1.0, index: 0, is_emoji: true, },
        { id: 12, x: 17.0, y: 1.0, index: 1, is_emoji: false, },
        { id: 13, x: 19.0, y: -1.0, index: 1, is_emoji: false, },
      ]
      let glyphs_b : Array[@text_layout.Glyph] = [
        { id: 21, x: 25.0, y: 1.0, index: 5, is_emoji: true, },
        { id: 22, x: 41.0, y: 1.0, index: 7, is_emoji: false, },
      ]
      let layout = @text_layout.LineLayout::new(16.0, 50.0, 12.0, 4.0, 10, [
        { font_id: 3, glyphs: glyphs_a, },
        { font_id: 8, glyphs: glyphs_b, },
      ])
      let line = @text_layout.ShapedLine::new(layout, "a😀bcdef", [])
      let cursor = line.cursor()
      let first = cursor.take_until(5)
      let first_run = first.layout().runs[0]
      let first_indices : Array[Json] = first_run.glyphs.map(fn(glyph) {
        Json::number(glyph.index.to_double())
      })
      let first_xs : Array[Json] = first_run.glyphs.map(fn(glyph) {
        Json::number(glyph.x)
      })
      let first_ys : Array[Json] = first_run.glyphs.map(fn(glyph) {
        Json::number(glyph.y)
      })
      let first_ids : Array[Json] = first_run.glyphs.map(fn(glyph) {
        Json::number(glyph.id.to_double())
      })
      let first_emoji : Array[Json] = first_run.glyphs.map(fn(glyph) {
        Json::boolean(glyph.is_emoji)
      })
      let offset_first = cursor.x_offset()
      let second = cursor.take_until(7)
      let offset_second = cursor.x_offset()
      let final_part = cursor.take_until(10)
      results[c.id] = Json::object({
        "first_text": Json::string(first.text()),
        "first_font": Json::number(first_run.font_id.to_double()),
        "first_ids": Json::array(first_ids),
        "first_indices": Json::array(first_indices),
        "first_xs": Json::array(first_xs),
        "first_ys": Json::array(first_ys),
        "first_emoji": Json::array(first_emoji),
        "first_offset": Json::number(offset_first),
        "second_text": Json::string(second.text()),
        "second_font": Json::number(second.layout().runs[0].font_id.to_double()),
        "second_id": Json::number(
          second.layout().runs[0].glyphs[0].id.to_double(),
        ),
        "second_index": Json::number(
          second.layout().runs[0].glyphs[0].index.to_double(),
        ),
        "second_x": Json::number(second.layout().runs[0].glyphs[0].x),
        "second_offset": Json::number(offset_second),
        "final_text": Json::string(final_part.text()),
        "final_font": Json::number(
          final_part.layout().runs[0].font_id.to_double(),
        ),
        "final_id": Json::number(
          final_part.layout().runs[0].glyphs[0].id.to_double(),
        ),
        "final_index": Json::number(
          final_part.layout().runs[0].glyphs[0].index.to_double(),
        ),
        "final_x": Json::number(final_part.layout().runs[0].glyphs[0].x),
      })
    } else if c.op == "cursor_visual_order" {
      let glyphs : Array[@text_layout.Glyph] = [
        @text_layout.Glyph::new(0, 0.0, 0.0, 0),
        @text_layout.Glyph::new(0, 10.0, 0.0, 2),
        @text_layout.Glyph::new(0, 20.0, 0.0, 1),
      ]
      let layout = @text_layout.LineLayout::new(16.0, 30.0, 12.0, 4.0, 3, [
        { font_id: 0, glyphs, },
      ])
      let line = @text_layout.ShapedLine::new(layout, "abc", [])
      let cursor = line.cursor()
      let mut remainder = line
      let mut previous_boundary = 0
      let mut all_match = true
      let mut offsets_ok = true
      for boundary in [0, 1, 2, 3] {
        let (expected, rest) = remainder.split_at(boundary - previous_boundary)
        let actual = cursor.take_until(boundary)
        if actual.text() != expected.text() ||
          actual.width() != expected.width() ||
          actual.layout().runs.length() != expected.layout().runs.length() {
          all_match = false
        } else {
          let mut i = 0
          while i < actual.layout().runs.length() {
            let actual_run = actual.layout().runs[i]
            let expected_run = expected.layout().runs[i]
            if actual_run.font_id != expected_run.font_id ||
              actual_run.glyphs.length() != expected_run.glyphs.length() {
              all_match = false
            } else {
              let mut j = 0
              while j < actual_run.glyphs.length() {
                let a = actual_run.glyphs[j]
                let e = expected_run.glyphs[j]
                if a.id != e.id ||
                  a.index != e.index ||
                  a.x != e.x ||
                  a.y != e.y {
                  all_match = false
                }
                j = j + 1
              }
            }
            i = i + 1
          }
        }
        if cursor.x_offset() != line.layout().x_for_index(boundary) {
          offsets_ok = false
        }
        remainder = rest
        previous_boundary = boundary
      }
      results[c.id] = Json::object({
        "all_match": Json::boolean(all_match),
        "offsets_ok": Json::boolean(offsets_ok),
      })
    } else if c.op == "cursor_decorations" {
      let glyphs : Array[@text_layout.Glyph] = []
      for i = 0; i < 6; i = i + 1 {
        glyphs.push(@text_layout.Glyph::new(0, i.to_double() * 10.0, 0.0, i))
      }
      let layout = @text_layout.LineLayout::new(16.0, 60.0, 12.0, 4.0, 6, [
        { font_id: 0, glyphs, },
      ])
      let line = @text_layout.ShapedLine::new(layout, "abcdef", [
        {
          len: 6,
          color: 4,
          background_color: None,
          underline: false,
          strikethrough: false,
        },
      ])
      let cursor = line.cursor()
      let first = cursor.take_until(2)
      let second = cursor.take_until(4)
      let third = cursor.take_until(6)
      results[c.id] = Json::object({
        "lens": Json::array([
          Json::number(first.decorations()[0].len.to_double()),
          Json::number(second.decorations()[0].len.to_double()),
          Json::number(third.decorations()[0].len.to_double()),
        ]),
      })
    } else if c.op == "cursor_successive" {
      let decorations : Array[@text_layout.DecorationRun] = [
        {
          len: 2,
          color: 1,
          background_color: Some(0),
          underline: false,
          strikethrough: false,
        },
        {
          len: 0,
          color: 2,
          background_color: Some(0),
          underline: false,
          strikethrough: false,
        },
        {
          len: 3,
          color: 3,
          background_color: Some(0),
          underline: false,
          strikethrough: false,
        },
        {
          len: 1,
          color: 4,
          background_color: Some(0),
          underline: false,
          strikethrough: false,
        },
      ]
      let glyphs : Array[@text_layout.Glyph] = [
        @text_layout.Glyph::new(0, 5.0, 0.0, 0),
        @text_layout.Glyph::new(0, 5.0, 0.0, 0),
        @text_layout.Glyph::new(0, 15.0, 0.0, 2),
        @text_layout.Glyph::new(0, 25.0, 0.0, 4),
        @text_layout.Glyph::new(0, 35.0, 0.0, 5),
      ]
      let layout = @text_layout.LineLayout::new(16.0, 45.0, 12.0, 4.0, 6, [
        { font_id: 0, glyphs, },
      ])
      let line = @text_layout.ShapedLine::new(layout, "abcdef", decorations)
      let mut all_match = true
      let mut total_width = 0.0
      let mut text = ""
      for first_boundary in [0, 1, 2, 3, 4, 5, 6] {
        for second_boundary in [first_boundary, 1, 2, 3, 4, 5, 6] {
          if second_boundary >= first_boundary {
            let cursor = line.cursor()
            let mut remainder = line
            let mut previous_boundary = 0
            total_width = 0.0
            text = ""
            for boundary in [first_boundary, second_boundary, 6, 6] {
              let (expected, rest) = remainder.split_at(
                boundary - previous_boundary,
              )
              let actual = cursor.take_until(boundary)
              if actual.text() != expected.text() ||
                actual.len() != expected.len() ||
                actual.width() != expected.width() ||
                actual.layout().runs.length() != expected.layout().runs.length() ||
                actual.decorations().length() != expected.decorations().length() {
                all_match = false
              } else {
                let mut i = 0
                while i < actual.layout().runs.length() {
                  let a_run = actual.layout().runs[i]
                  let e_run = expected.layout().runs[i]
                  if a_run.font_id != e_run.font_id ||
                    a_run.glyphs.length() != e_run.glyphs.length() {
                    all_match = false
                  } else {
                    let mut j = 0
                    while j < a_run.glyphs.length() {
                      let a = a_run.glyphs[j]
                      let e = e_run.glyphs[j]
                      if a.id != e.id ||
                        a.index != e.index ||
                        a.x != e.x ||
                        a.y != e.y {
                        all_match = false
                      }
                      j = j + 1
                    }
                  }
                  i = i + 1
                }
                let mut d = 0
                while d < actual.decorations().length() {
                  let a = actual.decorations()[d]
                  let e = expected.decorations()[d]
                  if a.len != e.len ||
                    a.color != e.color ||
                    a.background_color != e.background_color {
                    all_match = false
                  }
                  d = d + 1
                }
              }
              total_width = total_width + actual.width()
              text = text + actual.text()
              remainder = rest
              previous_boundary = boundary
            }
            if total_width != line.width() || text != line.text() {
              all_match = false
            }
          }
        }
      }
      results[c.id] = Json::object({ "all_match": Json::boolean(all_match) })
    } else if c.op == "cursor_empty_chunks" {
      let glyphs : Array[@text_layout.Glyph] = [
        @text_layout.Glyph::new(0, 5.0, 0.0, 0),
        @text_layout.Glyph::new(0, 15.0, 0.0, 1),
      ]
      let layout = @text_layout.LineLayout::new(16.0, 20.0, 12.0, 4.0, 2, [
        { font_id: 0, glyphs, },
      ])
      let line = @text_layout.ShapedLine::new(layout, "ab", [])
      let cursor = line.cursor()
      let texts : Array[Json] = [
        Json::string(cursor.take_until(0).text()),
        Json::string(cursor.take_until(0).text()),
        Json::string(cursor.take_until(1).text()),
        Json::string(cursor.take_until(2).text()),
        Json::string(cursor.take_until(2).text()),
      ]
      let empty_layout = @text_layout.LineLayout::new(16.0, 0.0, 12.0, 4.0, 0, [])
      let empty = @text_layout.ShapedLine::new(empty_layout, "", [])
      let piece = empty.cursor().take_until(0)
      results[c.id] = Json::object({
        "texts": Json::array(texts),
        "empty_ok": Json::boolean(
          piece.text() == "" &&
          piece.layout().runs.length() == 0 &&
          piece.width() == 0.0,
        ),
      })
    } else if c.op == "cursor_rejects" {
      let glyphs : Array[@text_layout.Glyph] = [
        @text_layout.Glyph::new(0, 0.0, 0.0, 0),
      ]
      let layout = @text_layout.LineLayout::new(16.0, 10.0, 12.0, 4.0, 2, [
        { font_id: 0, glyphs, },
      ])
      let line = @text_layout.ShapedLine::new(layout, "é", [])
      let fresh = line.cursor()
      let inside_rejected = !fresh.validate(1)
      let beyond_rejected = !fresh.validate(3)
      let second = line.cursor()
      ignore(second.take_until(2))
      let backwards_rejected = !second.validate(0)
      results[c.id] = Json::object({
        "inside_rejected": Json::boolean(inside_rejected),
        "beyond_rejected": Json::boolean(beyond_rejected),
        "backwards_rejected": Json::boolean(backwards_rejected),
      })
    } else {
      abort("unknown line split scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
