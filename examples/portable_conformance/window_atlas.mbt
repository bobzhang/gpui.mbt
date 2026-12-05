///|
#derive(FromJson)
struct WindowAtlasCase {
  id : String
  op : String
}

///|
fn run_window_atlas(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : WindowAtlasCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "large_animated_image" {
      let model = @testing_support.AtlasBudgetModel::new(2048)
      let stages : Array[Json] = []
      for frame in 0..<3 {
        model.record_painted(1, frame, 3, 1024, 1)
        model.finish_frame([(1, frame)])
        stages.push(
          Json::array([
            Json::boolean(model.has(1, 0)),
            Json::boolean(model.has(1, 1)),
            Json::boolean(model.has(1, 2)),
          ]),
        )
      }
      results[c.id] = Json::object({ "stages": Json::array(stages) })
    } else if c.op == "small_animated_image" {
      let model = @testing_support.AtlasBudgetModel::new(4096)
      for frame in 0..<3 {
        model.record_painted(2, frame, 3, 64, 2)
        model.finish_frame([(2, frame)])
      }
      results[c.id] = Json::object({
        "frames": Json::array([
          Json::boolean(model.has(2, 0)),
          Json::boolean(model.has(2, 1)),
          Json::boolean(model.has(2, 2)),
        ]),
      })
    } else if c.op == "inactive_static_lru" {
      let model = @testing_support.AtlasBudgetModel::new(1024)
      let rows : Array[Json] = []
      model.record_painted(1, 0, 1, 1024, 1)
      model.finish_frame([(1, 0)])
      rows.push(
        Json::array([
          Json::boolean(model.has(1, 0)),
          Json::boolean(model.has(2, 0)),
          Json::boolean(model.has(3, 0)),
        ]),
      )
      model.record_painted(2, 0, 1, 1024, 2)
      model.finish_frame([(2, 0)])
      rows.push(
        Json::array([
          Json::boolean(model.has(1, 0)),
          Json::boolean(model.has(2, 0)),
          Json::boolean(model.has(3, 0)),
        ]),
      )
      model.record_painted(3, 0, 1, 1024, 3)
      model.finish_frame([(3, 0)])
      rows.push(
        Json::array([
          Json::boolean(model.has(1, 0)),
          Json::boolean(model.has(2, 0)),
          Json::boolean(model.has(3, 0)),
        ]),
      )
      results[c.id] = Json::object({ "stages": Json::array(rows) })
    } else if c.op == "inactive_retained_texture_bytes" {
      let model = @testing_support.AtlasBudgetModel::new_with_fixed_texture_bytes(
        4 * 1024 * 1024,
        4 * 1024 * 1024,
      )
      model.record_painted(1, 0, 1, 256, 0)
      model.finish_frame([(1, 0)])
      model.record_painted(2, 0, 1, 256, 1)
      model.finish_frame([(2, 0)])
      let retained = (model.has(1, 0), model.has(2, 0))
      model.finish_frame([])
      results[c.id] = Json::object({
        "retained": Json::array([
          Json::boolean(retained.0),
          Json::boolean(retained.1),
        ]),
        "after_idle": Json::array([
          Json::boolean(model.has(1, 0)),
          Json::boolean(model.has(2, 0)),
        ]),
      })
    } else if c.op == "dropping_last_render_image_arc" {
      let model = @testing_support.AtlasBudgetModel::new(4096)
      model.record_painted(1, 0, 1, 1024, 1)
      model.finish_frame([(1, 0)])
      let after_first = model.has(1, 0)
      let after_unpainted = model.has(1, 0)
      model.drop_arc(1)
      model.reap([])
      let after_reap = model.has(1, 0)
      model.finish_frame([])
      results[c.id] = Json::object({
        "after_first": Json::boolean(after_first),
        "after_unpainted": Json::boolean(after_unpainted),
        "after_reap": Json::boolean(after_reap),
      })
    } else if c.op == "app_drop_image_with_none" {
      let model = @testing_support.AtlasBudgetModel::new(4096)
      model.record_painted(1, 0, 1, 1024, 1)
      model.finish_frame([(1, 0)])
      let painted_once = model.has(1, 0)
      model.request_drop(1, 1, [0], [0])
      model.finish_frame([(1, 0)])
      let cached = model.has(1, 0)
      model.finish_frame([])
      let uncached = model.has(1, 0)
      results[c.id] = Json::object({
        "painted_once": Json::boolean(painted_once),
        "cached": Json::boolean(cached),
        "uncached": Json::boolean(uncached),
      })
    } else if c.op == "scale_factor_change" {
      let keys = @testing_support.AtlasKeySet::new()
      keys.insert("glyph:1")
      keys.insert("svg:icons/test.svg")
      keys.insert("image:1")
      let kept = keys.on_scale_change()
      results[c.id] = Json::object({
        "kept": Json::array(kept.map(fn(key) { Json::string(key) })),
        "glyph": Json::boolean(keys.has("glyph:1")),
        "svg": Json::boolean(keys.has("svg:icons/test.svg")),
        "image": Json::boolean(keys.has("image:1")),
      })
    } else {
      abort("unknown window atlas scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
