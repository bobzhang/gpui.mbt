///|
#derive(FromJson)
struct AppHarnessCase {
  id : String
  op : String
}

///|
fn run_app_harness(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : AppHarnessCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "basic_usage" {
      let app = @testing_support.TestAppModel::new()
      let window = app.open_counter_window(0)
      app.increment(window)
      let count = app.counter_count(window)
      app.shutdown()
      results[c.id] = Json::object({ "count": Json::number(count.to_double()) })
    } else if c.op == "globals" {
      let app = @testing_support.TestAppModel::new()
      let before = app.has_global("MyGlobal")
      app.set_global("MyGlobal", "hello")
      let after = app.has_global("MyGlobal")
      let first = app.read_global("MyGlobal")
      app.update_global("MyGlobal", "world")
      let second = app.read_global("MyGlobal")
      results[c.id] = Json::object({
        "before": Json::boolean(before),
        "after": Json::boolean(after),
        "first": match first {
          Some(value) => Json::string(value)
          None => Json::null()
        },
        "second": match second {
          Some(value) => Json::string(value)
          None => Json::null()
        },
      })
    } else if c.op == "scale_factor" {
      let app = @testing_support.TestAppModel::new()
      let window = app.open_empty_window()
      let before = app.scale_factor(window)
      let viewport_before = app.viewport(window)
      app.simulate_scale_factor_change(window, 1.0)
      let after = app.scale_factor(window)
      let viewport_after = app.viewport(window)
      results[c.id] = Json::object({
        "before": Json::number(before),
        "after": Json::number(after),
        "viewport_unchanged": Json::boolean(viewport_before == viewport_after),
      })
    } else {
      abort("unknown app harness scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
