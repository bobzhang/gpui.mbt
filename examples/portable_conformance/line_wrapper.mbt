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
  op : String
  fragments : Array[WrapFragment]?
  width : Double
  indent : String?
  text : String?
  affix : String?
  runs : Array[Int32]?
  from : String?
  max_lines : Int32?
  check_wrap : Bool?
  widths : String?
  styles : Array[Int32]?
  removed : Array[Int32]?
}

///|
fn utf8_byte_length(text : String) -> Int32 {
  let mut length = 0
  for ch in text {
    if !ch.is_bmp() {
      length = length + 4
    } else {
      let code = ch.to_int()
      if code < 0x80 {
        length = length + 1
      } else if code < 0x800 {
        length = length + 2
      } else {
        length = length + 3
      }
    }
  }
  length
}

///|
fn run_line_wrapper(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : WrapCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    let unit_widths = c.widths == Some("unit")
    let wrapper = @text_layout.LineWrapper::with_char_width(fn(ch) {
      if unit_widths {
        1.0
      } else if ch.is_bmp() {
        9.6
      } else {
        19.2
      }
    })
    let value = match c.op {
      "wrap" => {
        let fragments : Array[@text_layout.LineFragment] = []
        for fragment in c.fragments.unwrap() {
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
        let adjustment = match c.indent.unwrap() {
          "none" => @text_layout.IndentAdjustment::NoIndent
          "same" => @text_layout.IndentAdjustment::SameIndent
          indent =>
            match indent.strip_prefix("extra:") {
              Some(columns) =>
                @text_layout.IndentAdjustment::ExtraColumns(
                  try! @string.parse_int64(columns),
                )
              None => abort("unsupported indent in \{c.id}")
            }
        }
        Json::array(
          wrapper
          .wrap_line(fragments, c.width, adjustment)
          .map(fn(boundary) {
            Json::object({
              "ix": Json::number(boundary.ix.to_double()),
              "next_indent": Json::number(boundary.next_indent.to_double()),
            })
          }),
        )
      }
      "truncate_runs" => {
        let from = match c.from.unwrap() {
          "start" => @text_layout.TruncateFrom::Start
          "end" => @text_layout.TruncateFrom::End
          "middle" => @text_layout.TruncateFrom::Middle
          _ => abort("unsupported direction in \{c.id}")
        }
        let lengths = c.runs.unwrap()
        let styles = c.styles.unwrap()
        guard lengths.length() == styles.length() else {
          abort("run and style counts differ in \{c.id}")
        }
        let runs : Array[@text_layout.TextRun] = []
        for i = 0; i < lengths.length(); i = i + 1 {
          runs.push(@text_layout.TextRun::new(lengths[i], styles[i]))
        }
        let removed = c.removed.unwrap()
        guard removed.length() == 2 else {
          abort("invalid removed range in \{c.id}")
        }
        let adjusted = @text_layout.truncate_runs(
          runs,
          removed[0],
          removed[1],
          c.affix.unwrap(),
          from,
        )
        Json::array(
          adjusted.map(fn(run) {
            Json::array([
              Json::number(run.len.to_double()),
              Json::number(run.style.to_double()),
            ])
          }),
        )
      }
      "truncate_sum" => {
        let from = match c.from.unwrap() {
          "start" => @text_layout.TruncateFrom::Start
          "end" => @text_layout.TruncateFrom::End
          "middle" => @text_layout.TruncateFrom::Middle
          _ => abort("unsupported direction in \{c.id}")
        }
        let runs = c.runs
          .unwrap()
          .map(fn(len) { @text_layout.TextRun::new(len, 0) })
        let (text, adjusted) = wrapper.truncate_line(
          c.text.unwrap(),
          c.width,
          c.affix.unwrap(),
          runs,
          from,
        )
        let run_sum = adjusted.fold(init=0, fn(sum, run) { sum + run.len })
        let text_len = utf8_byte_length(text)
        Json::object(
          Map([
            ("text", Json::string(text)),
            ("runs_sum", Json::number(run_sum.to_double())),
            ("text_len", Json::number(text_len.to_double())),
          ]),
        )
      }
      "truncate_wrapped_sum" => {
        let from = match c.from.unwrap() {
          "start" => @text_layout.TruncateFrom::Start
          "end" => @text_layout.TruncateFrom::End
          "middle" => @text_layout.TruncateFrom::Middle
          _ => abort("unsupported direction in \{c.id}")
        }
        let runs = c.runs
          .unwrap()
          .map(fn(len) { @text_layout.TextRun::new(len, 0) })
        let (text, adjusted) = wrapper.truncate_wrapped_line(
          c.text.unwrap(),
          c.width,
          c.max_lines.unwrap(),
          c.affix.unwrap(),
          runs,
          from,
        )
        let run_sum = adjusted.fold(init=0, fn(sum, run) { sum + run.len })
        let text_len = utf8_byte_length(text)
        let fields : Map[String, Json] = Map([
          ("text", Json::string(text)),
          ("runs_sum", Json::number(run_sum.to_double())),
          ("text_len", Json::number(text_len.to_double())),
        ])
        Json::object(fields)
      }
      "truncate" | "truncate_wrapped" => {
        let from = match c.from.unwrap() {
          "start" => @text_layout.TruncateFrom::Start
          "end" => @text_layout.TruncateFrom::End
          "middle" => @text_layout.TruncateFrom::Middle
          _ => abort("unsupported direction in \{c.id}")
        }
        let runs = c.runs
          .unwrap()
          .map(fn(len) { @text_layout.TextRun::new(len, 0) })
        let affix = c.affix.unwrap()
        let (text, adjusted) = if c.op == "truncate" {
          wrapper.truncate_line(c.text.unwrap(), c.width, affix, runs, from)
        } else {
          wrapper.truncate_wrapped_line(
            c.text.unwrap(),
            c.width,
            c.max_lines.unwrap(),
            affix,
            runs,
            from,
          )
        }
        let fields : Map[String, Json] = Map([
          ("text", Json::string(text)),
          (
            "runs",
            Json::array(
              adjusted.map(fn(run) { Json::number(run.len.to_double()) }),
            ),
          ),
        ])
        if c.check_wrap == Some(true) {
          let count = wrapper
            .wrap_line(
              [@text_layout.LineFragment::Text(text)],
              c.width,
              @text_layout.IndentAdjustment::SameIndent,
            )
            .length() +
            1
          fields["wrap_count"] = Json::number(count.to_double())
        }
        Json::object(fields)
      }
      _ => abort("unknown line wrapper operation")
    }
    results[c.id] = value
  }
  println(Json::object(results).stringify())
}
