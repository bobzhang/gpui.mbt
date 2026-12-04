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
    } else {
      abort("unknown line split scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
