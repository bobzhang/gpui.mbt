///|
#derive(FromJson)
struct GestureCase {
  id : String
  op : String
}

///|
fn gp(x : Double, y : Double) -> @gestures.GesturePoint {
  @gestures.gesture_point(x, y)
}

///|
fn gpoint_json(p : @gestures.GesturePoint) -> Json {
  Json::array([Json::number(p.x), Json::number(p.y)])
}

///|
fn gphase(phase : @gestures.GestureTouchPhase) -> String {
  match phase {
    @gestures.Started => "started"
    @gestures.Moved => "moved"
    @gestures.Ended => "ended"
    @gestures.Cancelled => "cancelled"
  }
}

///|
fn gaxis(axis : @gestures.GestureAxis?) -> String {
  match axis {
    Some(@gestures.Horizontal) => "horizontal"
    Some(@gestures.Vertical) => "vertical"
    None => "none"
  }
}

///|
fn gkind(gesture : @gestures.RecognizedGesture) -> String {
  match gesture {
    @gestures.RecognizedScroll(_, _, _) => "scroll"
    @gestures.RecognizedTap(_, _) => "tap"
    @gestures.RecognizedTouchDrag(_, _, _) => "touch-drag"
    @gestures.RecognizedLongPress(_, _, _) => "long-press"
  }
}

///|
fn gtouch(
  id : Int32,
  phase : @gestures.GestureTouchPhase,
  x : Double,
  y : Double,
) -> @gestures.GestureTouchEvent {
  @gestures.gesture_touch_event(id, phase, gp(x, y), None)
}

///|
fn gpredicted(
  id : Int32,
  phase : @gestures.GestureTouchPhase,
  x : Double,
  y : Double,
  px_ : Double,
  py_ : Double,
) -> @gestures.GestureTouchEvent {
  @gestures.gesture_touch_event(id, phase, gp(x, y), Some(gp(px_, py_)))
}

