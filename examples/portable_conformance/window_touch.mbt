///|
#derive(FromJson)
struct WindowTouchCase {
  id : String
  op : String
}

///|
fn wt_phases(phases : Array[Int32]) -> Json {
  Json::array(phases.map(fn(code) { Json::number(code.to_double()) }))
}

///|
fn run_window_touch(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : WindowTouchCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "claimed_touch_drag" {
      let drag = @testing_support.TouchDragModel::new()
      drag.dispatch(@testing_support.TouchStarted, 10.0)
      drag.dispatch(@testing_support.TouchMoved, 30.0)
      drag.dispatch(@testing_support.TouchEnded, 40.0)
      let events : Array[Json] = []
      for event in drag.events() {
        events.push(
          Json::array([Json::number(event.0.to_double()), Json::number(event.1)]),
        )
      }
      results[c.id] = Json::object({ "events": Json::array(events) })
    } else if c.op == "back_gesture" {
      let back = @testing_support.BackGestureModel::new()
      let prevented = [
        back.dispatch_started(10.0),
        back.dispatch_started(80.0),
        back.dispatch_started(150.0),
      ]
      results[c.id] = Json::object({
        "prevented": Json::array(
          prevented.map(fn(value) { Json::boolean(value) }),
        ),
        "claims": Json::array(
          back.claims().map(fn(name) { Json::string(name) }),
        ),
      })
    } else if c.op == "long_press_claimed" {
      let rows : Array[Json] = []
      for
        response in [
          @testing_support.LongPressPreventDefault,
          @testing_support.LongPressStopPropagation,
          @testing_support.LongPressNone,
        ] {
        let model = @testing_support.LongPressModel::new(response)
        model.dispatch_touch(0.0, 1, @testing_support.TouchStarted, 0.0)
        model.fire_timers(501.0)
        let captured = model.is_captured()
        model.dispatch_touch(501.0, 1, @testing_support.TouchMoved, 2.0)
        model.dispatch_touch(501.0, 1, @testing_support.TouchEnded, 2.0)
        rows.push(
          Json::object({
            "captured": Json::boolean(captured),
            "phases": wt_phases(model.phases()),
            "cleared": Json::boolean(!model.is_captured()),
          }),
        )
      }
      results[c.id] = Json::object({ "responses": Json::array(rows) })
    } else if c.op == "stale_default_prevention" {
      let model = @testing_support.LongPressModel::new(
        @testing_support.LongPressNone,
      )
      model.dispatch_touch(0.0, 1, @testing_support.TouchStarted, 0.0)
      model.fire_timers(501.0)
      model.dispatch_touch(501.0, 1, @testing_support.TouchMoved, 2.0)
      results[c.id] = Json::object({
        "captured": Json::boolean(model.is_captured()),
        "phases": wt_phases(model.phases()),
      })
    } else if c.op == "resolved_touch" {
      let outcomes : Array[Json] = []
      for
        (phase, position) in [
          (@testing_support.TouchEnded, 0.0),
          (@testing_support.TouchCancelled, 0.0),
          (@testing_support.TouchMoved, 20.0),
        ] {
        let model = @testing_support.LongPressModel::new(
          @testing_support.LongPressPreventDefault,
        )
        model.dispatch_touch(0.0, 1, @testing_support.TouchStarted, 0.0)
        model.dispatch_touch(0.0, 1, phase, position)
        model.fire_timers(501.0)
        outcomes.push(wt_phases(model.phases()))
      }
      results[c.id] = Json::object({ "outcomes": Json::array(outcomes) })
    } else if c.op == "stale_long_press_timer" {
      let model = @testing_support.LongPressModel::new(
        @testing_support.LongPressPreventDefault,
      )
      model.dispatch_touch(0.0, 1, @testing_support.TouchStarted, 0.0)
      model.dispatch_touch(250.0, 1, @testing_support.TouchCancelled, 0.0)
      model.dispatch_touch(250.0, 2, @testing_support.TouchStarted, 10.0)
      model.fire_timers(501.0)
      let first : Array[Int32] = []
      let first_empty = model.phases().length() == 0
      ignore(first)
      model.fire_timers(751.0)
      results[c.id] = Json::object({
        "after_stale": Json::boolean(first_empty),
        "final": wt_phases(model.phases()),
      })
    } else {
      abort("unknown window touch scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
