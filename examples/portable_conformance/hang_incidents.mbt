///|
fn hpoll(start : Double, end : Double) -> @diagnostics.HangEvent {
  @diagnostics.HangTaskPoll(start, end)
}

///|
fn hinput(
  kind : String,
  start : Double,
  end : Double,
  caused_invalidation : Bool,
) -> @diagnostics.HangEvent {
  @diagnostics.HangInput(kind, start, end, caused_invalidation)
}

///|
fn hframe(
  window_id : Int32,
  dirty_at : Double?,
  draw_start : Double,
  draw_end : Double,
  refresh_interval : Double?,
  signal_at : Double?,
) -> @diagnostics.HangFrameTiming {
  @diagnostics.hang_frame_timing(
    window_id, dirty_at, 1L, draw_start, draw_end, refresh_interval, signal_at,
  )
}

///|
fn hpresent(
  window_id : Int32,
  start : Double,
  end : Double,
) -> @diagnostics.HangPresentTiming {
  @diagnostics.hang_present_timing(window_id, start, end)
}

///|
fn hboundary_presented(
  frame : @diagnostics.HangFrameTiming,
  presentation : @diagnostics.HangPresentTiming,
) -> @diagnostics.HangBoundary {
  @diagnostics.HangPresented(frame, presentation)
}

///|
fn hsnapshot(
  interval_start : Double,
  boundary : @diagnostics.HangBoundary,
  events : Array[@diagnostics.HangEvent],
  small_polls : Array[@diagnostics.HangSmallPoll],
  dropped : Int64,
  discontinuous : Bool,
) -> @diagnostics.HangSnapshot {
  @diagnostics.hang_snapshot(
    interval_start, boundary, events, small_polls, dropped, discontinuous,
  )
}

///|
fn hserialized_json(serialized : @diagnostics.SerializedHangIncident) -> Json {
  let contributors : Array[Json] = []
  for contributor in serialized.contributors() {
    match contributor {
      @diagnostics.SerializedTaskPoll(start, duration, depth) =>
        contributors.push(
          Json::object({
            "kind": Json::string("task_poll"),
            "start": Json::number(start),
            "duration": Json::number(duration),
            "depth": Json::number(depth.to_double()),
          }),
        )
      @diagnostics.SerializedAction(name, start, duration, depth) =>
        contributors.push(
          Json::object({
            "kind": Json::string("action"),
            "name": Json::string(name),
            "start": Json::number(start),
            "duration": Json::number(duration),
            "depth": Json::number(depth.to_double()),
          }),
        )
      @diagnostics.SerializedInput(kind, start, duration, invalidated, depth) =>
        contributors.push(
          Json::object({
            "kind": Json::string("input"),
            "input_kind": Json::string(kind),
            "start": Json::number(start),
            "duration": Json::number(duration),
            "caused_invalidation": Json::boolean(invalidated),
            "depth": Json::number(depth.to_double()),
          }),
        )
      @diagnostics.SerializedDraw(
        window_id,
        start,
        duration,
        dirty,
        invalidations,
        depth,
      ) =>
        contributors.push(
          Json::object({
            "kind": Json::string("draw"),
            "window_id": Json::number(window_id.to_double()),
            "start": Json::number(start),
            "duration": Json::number(duration),
            "dirty_to_draw": match dirty {
              Some(value) => Json::number(value)
              None => Json::null()
            },
            "invalidations": Json::number(invalidations.to_double()),
            "depth": Json::number(depth.to_double()),
          }),
        )
      @diagnostics.SerializedPresent(window_id, start, duration, depth) =>
        contributors.push(
          Json::object({
            "kind": Json::string("present"),
            "window_id": Json::number(window_id.to_double()),
            "start": Json::number(start),
            "duration": Json::number(duration),
            "depth": Json::number(depth.to_double()),
          }),
        )
    }
  }
  Json::object({
    "phase": Json::string(serialized.phase()),
    "trigger": Json::string(serialized.trigger().as_str()),
    "during_active_use": Json::boolean(serialized.during_active_use()),
    "start_ms": Json::number(serialized.start_ms()),
    "active_ms": Json::number(serialized.active_ms()),
    "stall_ms": Json::number(serialized.stall_ms()),
    "dirty_to_present_ms": match serialized.dirty_to_present_ms() {
      Some(value) => Json::number(value)
      None => Json::null()
    },
    "sealed_by": Json::string(serialized.sealed_by()),
    "busy_fraction": Json::number(serialized.busy_fraction()),
    "event_count": Json::number(serialized.event_count().to_double()),
    "small_poll_count": Json::number(serialized.small_poll_count().to_double()),
    "small_poll_total_ms": Json::number(serialized.small_poll_total_ms()),
    "dropped_events": Json::number(serialized.dropped_events().to_double()),
    "journal_discontinuous": Json::boolean(serialized.journal_discontinuous()),
    "contributors": Json::array(contributors),
    "contributors_elided": Json::number(
      serialized.contributors_elided().to_double(),
    ),
  })
}

