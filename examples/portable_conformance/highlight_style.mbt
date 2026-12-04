///|
#derive(FromJson)
struct HighlightStyleCase {
  id : String
  op : String
}

///|
fn hs_round(value : Double) -> Double {
  (value * 1000000.0).round() / 1000000.0
}

///|
fn hs_color_json(color : @primitives.HighlightColor) -> Json {
  Json::object({
    "h": Json::number(hs_round(color.h)),
    "s": Json::number(hs_round(color.s)),
    "l": Json::number(hs_round(color.l)),
    "a": Json::number(hs_round(color.a)),
  })
}

///|
fn hs_color_name(color : @primitives.HighlightColor) -> String {
  if color == @primitives.HighlightColor::green() {
    "green"
  } else if color == @primitives.HighlightColor::blue() {
    "blue"
  } else if color == @primitives.HighlightColor::yellow() {
    "yellow"
  } else if color == @primitives.HighlightColor::red() {
    "red"
  } else if color == @primitives.HighlightColor::black() {
    "black"
  } else {
    "other"
  }
}

///|
fn hs_style_json(style : @primitives.HighlightStyle) -> Json {
  Json::object({
    "color": match style.color {
      Some(color) => hs_color_json(color)
      None => Json::null()
    },
    "font_weight": match style.font_weight {
      Some(weight) => Json::number(weight)
      None => Json::null()
    },
    "font_style": match style.font_style {
      Some(@primitives.HighlightItalic) => Json::string("italic")
      Some(@primitives.HighlightOblique) => Json::string("oblique")
      Some(@primitives.HighlightNormal) => Json::string("normal")
      None => Json::null()
    },
    "background_color": match style.background_color {
      Some(color) => hs_color_json(color)
      None => Json::null()
    },
    "underline": match style.underline {
      Some(underline) =>
        Json::object({
          "thickness": Json::number(underline.thickness),
          "color": match underline.color {
            Some(color) => hs_color_json(color)
            None => Json::null()
          },
          "wavy": Json::boolean(underline.wavy),
        })
      None => Json::null()
    },
    "strikethrough": match style.strikethrough {
      Some(strikethrough) =>
        Json::object({
          "thickness": Json::number(strikethrough.thickness),
          "color": match strikethrough.color {
            Some(color) => hs_color_json(color)
            None => Json::null()
          },
        })
      None => Json::null()
    },
    "fade_out": match style.fade_out {
      Some(fade) => Json::number(fade)
      None => Json::null()
    },
  })
}

///|
fn run_highlight_style(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : HighlightStyleCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "combine" {
      let red = @primitives.HighlightColor::red()
      let blue = @primitives.HighlightColor::blue()
      let yellow = @primitives.HighlightColor::yellow()
      let style_b = @primitives.highlight_style_full(
        Some(red),
        Some(300.0),
        Some(@primitives.HighlightItalic),
        Some(yellow),
        Some(@primitives.highlight_underline(2.0, Some(red), true)),
        Some(@primitives.highlight_strikethrough(2.0, Some(blue))),
        Some(0.0),
      )
      let style_d = @primitives.highlight_style_full(
        Some(blue.with_alpha(0.7)),
        Some(800.0),
        Some(@primitives.HighlightOblique),
        Some(@primitives.HighlightColor::green()),
        Some(@primitives.highlight_underline(4.0, None, false)),
        Some(@primitives.highlight_strikethrough(4.0, Some(red))),
        Some(0.0),
      )
      let empty = @primitives.HighlightStyle::default()
      results[c.id] = Json::object({
        "empty_default": Json::boolean(empty.highlight(empty).is_default()),
        "empty_then_style": hs_style_json(empty.highlight(style_b)),
        "style_then_empty": hs_style_json(style_b.highlight(empty)),
        "blended": hs_style_json(style_b.highlight(style_d)),
      })
    } else if c.op == "merge" {
      let green = @primitives.HighlightStyle::from_color(
        @primitives.HighlightColor::green(),
      )
      let bold = @primitives.HighlightStyle::from_weight(700.0)
      let yellow = @primitives.HighlightStyle::from_color(
        @primitives.HighlightColor::yellow(),
      )
      let italic = @primitives.HighlightStyle::from_font_style(
        @primitives.HighlightItalic,
      )
      let blue = @primitives.HighlightStyle::from_color(
        @primitives.HighlightColor::blue(),
      )
      let red = @primitives.HighlightStyle::from_color(
        @primitives.HighlightColor::red(),
      )
      let segments = @primitives.combine_highlights(
        [(0, 5, green), (4, 10, bold), (15, 20, yellow)],
        [(2, 6, italic), (1, 3, blue), (21, 23, red)],
      )
      let rows : Array[Json] = []
      for segment in segments {
        let (start, end, style) = segment
        rows.push(
          Json::object({
            "start": Json::number(start.to_double()),
            "end": Json::number(end.to_double()),
            "color": match style.color {
              Some(color) => Json::string(hs_color_name(color))
              None => Json::null()
            },
            "font_weight": match style.font_weight {
              Some(weight) => Json::number(weight)
              None => Json::null()
            },
            "italic": Json::boolean(
              style.font_style == Some(@primitives.HighlightItalic),
            ),
          }),
        )
      }
      results[c.id] = Json::object({ "segments": Json::array(rows) })
    } else if c.op == "refine" {
      let style = @primitives.RefinedStyle::new()
      style.refine(@primitives.StyleRefinement::new().text_size(20.0))
      style.refine(@primitives.StyleRefinement::new().font_weight(600.0))
      let text = style.text_style()
      results[c.id] = Json::object({
        "font_size": match text.font_size() {
          Some(size) => Json::number(size)
          None => Json::null()
        },
        "font_weight": match text.font_weight() {
          Some(weight) => Json::number(weight)
          None => Json::null()
        },
      })
    } else {
      abort("unknown highlight style scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
