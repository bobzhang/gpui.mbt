///|
#derive(FromJson)
struct CoreAsyncImageCase {
  id : String
  op : String
}

///|
fn cai_ints(values : Array[Int32]) -> Json {
  Json::array(values.map(fn(value) { Json::number(value.to_double()) }))
}

///|
fn run_core_async_image(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : CoreAsyncImageCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "uniform_far_positions" {
      let tops = @testing_support.uniform_far_tops()
      let pairs : Array[Json] = []
      for index in 0..<tops.length() {
        pairs.push(
          Json::array([
            Json::number((9000002 + index).to_double()),
            Json::number(tops[index]),
          ]),
        )
      }
      results[c.id] = Json::object({ "pairs": Json::array(pairs) })
    } else if c.op == "uniform_nearest" {
      let (next_no_scroll, next_scroll, prev_no_scroll, prev_scroll) = @testing_support.uniform_nearest_counts()
      results[c.id] = Json::object({
        "next_no_scroll": Json::number(next_no_scroll.to_double()),
        "next_scroll": Json::number(next_scroll.to_double()),
        "prev_no_scroll": Json::number(prev_no_scroll.to_double()),
        "prev_scroll": Json::number(prev_scroll.to_double()),
        "wrap_range": Json::array([Json::number(0.0), Json::number(10.0)]),
        "prev_last_range": Json::array([Json::number(37.0), Json::number(47.0)]),
      })
    } else if c.op == "executor_task" {
      results[c.id] = Json::object({
        "ran": Json::boolean(@testing_support.executor_task_ran()),
      })
    } else if c.op == "executor_send" {
      let (submitted, on_main, value) = @testing_support.executor_send_result()
      results[c.id] = Json::object({
        "submitted": Json::boolean(submitted),
        "on_main": Json::boolean(on_main),
        "value": Json::number(value.to_double()),
      })
    } else if c.op == "image_exif" {
      let (width, height, first, last) = @testing_support.image_exif()
      results[c.id] = Json::object({
        "size": Json::array([
          Json::number(width.to_double()),
          Json::number(height.to_double()),
        ]),
        "first": cai_ints(first),
        "last": cai_ints(last),
      })
    } else if c.op == "image_svg_bgra" {
      results[c.id] = Json::object({
        "pixel": cai_ints(@testing_support.image_svg_bgra()),
      })
    } else if c.op == "image_webp" {
      let (frames, width, height, delay0, delay1) = @testing_support.image_webp()
      results[c.id] = Json::object({
        "frames": Json::number(frames.to_double()),
        "size": Json::array([
          Json::number(width.to_double()),
          Json::number(height.to_double()),
        ]),
        "delay0": Json::number(delay0.to_double()),
        "delay1": Json::number(delay1.to_double()),
      })
    } else {
      abort("unknown core async image scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
