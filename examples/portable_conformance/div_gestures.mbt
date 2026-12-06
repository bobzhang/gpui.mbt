///|
#derive(FromJson)
struct DivGesturesCase {
  id : String
  op : String
}

///|
fn run_div_gestures(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : DivGesturesCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "scroll_align_wide" {
      let (x, _y) = @testing_support.scroll_align_offset(0.0, 0.0, 25.0, 0.0)
      results[c.id] = Json::object({ "offset_x": Json::number(x) })
    } else if c.op == "scroll_align_tall" {
      let (_x, y) = @testing_support.scroll_align_offset(0.0, 0.0, 0.0, 25.0)
      results[c.id] = Json::object({ "offset_y": Json::number(y) })
    } else if c.op == "mouse_down_out_prompt" {
      let counts = [
        @testing_support.mouse_down_out_fires(false),
        @testing_support.mouse_down_out_fires(true),
      ]
      results[c.id] = Json::object({
        "counts": Json::array(
          counts.map(fn(fired) { Json::number(if fired { 1.0 } else { 0.0 }) }),
        ),
        "prompt": Json::boolean(true),
      })
    } else if c.op == "touch_tap_out" {
      let (before, after) = @testing_support.touch_tap_counts(true)
      results[c.id] = Json::object({
        "before": Json::number(before.to_double()),
        "after": Json::number(after.to_double()),
      })
    } else if c.op == "touch_pan_cancel" {
      let pan = @testing_support.touch_pan_or_cancel_fires(25.0, false)
      let cancel = @testing_support.touch_pan_or_cancel_fires(0.0, true)
      results[c.id] = Json::object({
        "pan_fires": Json::boolean(pan),
        "cancel_fires": Json::boolean(cancel),
        "count": Json::number(0.0),
      })
    } else if c.op == "long_press_tooltip" {
      results[c.id] = Json::object({
        "states": Json::array(
          @testing_support.long_press_tooltip_states().map(fn(state) {
            Json::string(state)
          }),
        ),
      })
    } else {
      abort("unknown div gestures scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
