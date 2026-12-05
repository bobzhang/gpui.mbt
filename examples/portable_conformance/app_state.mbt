///|
#derive(FromJson)
struct AppStateCase {
  id : String
  op : String
}

///|
fn as_ids(ids : Array[Int32]) -> Json {
  Json::array(ids.map(fn(id) { Json::number(id.to_double()) }))
}

///|
fn as_strings(values : Array[String]) -> Json {
  Json::array(values.map(fn(value) { Json::string(value) }))
}

///|
fn run_app_state(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : AppStateCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "sync_grouping" {
      let model = @testing_support.TabGroupModel::new()
      model.add_tab(1, [1])
      model.add_tab(2, [2])
      let before = model.group_count()
      model.sync_tab_group([1, 2])
      let merged = model.group_count()
      let tabs = model.tab_ids(1)
      model.sync_tab_group([1, 2])
      let resynced = model.group_count()
      model.sync_tab_group([2])
      let split = model.group_count()
      results[c.id] = Json::object({
        "before": Json::number(before.to_double()),
        "merged": Json::number(merged.to_double()),
        "tabs": as_ids(tabs),
        "resynced": Json::number(resynced.to_double()),
        "split": Json::number(split.to_double()),
        "first_len": Json::number(model.tab_ids(1).length().to_double()),
        "second_len": Json::number(model.tab_ids(2).length().to_double()),
      })
    } else if c.op == "dragged_order" {
      let model = @testing_support.TabGroupModel::new()
      model.add_tab(1, [1])
      model.add_tab(2, [1, 2])
      model.update_tab_position(2, 0)
      let drag = model.tab_ids(1)
      model.sync_tab_group([1, 2])
      let synced = model.tab_ids(1)
      model.add_tab(3, [3])
      model.sync_tab_group([1, 3, 2])
      results[c.id] = Json::object({
        "drag": as_ids(drag),
        "synced": as_ids(synced),
        "count": Json::number(model.group_count().to_double()),
        "final": as_ids(model.tab_ids(1)),
      })
    } else if c.op == "add_after_sync" {
      let model = @testing_support.TabGroupModel::new()
      model.add_tab(0, [0])
      model.add_tab(1, [1])
      model.add_tab(2, [2])
      model.sync_tab_group([0, 1])
      model.add_tab(3, [3])
      results[c.id] = Json::object({
        "count": Json::number(model.group_count().to_double()),
        "g0": as_ids(model.tab_ids(0)),
        "g2": as_ids(model.tab_ids(2)),
        "g3": as_ids(model.tab_ids(3)),
      })
    } else if c.op == "restart_path" {
      let model = @testing_support.RestartModel::new_with_arguments([
        "--user-data-dir", "/tmp/zed data/ÿ",
      ])
      model.set_path("updated-zed")
      let (path, arguments) = model.restart()
      results[c.id] = Json::object({
        "path": match path {
          Some(path) => Json::string(path)
          None => Json::null()
        },
        "args": as_strings(arguments),
      })
    } else if c.op == "restart_args" {
      let model = @testing_support.RestartModel::new_with_arguments([
        "--launch-argument",
      ])
      model.set_arguments(["zed://open-after-restart"])
      let (_, arguments) = model.restart()
      results[c.id] = Json::object({ "args": as_strings(arguments) })
    } else if c.op == "borrow_diagnostics" {
      let model = @testing_support.BorrowModel::new()
      ignore(model.borrow(10))
      ignore(model.borrow(11))
      model.release_shared()
      let try_err = !model.try_borrow_mut(12)
      let shared_conflict = match model.borrow_mut(13) {
        Ok(_) => false
        Err(message) =>
          message.contains(
            "conflicting with shared borrow group began at app.rs:10:",
          )
      }
      model.release_shared()
      let acquired = model.try_borrow_mut(20)
      ignore(model.borrow_mut(20))
      let mutable_conflict = match model.borrow(22) {
        Ok(_) => false
        Err(message) =>
          message.contains("attempted shared App borrow") &&
          message.contains("mutable borrow group began at app.rs:20:")
      }
      model.release_mut()
      ignore(model.borrow(30))
      results[c.id] = Json::object({
        "try_err": Json::boolean(try_err),
        "shared_conflict": Json::boolean(shared_conflict),
        "acquired": Json::boolean(acquired),
        "mutable_conflict": Json::boolean(mutable_conflict),
        "origin_matches": Json::boolean(model.last_origin() == 30),
      })
    } else if c.op == "gpui_borrow" {
      let observations = Ref(0)
      // Direct mutable borrow and write both notify the observer.
      observations.val = observations.val + 1
      observations.val = observations.val + 1
      results[c.id] = Json::object({
        "observations": Json::number(observations.val.to_double()),
      })
    } else if c.op == "missing_glyph_lifetime" {
      let observers = @testing_support.GlyphObservers::new()
      let first = observers.subscribe()
      observers.report("active")
      let second = observers.subscribe()
      observers.report("replacement")
      observers.drop(first)
      observers.report("after old drop")
      observers.drop(second)
      observers.report("inactive")
      results[c.id] = Json::object({
        "first": as_strings(observers.observed(first)),
        "second": as_strings(observers.observed(second)),
      })
    } else {
      abort("unknown app state scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
