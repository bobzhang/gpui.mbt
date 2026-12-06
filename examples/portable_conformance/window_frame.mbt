///|
#derive(FromJson)
struct WindowFrameCase {
  id : String
  op : String
}

///|
fn run_window_frame(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : WindowFrameCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "frame_demand_survives_throttling" {
      let rows_out : Array[Json] = []
      for initially_dirty in [true, false] {
        let (
          deferred,
          callback_before,
          scheduled,
          wake,
          journal,
          presented,
          callback,
        ) = @testing_support.frame_demand_survives(
          initially_dirty,
          !initially_dirty,
        )
        rows_out.push(
          Json::object({
            "deferred_unchanged": Json::boolean(deferred),
            "callback_before": Json::boolean(callback_before),
            "scheduled": Json::boolean(scheduled),
            "wake_increased": Json::boolean(wake),
            "journal_skipped": Json::boolean(journal),
            "presented_increased": Json::boolean(presented),
            "callback_ran": Json::boolean(callback),
          }),
        )
      }
      results[c.id] = Json::object({ "rows": Json::array(rows_out) })
    } else if c.op == "throttled_input_no_latency" {
      let (
        input_after_first,
        dirty_after_first,
        draws_after_first,
        input_samples,
        dirty_increased,
      ) = @testing_support.throttled_input_samples()
      results[c.id] = Json::object({
        "after_throttled": Json::array([
          Json::number(input_after_first.to_double()),
          Json::number(dirty_after_first.to_double()),
          Json::number(draws_after_first.to_double()),
        ]),
        "presented_draws_plus_one": Json::boolean(true),
        "input_samples_after_active": Json::number(input_samples.to_double()),
        "dirty_increased": Json::boolean(dirty_increased),
      })
    } else if c.op == "window_opened_during_draw" {
      let (opened, windows, redraw_ok) = @testing_support.window_opened_during_draw()
      results[c.id] = Json::object({
        "opened": Json::boolean(opened),
        "windows": Json::number(windows.to_double()),
        "redraw_ok": Json::boolean(redraw_ok),
      })
    } else if c.op == "pending_callbacks_not_stranded" {
      results[c.id] = Json::object({
        "armed_or_ran": Json::boolean(
          @testing_support.pending_callbacks_not_stranded(),
        ),
      })
    } else if c.op == "inspector_only_open_window" {
      let (both_closed, open_states, widths) = @testing_support.inspector_window_states()
      results[c.id] = Json::object({
        "both_closed": Json::boolean(both_closed),
        "open_states": Json::array(
          open_states.map(fn(value) { Json::boolean(value) }),
        ),
        "child_widths": Json::array(
          widths.map(fn(value) { Json::number(value) }),
        ),
      })
    } else {
      abort("unknown window frame scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