///|
#derive(FromJson)
struct HangCase {
  id : String
  op : String
}

///|
fn run_hang_incidents(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : HangCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    let base = 1000.0
    if c.op == "serialized_presented" {
      let frame = hframe(
        0xF1E1D,
        Some(base + 100.0),
        base + 350.0,
        base + 380.0,
        None,
        None,
      )
      let presentation = hpresent(0xF1E1D, base + 380.0, base + 400.0)
      let snapshot = hsnapshot(
        base + 150.0,
        hboundary_presented(frame, presentation),
        [
          hpoll(base + 150.0, base + 300.0),
          @diagnostics.HangAction(
            "test::SlowAction",
            base + 300.0,
            base + 340.0,
          ),
          hinput("test", base + 340.0, base + 345.0, false),
          @diagnostics.HangPresent(presentation),
        ],
        [@diagnostics.hang_small_poll(2L, 1.0, base + 105.0, base + 145.0)],
        0L,
        false,
      )
      let incident = match @diagnostics.hang_detect(snapshot, 10.0, 10.0) {
        Some(incident) => incident
        None => abort("expected an incident")
      }
      let serialized = @diagnostics.hang_serialize(
        base,
        incident,
        1,
        Some(base + 50.0),
      )
      results[c.id] = hserialized_json(serialized)
    } else if c.op == "serialized_idle" {
      let snapshot = hsnapshot(
        base + 200.0,
        @diagnostics.HangIdle(base + 260.0),
        [hpoll(base + 200.0, base + 260.0)],
        [],
        0L,
        false,
      )
      let incident = match @diagnostics.hang_detect(snapshot, 10.0, 10.0) {
        Some(incident) => incident
        None => abort("expected an incident")
      }
      results[c.id] = hserialized_json(
        @diagnostics.hang_serialize(base, incident, 8, None),
      )
    } else if c.op == "phase" {
      let snapshot = hsnapshot(
        base + 500.0,
        @diagnostics.HangIdle(base + 600.0),
        [hpoll(base + 500.0, base + 600.0)],
        [],
        0L,
        false,
      )
      let incident = match @diagnostics.hang_detect(snapshot, 10.0, 10.0) {
        Some(incident) => incident
        None => abort("expected an incident")
      }
      let phase = fn(first_present : Double?) {
        @diagnostics.hang_serialize(base, incident, 8, first_present).phase()
      }
      results[c.id] = Json::object({
        "none": Json::string(phase(None)),
        "after": Json::string(phase(Some(base + 700.0))),
        "equal": Json::string(phase(Some(base + 500.0))),
        "before": Json::string(phase(Some(base + 100.0))),
      })
    } else if c.op == "busy_excludes_small_polls" {
      let snapshot = hsnapshot(
        base,
        @diagnostics.HangIdle(base + 1000.0),
        [hpoll(base + 900.0, base + 950.0)],
        [@diagnostics.hang_small_poll(500L, 400.0, base, base + 800.0)],
        0L,
        false,
      )
      let incident = match @diagnostics.hang_detect(snapshot, 10.0, 10.0) {
        Some(incident) => incident
        None => abort("expected an incident")
      }
      results[c.id] = Json::object({
        "busy": Json::number(
          @diagnostics.hang_serialize(base, incident, 8, None).busy_fraction(),
        ),
      })
    } else if c.op == "small_work_over_budget" {
      let frame = hframe(
        0xB0D6E7,
        Some(base),
        base + 140.0,
        base + 145.0,
        None,
        Some(base),
      )
      let presentation = hpresent(0xB0D6E7, base + 145.0, base + 150.0)
      let snapshot = hsnapshot(
        base,
        hboundary_presented(frame, presentation),
        [
          hpoll(base, base + 5.0),
          hpoll(base + 5.0, base + 13.0),
          hpoll(base + 13.0, base + 18.0),
        ],
        [],
        0L,
        false,
      )
      let incident = match @diagnostics.hang_detect(snapshot, 10.0, 10.0) {
        Some(incident) => incident
        None => abort("expected an incident")
      }
      let contributors = incident.contributors()
      let serialized = @diagnostics.hang_serialize(
        base,
        incident,
        8,
        Some(base),
      )
      results[c.id] = Json::object({
        "trigger": Json::string(incident.trigger().as_str()),
        "contributors": Json::number(contributors.length().to_double()),
        "first_duration": Json::number(contributors[0].duration()),
        "stall": Json::number(serialized.stall_ms()),
        "dirty": Json::number(
          match serialized.dirty_to_present_ms() {
            Some(value) => value
            None => -1.0
          },
        ),
        "sealed_by": Json::string(serialized.sealed_by()),
      })
    } else if c.op == "journal_gap" {
      let budget_only = hsnapshot(
        base,
        @diagnostics.HangIdle(base + 15.0),
        [hpoll(base, base + 5.0)],
        [],
        1L,
        true,
      )
      let observed = hsnapshot(
        base + 15.0,
        @diagnostics.HangIdle(base + 32.0),
        [hpoll(base + 20.0, base + 32.0)],
        [],
        1L,
        true,
      )
      let clean = hsnapshot(
        base + 32.0,
        @diagnostics.HangIdle(base + 52.0),
        [hpoll(base + 40.0, base + 52.0)],
        [],
        0L,
        false,
      )
      let budget_detect = @diagnostics.hang_detect(budget_only, 10.0, 10.0)
      let observed_incident = @diagnostics.hang_detect(observed, 10.0, 10.0)
      let clean_detect = @diagnostics.hang_detect(clean, 10.0, 10.0)
      results[c.id] = Json::object({
        "budget_none": Json::boolean(budget_detect is None),
        "observed_some": Json::boolean(observed_incident is Some(_)),
        "observed_contributors": Json::number(
          match observed_incident {
            Some(incident) => incident.contributors().length().to_double()
            None => 0.0
          },
        ),
        "observed_discontinuous": Json::boolean(
          match observed_incident {
            Some(incident) =>
              @diagnostics.hang_serialize(base, incident, 8, None).journal_discontinuous()
            None => false
          },
        ),
        "clean_some": Json::boolean(clean_detect is Some(_)),
      })
    } else if c.op == "slow_frame" {
      let frame = hframe(
        0xFA57,
        Some(base),
        base + 145.0,
        base + 147.0,
        None,
        None,
      )
      let presentation = hpresent(0xFA57, base + 149.0, base + 150.0)
      let snapshot = hsnapshot(
        base,
        hboundary_presented(frame, presentation),
        [hpoll(base, base + 5.0)],
        [],
        0L,
        false,
      )
      results[c.id] = Json::object({
        "none": Json::boolean(
          @diagnostics.hang_detect(snapshot, 10.0, 10.0) is None,
        ),
      })
    } else if c.op == "active_use" {
      let activity = @diagnostics.HangActiveUse::new()
      let input_of_kind = fn(kind : String, seconds : Double) {
        hinput(kind, base + seconds * 1000.0, base + seconds * 1000.0, true)
      }
      let input = fn(seconds : Double) { input_of_kind("key_down", seconds) }
      let max_elapsed = 10000.0
      let take = fn(now : Double) {
        activity.take(base + now * 1000.0, max_elapsed)
      }
      let values : Array[Json] = []
      values.push(Json::number(take(0.0)))
      activity.observe(input_of_kind("mouse_move", 1.0))
      activity.observe(input_of_kind("mouse_exited", 2.0))
      values.push(Json::number(take(4.0)))
      activity.observe(input(5.0))
      values.push(Json::number(take(8.0)))
      values.push(Json::number(take(16.0)))
      for second in [24.0, 32.0, 40.0, 48.0, 56.0, 64.0] {
        ignore(take(second))
      }
      values.push(Json::number(take(70.0)))
      values.push(Json::number(take(78.0)))
      activity.observe(input(80.0))
      activity.observe_power_transition()
      values.push(Json::number(take(84.0)))
      values.push(Json::number(take(88.0)))
      values.push(Json::number(take(130.0)))
      results[c.id] = Json::object({
        "values": Json::array(values),
        "active_79_80": Json::boolean(
          activity.was_active_during(base + 79000.0, base + 80000.0),
        ),
        "active_100_101": Json::boolean(
          activity.was_active_during(base + 100000.0, base + 101000.0),
        ),
        "active_141_142": Json::boolean(
          activity.was_active_during(base + 141000.0, base + 142000.0),
        ),
        "active_66_70": Json::boolean(
          activity.was_active_during(base + 66000.0, base + 70000.0),
        ),
      })
    } else if c.op == "only_single_blocking" {
      let build = fn(longest : Double) {
        let events : Array[@diagnostics.HangEvent] = []
        for i in 0..<10 {
          events.push(
            hpoll(
              base + i.to_double() * 20.0,
              base + i.to_double() * 20.0 + 5.0,
            ),
          )
        }
        events.push(hpoll(base + 200.0, base + 200.0 + longest))
        hsnapshot(
          base,
          @diagnostics.HangIdle(base + 200.0),
          events,
          [],
          0L,
          false,
        )
      }
      let none = @diagnostics.hang_detect(build(6.0), 10.0, 7.0)
      let some = @diagnostics.hang_detect(build(7.0), 10.0, 7.0)
      results[c.id] = Json::object({
        "none": Json::boolean(none is None),
        "some": Json::boolean(some is Some(_)),
        "trigger": Json::string(
          match some {
            Some(incident) => incident.trigger().as_str()
            None => "none"
          },
        ),
        "contributors": Json::number(
          match some {
            Some(incident) => incident.contributors().length().to_double()
            None => 0.0
          },
        ),
      })
    } else if c.op == "late_frames" {
      let detect = fn(
        refresh : Double,
        signal_ms : Double?,
        submitted : Double,
      ) {
        let frame = hframe(
          0xB0D6E7,
          Some(base),
          base + 1.0,
          base + submitted - 1.0,
          Some(refresh),
          match signal_ms {
            Some(ms) => Some(base + ms)
            None => None
          },
        )
        let presentation = hpresent(
          0xB0D6E7,
          base + submitted,
          base + submitted + 50.0,
        )
        let snapshot = hsnapshot(
          base,
          hboundary_presented(frame, presentation),
          [hpoll(base + 1.0, base + 6.0), hpoll(base + 10.0, base + 15.0)],
          [],
          0L,
          false,
        )
        @diagnostics.hang_detect(snapshot, 10.0, 10.0)
      }
      let describe = fn(incident : @diagnostics.HangIncident?) {
        Json::object({
          "some": Json::boolean(incident is Some(_)),
          "trigger": Json::string(
            match incident {
              Some(incident) => incident.trigger().as_str()
              None => "none"
            },
          ),
          "contributors": Json::number(
            match incident {
              Some(incident) => incident.contributors().length().to_double()
              None => 0.0
            },
          ),
        })
      }
      let sixty = 1000.0 / 60.0
      let three_sixty = 1000.0 / 360.0
      results[c.id] = Json::object({
        "late": describe(detect(sixty, Some(0.0), 25.0)),
        "signal_late": describe(detect(sixty, Some(8.0), 25.0)),
        "on_time": describe(detect(sixty, Some(0.0), 16.0)),
        "no_signal": describe(detect(sixty, None, 25.0)),
        "fast_on_time": describe(detect(three_sixty, Some(0.0), 8.0)),
        "fast_late": describe(detect(three_sixty, Some(0.0), 9.0)),
      })
    } else if c.op == "nesting" {
      let frame = hframe(
        0x2E57ED,
        Some(base),
        base + 1.0,
        base + 39.0,
        None,
        None,
      )
      let snapshot = hsnapshot(
        base,
        @diagnostics.HangIdle(base + 80.0),
        [
          hpoll(base + 50.0, base + 70.0),
          hinput("mouse_move", base, base + 40.0, true),
          @diagnostics.HangDraw(frame),
        ],
        [],
        0L,
        false,
      )
      let incident = match @diagnostics.hang_detect(snapshot, 10.0, 10.0) {
        Some(incident) => incident
        None => abort("expected an incident")
      }
      let serialized = @diagnostics.hang_serialize(
        base,
        incident,
        8,
        Some(base),
      )
      results[c.id] = Json::object({
        "stall": Json::number(serialized.stall_ms()),
        "serialized": hserialized_json(serialized),
      })
    } else if c.op == "first_present_latch" {
      let latch = @diagnostics.HangFirstPresent::new()
      let first = latch.first_present_at()
      latch.observe(base + 100.0)
      let latched = latch.first_present_at()
      latch.observe(base + 116.0)
      let still = latch.first_present_at()
      results[c.id] = Json::object({
        "before_none": Json::boolean(first is None),
        "latched": Json::number(
          match latched {
            Some(value) => value - base
            None => -1.0
          },
        ),
        "still": Json::number(
          match still {
            Some(value) => value - base
            None => -1.0
          },
        ),
      })
    } else {
      abort("unknown hang scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