///|
fn run_gestures(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : GestureCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "ongoing_locks" {
      let scroll = @gestures.OngoingScroll::new()
      let first = scroll.filter_at(gp(10.0, 2.0), @gestures.Started, 0.0)
      let axis1 = gaxis(scroll.axis())
      let second = scroll.filter_at(gp(3.0, 2.0), @gestures.Moved, 1.0)
      results[c.id] = Json::object({
        "axis1": Json::string(axis1),
        "delta1": gpoint_json(first),
        "axis2": Json::string(gaxis(scroll.axis())),
        "delta2": gpoint_json(second),
      })
    } else if c.op == "ongoing_unlocks" {
      let scroll = @gestures.OngoingScroll::new()
      ignore(scroll.filter_at(gp(10.0, 2.0), @gestures.Started, 0.0))
      let second = scroll.filter_at(gp(2.0, 10.0), @gestures.Moved, 1.0)
      results[c.id] = Json::object({
        "axis": Json::string(gaxis(scroll.axis())),
        "delta": gpoint_json(second),
      })
    } else if c.op == "ongoing_timeout" {
      let scroll = @gestures.OngoingScroll::new()
      let first = scroll.filter_at(gp(10.0, 2.0), @gestures.Moved, 0.0)
      let first_axis = gaxis(scroll.axis())
      let second = scroll.filter_at(gp(2.0, 10.0), @gestures.Moved, 28.0)
      results[c.id] = Json::object({
        "first_axis": Json::string(first_axis),
        "first_delta": gpoint_json(first),
        "second_axis": Json::string(gaxis(scroll.axis())),
        "second_delta": gpoint_json(second),
      })
    } else if c.op == "ongoing_zero_ended" {
      let scroll = @gestures.OngoingScroll::new()
      ignore(scroll.filter_at(gp(10.0, 2.0), @gestures.Started, 0.0))
      ignore(scroll.filter_at(gp(0.0, 0.0), @gestures.Ended, 1.0))
      let axis_after_end = gaxis(scroll.axis())
      let third = scroll.filter_at(gp(2.0, 3.0), @gestures.Moved, 2.0)
      results[c.id] = Json::object({
        "axis_after_end": Json::string(axis_after_end),
        "axis": Json::string(gaxis(scroll.axis())),
        "delta": gpoint_json(third),
      })
    } else if c.op == "ongoing_zero_moved" {
      let scroll = @gestures.OngoingScroll::new()
      ignore(scroll.filter_at(gp(10.0, 2.0), @gestures.Started, 0.0))
      ignore(scroll.filter_at(gp(0.0, 0.0), @gestures.Moved, 28.0))
      let third = scroll.filter_at(gp(2.0, 10.0), @gestures.Moved, 28.0)
      results[c.id] = Json::object({
        "axis": Json::string(gaxis(scroll.axis())),
        "delta": gpoint_json(third),
      })
    } else if c.op == "ongoing_moved_only" {
      let scroll = @gestures.OngoingScroll::new()
      let first = scroll.filter_at(gp(10.0, 2.0), @gestures.Moved, 0.0)
      results[c.id] = Json::object({
        "axis": Json::string(gaxis(scroll.axis())),
        "delta": gpoint_json(first),
      })
    } else if c.op == "tap" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      let events : Array[Json] = []
      let first = recognizer.handle_event_at(
        gtouch(1, @gestures.Started, 10.0, 10.0),
        0.0,
      )
      let second = recognizer.handle_event_at(
        gtouch(1, @gestures.Moved, 12.0, 11.0),
        20.0,
      )
      let third = recognizer.handle_event_at(
        gtouch(1, @gestures.Ended, 12.0, 11.0),
        60.0,
      )
      let _ = first
      let _ = second
      for gesture in third {
        events.push(Json::string(gkind(gesture)))
      }
      let mut click_count = 0
      let mut position = Json::null()
      for gesture in third {
        match gesture {
          @gestures.RecognizedTap(pos, count) => {
            click_count = count
            position = gpoint_json(pos)
          }
          _ => ()
        }
      }
      results[c.id] = Json::object({
        "empty_before": Json::boolean(
          first.length() == 0 && second.length() == 0,
        ),
        "kinds": Json::array(events),
        "click_count": Json::number(click_count.to_double()),
        "position": position,
      })
    } else if c.op == "tap_count" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Started, 10.0, 10.0),
          0.0,
        ),
      )
      ignore(
        recognizer.handle_event_at(gtouch(1, @gestures.Ended, 10.0, 10.0), 40.0),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(2, @gestures.Started, 14.0, 10.0),
          200.0,
        ),
      )
      let second = recognizer.handle_event_at(
        gtouch(2, @gestures.Ended, 14.0, 10.0),
        240.0,
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(3, @gestures.Started, 14.0, 10.0),
          2240.0,
        ),
      )
      let third = recognizer.handle_event_at(
        gtouch(3, @gestures.Ended, 14.0, 10.0),
        2280.0,
      )
      let counts : Array[Json] = []
      for gesture in second {
        match gesture {
          @gestures.RecognizedTap(_, count) =>
            counts.push(Json::number(count.to_double()))
          _ => ()
        }
      }
      for gesture in third {
        match gesture {
          @gestures.RecognizedTap(_, count) =>
            counts.push(Json::number(count.to_double()))
          _ => ()
        }
      }
      results[c.id] = Json::object({ "counts": Json::array(counts) })
    } else if c.op == "beyond_slop_plain" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Started, 100.0, 100.0),
          0.0,
        ),
      )
      let first = recognizer.handle_event_at(
        gtouch(1, @gestures.Moved, 100.0, 120.0),
        16.0,
      )
      let second = recognizer.handle_event_at(
        gtouch(1, @gestures.Moved, 100.0, 135.0),
        32.0,
      )
      let third = recognizer.handle_event_at(
        gtouch(1, @gestures.Ended, 100.0, 135.0),
        48.0,
      )
      let describe = fn(events : Array[@gestures.RecognizedGesture]) {
        let rows : Array[Json] = []
        for gesture in events {
          match gesture {
            @gestures.RecognizedScroll(position, delta, phase) =>
              rows.push(
                Json::object({
                  "kind": Json::string("scroll"),
                  "phase": Json::string(gphase(phase)),
                  "position": gpoint_json(position),
                  "delta": gpoint_json(delta),
                }),
              )
            _ => ()
          }
        }
        Json::array(rows)
      }
      results[c.id] = Json::object({
        "first": describe(first),
        "second": describe(second),
        "third": describe(third),
      })
    } else if c.op == "pan_axis_lock" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Started, 100.0, 100.0),
          0.0,
        ),
      )
      let first = recognizer.handle_event_at(
        gtouch(1, @gestures.Moved, 104.0, 120.0),
        16.0,
      )
      let second = recognizer.handle_event_at(
        gtouch(1, @gestures.Moved, 134.0, 125.0),
        32.0,
      )
      let delta_of = fn(events : Array[@gestures.RecognizedGesture]) {
        match events {
          [@gestures.RecognizedScroll(_, delta, _)] => gpoint_json(delta)
          _ => Json::null()
        }
      }
      results[c.id] = Json::object({
        "first": delta_of(first),
        "second": delta_of(second),
      })
    } else if c.op == "pan_horizontal" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Started, 100.0, 100.0),
          0.0,
        ),
      )
      let first = recognizer.handle_event_at(
        gtouch(1, @gestures.Moved, 120.0, 104.0),
        16.0,
      )
      let delta = match first {
        [@gestures.RecognizedScroll(_, delta, _)] => delta
        _ => gp(0.0, 0.0)
      }
      results[c.id] = Json::object({ "delta": gpoint_json(delta) })
    } else if c.op == "predictions" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Started, 100.0, 100.0),
          0.0,
        ),
      )
      let first = recognizer.handle_event_at(
        gpredicted(1, @gestures.Moved, 100.0, 120.0, 106.0, 128.0),
        16.0,
      )
      let second = recognizer.handle_event_at(
        gpredicted(1, @gestures.Moved, 100.0, 130.0, 104.0, 134.0),
        32.0,
      )
      let third = recognizer.handle_event_at(
        gtouch(1, @gestures.Ended, 100.0, 130.0),
        120.0,
      )
      let delta_of = fn(events : Array[@gestures.RecognizedGesture]) {
        match events {
          [@gestures.RecognizedScroll(_, delta, _)] => gpoint_json(delta)
          _ => Json::null()
        }
      }
      let phase = match third {
        [@gestures.RecognizedScroll(_, _, phase)] => gphase(phase)
        _ => "none"
      }
      results[c.id] = Json::object({
        "first": delta_of(first),
        "second": delta_of(second),
        "phase": Json::string(phase),
        "momentum": Json::boolean(recognizer.has_momentum()),
        "release": delta_of(third),
      })
    } else if c.op == "no_false_reversals" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Started, 100.0, 100.0),
          0.0,
        ),
      )
      let deltas : Array[Json] = []
      let steps : Array[(Double, Double, Double, Double, Double)] = [
        (100.0, 120.0, 100.0, 130.0, 16.0),
        (100.0, 125.0, 100.0, 127.0, 32.0),
        (100.0, 125.0, 100.0, 126.0, 40.0),
        (100.0, 132.0, 100.0, 136.0, 48.0),
        (100.0, 124.0, 100.0, 140.0, 64.0),
      ]
      for step in steps {
        let (raw_x, raw_y, pred_x, pred_y, t) = step
        let events = recognizer.handle_event_at(
          gpredicted(1, @gestures.Moved, raw_x, raw_y, pred_x, pred_y),
          t,
        )
        for gesture in events {
          match gesture {
            @gestures.RecognizedScroll(_, delta, _) =>
              deltas.push(gpoint_json(delta))
            _ => ()
          }
        }
      }
      results[c.id] = Json::object({ "deltas": Json::array(deltas) })
    } else if c.op == "overshoot_folds" {
      let run = fn(use_prediction : Bool) -> (Double, Double, Bool, Bool) {
        let recognizer = @gestures.TouchGestureRecognizer::new(
          @gestures.GestureTuning::default(),
        )
        let mut total = 0.0
        let mut no_backward = true
        ignore(
          recognizer.handle_event_at(
            gtouch(1, @gestures.Started, 100.0, 500.0),
            0.0,
          ),
        )
        let drain = fn(
          events : Array[@gestures.RecognizedGesture],
          upward_only : Bool,
        ) {
          let mut total_delta = 0.0
          let mut backward = false
          for gesture in events {
            match gesture {
              @gestures.RecognizedScroll(_, delta, _) => {
                if upward_only && delta.y > 0.0 {
                  backward = true
                }
                total_delta += delta.y
              }
              _ => ()
            }
          }
          (total_delta, backward)
        }
        for step in 1..<=5 {
          let raw_y = 500.0 - step.to_double() * 40.0
          let event = if use_prediction {
            gpredicted(1, @gestures.Moved, 100.0, raw_y, 100.0, raw_y - 25.0)
          } else {
            gtouch(1, @gestures.Moved, 100.0, raw_y)
          }
          let events = recognizer.handle_event_at(
            event,
            step.to_double() * 16.0,
          )
          let (step_total, backward) = drain(events, use_prediction)
          total += step_total
          if backward {
            no_backward = false
          }
        }
        let released = recognizer.handle_event_at(
          gtouch(1, @gestures.Ended, 100.0, 300.0),
          90.0,
        )
        let (release_total, backward) = drain(released, use_prediction)
        total += release_total
        if backward {
          no_backward = false
        }
        let mut tick = 91.0
        while recognizer.has_momentum() {
          match recognizer.tick_momentum_at(tick) {
            Some(gesture) => {
              let (tick_total, tick_backward) = drain([gesture], use_prediction)
              total += tick_total
              if tick_backward {
                no_backward = false
              }
            }
            None => ()
          }
          tick += 16.0
        }
        (total, total, no_backward, use_prediction)
      }
      let (with_prediction, _, no_backward, _) = run(true)
      let (without_prediction, _, _, _) = run(false)
      results[c.id] = Json::object({
        "no_backward": Json::boolean(no_backward),
        "totals_close": Json::boolean(
          (with_prediction - without_prediction).abs() < 0.01,
        ),
      })
    } else if c.op == "fast_release" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Started, 100.0, 300.0),
          0.0,
        ),
      )
      for step in 1..<=5 {
        ignore(
          recognizer.handle_event_at(
            gtouch(1, @gestures.Moved, 100.0, 300.0 - step.to_double() * 20.0),
            step.to_double() * 16.0,
          ),
        )
      }
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Ended, 100.0, 200.0),
          96.0,
        ),
      )
      let momentum = recognizer.has_momentum()
      let first = recognizer.tick_momentum_at(112.0)
      let (phase, position, delta) = match first {
        Some(@gestures.RecognizedScroll(position, delta, phase)) =>
          (gphase(phase), gpoint_json(position), delta)
        _ => ("none", Json::null(), gp(0.0, 0.0))
      }
      let mut last_phase = "none"
      let mut ticks = 0
      let mut time = 112.0
      while recognizer.has_momentum() {
        time += 16.0
        ticks += 1
        match recognizer.tick_momentum_at(time) {
          Some(@gestures.RecognizedScroll(_, _, phase)) =>
            last_phase = gphase(phase)
          _ => ()
        }
      }
      results[c.id] = Json::object({
        "momentum": Json::boolean(momentum),
        "phase": Json::string(phase),
        "position": position,
        "dy_negative": Json::boolean(delta.y < 0.0),
        "dx_small": Json::boolean(delta.x.abs() < 0.001),
        "last_phase": Json::string(last_phase),
        "ticks_lt_1000": Json::boolean(ticks < 1000),
        "after_none": Json::boolean(recognizer.tick_momentum_at(time) is None),
      })
    } else if c.op == "diagonal_release" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Started, 100.0, 300.0),
          0.0,
        ),
      )
      let mut all_x_zero = true
      for step in 1..<=5 {
        let events = recognizer.handle_event_at(
          gtouch(
            1,
            @gestures.Moved,
            100.0 + step.to_double() * 3.0,
            300.0 - step.to_double() * 20.0,
          ),
          step.to_double() * 16.0,
        )
        for gesture in events {
          match gesture {
            @gestures.RecognizedScroll(_, delta, _) =>
              if delta.x != 0.0 {
                all_x_zero = false
              }
            _ => ()
          }
        }
      }
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Ended, 115.0, 200.0),
          96.0,
        ),
      )
      let momentum = recognizer.has_momentum()
      let mut dy_non_positive = true
      let mut time = 96.0
      while recognizer.has_momentum() {
        time += 16.0
        match recognizer.tick_momentum_at(time) {
          Some(@gestures.RecognizedScroll(_, delta, _)) =>
            if delta.x != 0.0 || delta.y > 0.0 {
              dy_non_positive = false
            }
          _ => ()
        }
      }
      results[c.id] = Json::object({
        "all_x_zero": Json::boolean(all_x_zero),
        "momentum": Json::boolean(momentum),
        "dy_non_positive": Json::boolean(dy_non_positive),
      })
    } else if c.op == "slow_release" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Started, 100.0, 300.0),
          0.0,
        ),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Moved, 100.0, 280.0),
          16.0,
        ),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Moved, 100.0, 279.0),
          500.0,
        ),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Ended, 100.0, 279.0),
          600.0,
        ),
      )
      results[c.id] = Json::object({
        "momentum": Json::boolean(recognizer.has_momentum()),
      })
    } else if c.op == "new_touch_interrupts" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Started, 100.0, 300.0),
          0.0,
        ),
      )
      for step in 1..<=3 {
        ignore(
          recognizer.handle_event_at(
            gtouch(1, @gestures.Moved, 100.0, 300.0 - step.to_double() * 33.0),
            step.to_double() * 16.0,
          ),
        )
      }
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Ended, 100.0, 200.0),
          64.0,
        ),
      )
      let momentum_before = recognizer.has_momentum()
      let events = recognizer.handle_event_at(
        gtouch(2, @gestures.Started, 100.0, 200.0),
        200.0,
      )
      let (closing_phase, closing_zero, opening_phase, opening_zero) = match
        events {
        [
          @gestures.RecognizedScroll(_, delta, phase),
          @gestures.RecognizedScroll(_, delta2, phase2),
        ] => (gphase(phase), delta.is_zero(), gphase(phase2), delta2.is_zero())
        _ => ("none", false, "none", false)
      }
      results[c.id] = Json::object({
        "momentum_before": Json::boolean(momentum_before),
        "momentum_after": Json::boolean(recognizer.has_momentum()),
        "closing_phase": Json::string(closing_phase),
        "closing_zero": Json::boolean(closing_zero),
        "opening_phase": Json::string(opening_phase),
        "opening_zero": Json::boolean(opening_zero),
      })
    } else if c.op == "catching_fling" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Started, 100.0, 300.0),
          0.0,
        ),
      )
      for step in 1..<=3 {
        ignore(
          recognizer.handle_event_at(
            gtouch(1, @gestures.Moved, 100.0, 300.0 - step.to_double() * 33.0),
            step.to_double() * 16.0,
          ),
        )
      }
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Ended, 100.0, 200.0),
          64.0,
        ),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(2, @gestures.Started, 100.0, 200.0),
          200.0,
        ),
      )
      let moved = recognizer.handle_event_at(
        gtouch(2, @gestures.Moved, 100.0, 197.0),
        216.0,
      )
      let (moved_phase, moved_delta) = match moved {
        [@gestures.RecognizedScroll(_, delta, phase)] =>
          (gphase(phase), gpoint_json(delta))
        _ => ("none", Json::null())
      }
      let ended = recognizer.handle_event_at(
        gtouch(2, @gestures.Ended, 100.0, 197.0),
        232.0,
      )
      let ended_phase = match ended {
        [@gestures.RecognizedScroll(_, _, phase)] => gphase(phase)
        _ => "none"
      }
      results[c.id] = Json::object({
        "moved_phase": Json::string(moved_phase),
        "moved_delta": moved_delta,
        "ended_phase": Json::string(ended_phase),
      })
    } else if c.op == "catching_axis" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Started, 300.0, 300.0),
          0.0,
        ),
      )
      for step in 1..<=3 {
        ignore(
          recognizer.handle_event_at(
            gtouch(1, @gestures.Moved, 300.0 - step.to_double() * 33.0, 300.0),
            step.to_double() * 16.0,
          ),
        )
      }
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Ended, 200.0, 300.0),
          64.0,
        ),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(2, @gestures.Started, 200.0, 300.0),
          200.0,
        ),
      )
      let first = recognizer.handle_event_at(
        gtouch(2, @gestures.Moved, 201.0, 280.0),
        216.0,
      )
      let second = recognizer.handle_event_at(
        gtouch(2, @gestures.Moved, 205.0, 260.0),
        232.0,
      )
      let delta_of = fn(events : Array[@gestures.RecognizedGesture]) {
        match events {
          [@gestures.RecognizedScroll(_, delta, _)] => gpoint_json(delta)
          _ => Json::null()
        }
      }
      results[c.id] = Json::object({
        "first": delta_of(first),
        "second": delta_of(second),
      })
    } else if c.op == "cancelled_pan" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Started, 100.0, 100.0),
          0.0,
        ),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Moved, 100.0, 150.0),
          16.0,
        ),
      )
      let cancelled = recognizer.handle_event_at(
        gtouch(1, @gestures.Cancelled, 100.0, 150.0),
        32.0,
      )
      let phase = match cancelled {
        [@gestures.RecognizedScroll(_, _, phase)] => gphase(phase)
        _ => "none"
      }
      let second = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        second.handle_event_at(gtouch(1, @gestures.Started, 100.0, 100.0), 0.0),
      )
      let tap_cancelled = second.handle_event_at(
        gtouch(1, @gestures.Cancelled, 100.0, 102.0),
        16.0,
      )
      results[c.id] = Json::object({
        "phase": Json::string(phase),
        "momentum": Json::boolean(recognizer.has_momentum()),
        "tap_cancelled_empty": Json::boolean(tap_cancelled.length() == 0),
      })
    } else if c.op == "concurrent_touches" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Started, 100.0, 100.0),
          0.0,
        ),
      )
      let started2 = recognizer.handle_event_at(
        gtouch(2, @gestures.Started, 200.0, 200.0),
        8.0,
      )
      let moved2 = recognizer.handle_event_at(
        gtouch(2, @gestures.Moved, 200.0, 300.0),
        16.0,
      )
      let ended2 = recognizer.handle_event_at(
        gtouch(2, @gestures.Ended, 200.0, 300.0),
        24.0,
      )
      let first = recognizer.handle_event_at(
        gtouch(1, @gestures.Moved, 100.0, 150.0),
        32.0,
      )
      let (phase, delta) = match first {
        [@gestures.RecognizedScroll(_, delta, phase)] =>
          (gphase(phase), gpoint_json(delta))
        _ => ("none", Json::null())
      }
      results[c.id] = Json::object({
        "ignored_empty": Json::boolean(
          started2.length() == 0 && moved2.length() == 0 && ended2.length() == 0,
        ),
        "phase": Json::string(phase),
        "delta": delta,
      })
    } else if c.op == "spline_table" {
      let samples = @gestures.friction_spline_samples()
      let mut increasing = true
      for index in 0..<samples.length() {
        if index + 1 < samples.length() && samples[index] >= samples[index + 1] {
          increasing = false
        }
      }
      let mut on_bezier = true
      for index in 0..<100 {
        let alpha = index.to_double() / 100.0
        let mut lower = 0.0
        let mut upper = 1.0
        for _ in 0..<50 {
          let middle = (lower + upper) / 2.0
          let (time, _) = @gestures.friction_bezier_time_and_position(middle)
          if time > alpha {
            upper = middle
          } else {
            lower = middle
          }
        }
        let (time, position) = @gestures.friction_bezier_time_and_position(
          (lower + upper) / 2.0,
        )
        if (time - alpha).abs() >= 0.0001 ||
          (position - samples[index]).abs() >= 0.001 {
          on_bezier = false
        }
      }
      results[c.id] = Json::object({
        "first_small": Json::boolean(samples[0].abs() < 0.0001),
        "last_one": Json::boolean(samples[100] == 1.0),
        "strictly_increasing": Json::boolean(increasing),
        "on_bezier": Json::boolean(on_bezier),
      })
    } else if c.op == "fling_curves" {
      let describe = fn(physics : @gestures.GestureScrollPhysics) {
        let slow = physics.fling_duration(500.0)
        let fast = physics.fling_duration(4000.0)
        let halfway = physics.fling_distance(4000.0, fast / 2.0)
        let total = physics.fling_distance(4000.0, fast)
        Json::object({
          "slow_positive": Json::boolean(slow > 0.0),
          "fast_gt_slow": Json::boolean(fast > slow),
          "half_between": Json::boolean(halfway > 0.0 && halfway < total),
          "clamp": Json::boolean(
            physics.fling_distance(4000.0, fast * 2.0) == total,
          ),
          "faster_further": Json::boolean(
            total > physics.fling_distance(500.0, slow),
          ),
        })
      }
      results[c.id] = Json::object({
        "ios": describe(@gestures.GestureScrollPhysics::ios()),
        "android": describe(@gestures.GestureScrollPhysics::android()),
      })
    } else if c.op == "frame_rate_independent" {
      let total_with_tick = fn(tick : Double) {
        let tuning = @gestures.GestureTuning::default().with_scroll_physics(
          @gestures.GestureScrollPhysics::android(),
        )
        let recognizer = @gestures.TouchGestureRecognizer::new(tuning)
        ignore(
          recognizer.handle_event_at(
            gtouch(1, @gestures.Started, 100.0, 500.0),
            0.0,
          ),
        )
        for step in 1..<=3 {
          ignore(
            recognizer.handle_event_at(
              gtouch(1, @gestures.Moved, 100.0, 500.0 - step.to_double() * 40.0),
              step.to_double() * 16.0,
            ),
          )
        }
        ignore(
          recognizer.handle_event_at(
            gtouch(1, @gestures.Ended, 100.0, 380.0),
            64.0,
          ),
        )
        let mut total = 0.0
        let mut time = 64.0
        while recognizer.has_momentum() {
          time += tick
          match recognizer.tick_momentum_at(time) {
            Some(@gestures.RecognizedScroll(_, delta, _)) => total += delta.y
            _ => ()
          }
        }
        total
      }
      let smooth = total_with_tick(16.0)
      let stalled = total_with_tick(10000.0)
      results[c.id] = Json::object({
        "close": Json::boolean((smooth - stalled).abs() < 0.01),
      })
    } else if c.op == "flick_velocity" {
      let tracker = @gestures.GestureVelocityTracker::new()
      for step in 0..<=6 {
        let t = step.to_double() * 0.016
        tracker.push(step.to_double() * 16.0, gp(0.0, 1000.0 * t * t))
      }
      let velocity = tracker.velocity()
      results[c.id] = Json::object({
        "close": Json::boolean((velocity.y - 192.0).abs() < 1.0),
        "x_zero": Json::boolean(velocity.x == 0.0),
      })
    } else if c.op == "velocity_pause" {
      let tracker = @gestures.GestureVelocityTracker::new()
      tracker.push(0.0, gp(0.0, 0.0))
      tracker.push(16.0, gp(0.0, 50.0))
      tracker.push(80.0, gp(0.0, 52.0))
      tracker.push(96.0, gp(0.0, 54.0))
      let velocity = tracker.velocity()
      results[c.id] = Json::object({
        "vy_lt_200": Json::boolean(velocity.y < 200.0),
      })
    } else if c.op == "claimed_touch_drag" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Started, 10.0, 20.0),
          0.0,
        ),
      )
      let offer = recognizer.offer_touch_drag(1)
      recognizer.resolve_touch_drag(true)
      let (started_phase, started_start) = match offer {
        Some(@gestures.RecognizedTouchDrag(start, _, phase)) =>
          (gphase(phase), gpoint_json(start))
        _ => ("none", Json::null())
      }
      let moved = recognizer.handle_event_at(
        gtouch(1, @gestures.Moved, 40.0, 50.0),
        10.0,
      )
      let (moved_phase, moved_position) = match moved {
        [@gestures.RecognizedTouchDrag(_, position, phase)] =>
          (gphase(phase), gpoint_json(position))
        _ => ("none", Json::null())
      }
      let ended = recognizer.handle_event_at(
        gtouch(1, @gestures.Ended, 45.0, 55.0),
        20.0,
      )
      let (ended_phase, ended_position) = match ended {
        [@gestures.RecognizedTouchDrag(_, position, phase)] =>
          (gphase(phase), gpoint_json(position))
        _ => ("none", Json::null())
      }
      results[c.id] = Json::object({
        "started_phase": Json::string(started_phase),
        "started_start": started_start,
        "moved_phase": Json::string(moved_phase),
        "moved_position": moved_position,
        "ended_phase": Json::string(ended_phase),
        "ended_position": ended_position,
      })
    } else if c.op == "unclaimed_touch_drag" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        recognizer.handle_event_at(gtouch(1, @gestures.Started, 0.0, 0.0), 0.0),
      )
      let offered = recognizer.offer_touch_drag(1) is Some(_)
      recognizer.resolve_touch_drag(false)
      let moved = recognizer.handle_event_at(
        gtouch(1, @gestures.Moved, 20.0, 0.0),
        10.0,
      )
      let started = match moved {
        [@gestures.RecognizedScroll(_, _, @gestures.Started)] => true
        _ => false
      }
      results[c.id] = Json::object({
        "offered": Json::boolean(offered),
        "scroll_started": Json::boolean(started),
      })
    } else if c.op == "claimed_long_press" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Started, 10.0, 20.0),
          0.0,
        ),
      )
      let offer = recognizer.offer_long_press(1)
      recognizer.resolve_long_press(true)
      let (started_phase, started_start) = match offer {
        Some(@gestures.RecognizedLongPress(start, _, phase)) =>
          (gphase(phase), gpoint_json(start))
        _ => ("none", Json::null())
      }
      let moved = recognizer.handle_event_at(
        gtouch(1, @gestures.Moved, 12.0, 21.0),
        510.0,
      )
      let moved_phase = match moved {
        [@gestures.RecognizedLongPress(_, _, phase)] => gphase(phase)
        _ => "none"
      }
      let ended = recognizer.handle_event_at(
        gtouch(1, @gestures.Ended, 12.0, 21.0),
        520.0,
      )
      let ended_phase = match ended {
        [@gestures.RecognizedLongPress(_, _, phase)] => gphase(phase)
        _ => "none"
      }
      results[c.id] = Json::object({
        "started_phase": Json::string(started_phase),
        "started_start": started_start,
        "moved_phase": Json::string(moved_phase),
        "ended_phase": Json::string(ended_phase),
      })
    } else if c.op == "unclaimed_long_press_tap" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        recognizer.handle_event_at(
          gtouch(1, @gestures.Started, 10.0, 20.0),
          0.0,
        ),
      )
      let offered = recognizer.offer_long_press(1) is Some(_)
      recognizer.resolve_long_press(false)
      let ended = recognizer.handle_event_at(
        gtouch(1, @gestures.Ended, 10.0, 20.0),
        510.0,
      )
      let tap = match ended {
        [@gestures.RecognizedTap(_, _)] => true
        _ => false
      }
      results[c.id] = Json::object({
        "offered": Json::boolean(offered),
        "tap": Json::boolean(tap),
      })
    } else if c.op == "unclaimed_long_press_pan" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      ignore(
        recognizer.handle_event_at(gtouch(1, @gestures.Started, 0.0, 0.0), 0.0),
      )
      let offered = recognizer.offer_long_press(1) is Some(_)
      recognizer.resolve_long_press(false)
      let moved = recognizer.handle_event_at(
        gtouch(1, @gestures.Moved, 20.0, 0.0),
        510.0,
      )
      let started = match moved {
        [@gestures.RecognizedScroll(_, _, @gestures.Started)] => true
        _ => false
      }
      results[c.id] = Json::object({
        "offered": Json::boolean(offered),
        "scroll_started": Json::boolean(started),
      })
    } else if c.op == "offer_one_shot" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      recognizer.handle_event(gtouch(1, @gestures.Started, 0.0, 0.0))
      let other_moved = recognizer.handle_event_at(
        gtouch(2, @gestures.Moved, 20.0, 0.0),
        0.0,
      )
      let other_offer = recognizer.offer_long_press(2) is None
      let first = recognizer.offer_long_press(1) is Some(_)
      let second = recognizer.offer_long_press(1) is None
      results[c.id] = Json::object({
        "other_moved_empty": Json::boolean(other_moved.length() == 0),
        "other_offer_none": Json::boolean(other_offer),
        "first_some": Json::boolean(first),
        "second_none": Json::boolean(second),
      })
    } else if c.op == "offer_after_resolve" {
      let phases = [@gestures.Ended, @gestures.Cancelled, @gestures.Moved]
      let all_none = fn() {
        let mut result = true
        for phase in phases {
          let recognizer = @gestures.TouchGestureRecognizer::new(
            @gestures.GestureTuning::default(),
          )
          ignore(
            recognizer.handle_event_at(
              gtouch(1, @gestures.Started, 0.0, 0.0),
              0.0,
            ),
          )
          let position = match phase {
            @gestures.Moved => 20.0
            _ => 0.0
          }
          ignore(
            recognizer.handle_event_at(gtouch(1, phase, position, 0.0), 10.0),
          )
          if recognizer.offer_long_press(1) is Some(_) {
            result = false
          }
        }
        result
      }
      results[c.id] = Json::object({ "all_none": Json::boolean(all_none()) })
    } else if c.op == "claimed_long_press_cancelled" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      recognizer.handle_event(gtouch(1, @gestures.Started, 4.0, 5.0))
      let offered = recognizer.offer_long_press(1) is Some(_)
      recognizer.resolve_long_press(true)
      let other = recognizer.handle_event_at(
        gtouch(2, @gestures.Cancelled, 9.0, 9.0),
        0.0,
      )
      let cancelled = recognizer.handle_event_at(
        gtouch(1, @gestures.Cancelled, 6.0, 7.0),
        0.0,
      )
      let (phase, start, position) = match cancelled {
        [@gestures.RecognizedLongPress(start, position, phase)] =>
          (gphase(phase), gpoint_json(start), gpoint_json(position))
        _ => ("none", Json::null(), Json::null())
      }
      results[c.id] = Json::object({
        "offered": Json::boolean(offered),
        "other_empty": Json::boolean(other.length() == 0),
        "phase": Json::string(phase),
        "start": start,
        "position": position,
      })
    } else if c.op == "unrelated_touch" {
      let phases = [@gestures.Ended, @gestures.Cancelled]
      let mut other_empty = true
      let mut offer_some = true
      for phase in phases {
        let recognizer = @gestures.TouchGestureRecognizer::new(
          @gestures.GestureTuning::default(),
        )
        recognizer.handle_event(gtouch(1, @gestures.Started, 4.0, 5.0))
        if recognizer.handle_event_at(gtouch(2, phase, 9.0, 9.0), 0.0).length() !=
          0 {
          other_empty = false
        }
        if recognizer.offer_long_press(1) is None {
          offer_some = false
        }
      }
      results[c.id] = Json::object({
        "other_empty": Json::boolean(other_empty),
        "offer_some": Json::boolean(offer_some),
      })
    } else if c.op == "completed_touch_id" {
      let recognizer = @gestures.TouchGestureRecognizer::new(
        @gestures.GestureTuning::default(),
      )
      recognizer.handle_event(gtouch(1, @gestures.Started, 0.0, 0.0))
      recognizer.handle_event(gtouch(1, @gestures.Cancelled, 0.0, 0.0))
      recognizer.handle_event(gtouch(2, @gestures.Started, 5.0, 5.0))
      results[c.id] = Json::object({
        "completed_none": Json::boolean(recognizer.offer_long_press(1) is None),
        "replacement_some": Json::boolean(
          recognizer.offer_long_press(2) is Some(_),
        ),
      })
    } else {
      abort("unknown gestures scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
