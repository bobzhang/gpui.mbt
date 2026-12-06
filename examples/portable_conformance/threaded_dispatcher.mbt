///|
#derive(FromJson)
struct ThreadedDispatcherCase {
  id : String
  op : String
}

///|
fn run_threaded_dispatcher(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : ThreadedDispatcherCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "idle_tracks_queued_work" {
      let model = @testing_support.DispatcherModel::new()
      let idle_initial = model.is_idle()
      model.spawn_foreground()
      let idle_spawned = model.is_idle()
      model.run_until_idle()
      let idle_drained = model.is_idle()
      model.arm_timer()
      let idle_timer = model.is_idle()
      let _ = model.cancel_timers()
      model.run_until_idle()
      results[c.id] = Json::object({
        "sequence": Json::array([
          Json::boolean(idle_initial),
          Json::boolean(idle_spawned),
          Json::boolean(idle_drained),
          Json::boolean(idle_timer),
          Json::boolean(model.is_idle()),
        ]),
      })
    } else if c.op == "run_ready_does_not_wait" {
      let model = @testing_support.DispatcherModel::new()
      model.spawn_foreground_with_background_dep()
      let ran = model.run_ready_main_tasks()
      let completed_early = model.completed()
      model.run_until_idle()
      results[c.id] = Json::object({
        "ran": Json::boolean(ran),
        "completed_early": Json::boolean(completed_early),
        "completed_after_idle": Json::boolean(model.completed()),
      })
    } else if c.op == "run_until_idle_handoffs" {
      let model = @testing_support.DispatcherModel::new()
      model.spawn_foreground_with_background_dep()
      model.run_until_idle()
      results[c.id] = Json::object({
        "completed": Json::boolean(model.completed()),
      })
    } else if c.op == "run_until_external_wake" {
      let model = @testing_support.DispatcherModel::new()
      model.spawn_foreground()
      model.run_until_ready()
      results[c.id] = Json::object({
        "completed": Json::boolean(model.completed()),
      })
    } else if c.op == "run_until_readiness" {
      let model = @testing_support.DispatcherModel::new()
      model.spawn_foreground()
      model.mark_requeueing()
      model.run_until_ready()
      results[c.id] = Json::object({
        "iterations": Json::number(model.iterations().to_double()),
        "completed": Json::boolean(model.completed()),
      })
    } else if c.op == "requeue_batches" {
      let model = @testing_support.DispatcherModel::new()
      model.spawn_foreground()
      model.mark_requeueing()
      let first = model.run_ready_main_tasks()
      let first_count = model.iterations()
      let second = model.run_ready_main_tasks()
      results[c.id] = Json::object({
        "first": Json::boolean(first),
        "first_count": Json::number(first_count.to_double()),
        "second": Json::boolean(second),
        "second_count": Json::number(model.iterations().to_double()),
      })
    } else if c.op == "timers_fire" {
      let model = @testing_support.DispatcherModel::new()
      model.arm_timer()
      model.advance_past_timer()
      results[c.id] = Json::object({
        "fired": Json::boolean(model.timer_fired()),
      })
    } else if c.op == "cancel_timers_wakes" {
      let model = @testing_support.DispatcherModel::new()
      model.arm_timer()
      model.run_until_idle()
      let first_cancel = model.cancel_timers()
      model.run_until_idle()
      let fired = model.timer_fired()
      let second_cancel = model.cancel_timers()
      results[c.id] = Json::object({
        "first_cancel": Json::number(first_cancel.to_double()),
        "fired": Json::boolean(fired),
        "second_cancel": Json::number(second_cancel.to_double()),
      })
    } else {
      abort("unknown threaded dispatcher scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
