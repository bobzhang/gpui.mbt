///|
#derive(FromJson)
struct TaffyCacheCase {
  id : String
  op : String
}

///|
fn tc_spec(
  selector : String,
  width : Double,
  width_is_rem : Bool,
  height : Double,
  padding : Double,
  hidden : Bool,
) -> @testing_support.RowSpec {
  { selector, width, width_is_rem, height, padding, hidden, }
}

///|
fn tc_boxes_key(boxes : Array[@testing_support.LayoutBox]) -> String {
  let buffer = StringBuilder()
  for box in boxes {
    buffer.write_string("\{box.selector}:\{box.x}:\{box.width}:\{box.height};")
  }
  buffer.to_string()
}

///|
fn tc_frames_match(
  frames : Array[Array[@testing_support.RowSpec]],
  rem_size : Double,
) -> Bool {
  let fresh : Array[String] = []
  for specs in frames {
    fresh.push(tc_boxes_key(@testing_support.layout_row(specs, rem_size)))
  }
  let cache = @testing_support.LayoutCache::new()
  let cached : Array[String] = []
  for specs in frames {
    cached.push(tc_boxes_key(cache.frame(specs, rem_size)))
  }
  fresh == cached
}

///|
fn tc_bools(values : Array[Bool]) -> Json {
  Json::array(values.map(fn(value) { Json::boolean(value) }))
}

///|
fn run_taffy_cache(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : TaffyCacheCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "stretched_root_style_restored" {
      let frames = [
        [tc_spec("root", 0.0, false, 0.0, 0.0, false)],
        [
          tc_spec("root", 100.0, false, 0.0, 0.0, false),
          tc_spec("child", 0.0, false, 0.0, 0.0, false),
        ],
      ]
      results[c.id] = Json::object({
        "matches": Json::boolean(tc_frames_match(frames, 16.0)),
      })
    } else if c.op == "root_detached" {
      let frames = [
        [
          tc_spec("root", 0.0, false, 0.0, 10.0, false),
          tc_spec("mid", 0.0, false, 0.0, 7.0, false),
          tc_spec("leaf", 5.0, false, 5.0, 0.0, false),
        ],
        [tc_spec("root", 50.0, false, 50.0, 0.0, false)],
      ]
      results[c.id] = Json::object({
        "matches": Json::boolean(tc_frames_match(frames, 16.0)),
      })
    } else if c.op == "hidden_relaid_out" {
      let visible = [tc_spec("child", 20.0, false, 20.0, 0.0, false)]
      let hidden = [tc_spec("child", 20.0, false, 20.0, 0.0, true)]
      let frames = [hidden, hidden, visible, hidden, visible]
      results[c.id] = Json::object({
        "matches": Json::boolean(tc_frames_match(frames, 16.0)),
      })
    } else if c.op == "leaf_measure_counts" {
      let model = @testing_support.MeasureCounts::new()
      for key in ["10x10", "10x10", "30x20", "30x20", "5x40"] {
        model.frame(key)
      }
      results[c.id] = Json::object({ "measured": tc_bools(model.measured()) })
    } else if c.op == "rem_size_relayout" {
      let frames = [
        [tc_spec("sized", 2.5, true, 1.25, 0.0, false)],
        [tc_spec("sized", 2.5, true, 1.25, 0.0, false)],
        [tc_spec("sized", 2.5, true, 1.25, 0.0, false)],
      ]
      let rem_sizes = [16.0, 13.0, 13.0]
      let mut matches = true
      let widths : Array[Json] = []
      let cache = @testing_support.LayoutCache::new()
      for index in 0..<frames.length() {
        let cached = cache.frame(frames[index], rem_sizes[index])
        let fresh = @testing_support.layout_row(frames[index], rem_sizes[index])
        if tc_boxes_key(cached) != tc_boxes_key(fresh) {
          matches = false
        }
        widths.push(Json::number(fresh[0].width))
      }
      results[c.id] = Json::object({
        "matches": Json::boolean(matches),
        "widths": Json::array(widths),
      })
    } else if c.op == "element_ids_reused" {
      let frames = [
        [
          tc_spec("reused", 0.0, false, 0.0, 0.0, false),
          tc_spec("leaf", 12.0, false, 9.0, 0.0, false),
        ],
        [tc_spec("other", 3.0, false, 3.0, 0.0, false)],
        [
          tc_spec("reused", 0.0, false, 0.0, 4.0, false),
          tc_spec("inner", 8.0, false, 8.0, 0.0, false),
        ],
        [
          tc_spec("reused", 0.0, false, 0.0, 0.0, false),
          tc_spec("leaf", 12.0, false, 9.0, 0.0, false),
        ],
      ]
      results[c.id] = Json::object({
        "matches": Json::boolean(tc_frames_match(frames, 16.0)),
      })
    } else if c.op == "text_measure_counts" {
      let model = @testing_support.MeasureCounts::new()
      let keys = [
        "200|Some text|14", "200|Some text|14", "200|Same text|14", "200|Some longer text that wraps in narrow parents|14",
        "200|Some longer text that wraps in narrow parents|14", "60|Some longer text that wraps in narrow parents|14",
        "60|Some longer text that wraps in narrow parents|18", "60|Some longer text that wraps in narrow parents|18",
        "200|Some longer text that wraps in narrow parents|14",
      ]
      for key in keys {
        model.frame(key)
      }
      results[c.id] = Json::object({ "measured": tc_bools(model.measured()) })
    } else if c.op == "scale_factor_changes" {
      let frames = [
        [tc_spec("wrapper", 0.0, false, 100.0, 0.0, false)],
        [tc_spec("wrapper", 0.0, false, 100.0, 0.0, false)],
        [tc_spec("wrapper", 0.0, false, 100.0, 0.0, false)],
      ]
      results[c.id] = Json::object({
        "matches": Json::boolean(tc_frames_match(frames, 16.0)),
      })
    } else if c.op == "fonts_added" {
      let model = @testing_support.TextMeasureCounts::new()
      model.frame("200|Some text", false)
      model.frame("200|Some text", true)
      model.frame("200|Some text", false)
      results[c.id] = Json::object({ "measured": tc_bools(model.measured()) })
    } else if c.op == "evicted_nodes_stable" {
      let counts = @testing_support.churn_node_counts(20, 64)
      results[c.id] = Json::object({
        "equal": Json::boolean(@testing_support.all_equal(counts)),
        "count": Json::number(counts[0].to_double()),
      })
    } else {
      abort("unknown taffy cache scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
