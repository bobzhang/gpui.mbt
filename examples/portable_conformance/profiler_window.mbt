///|
#derive(FromJson)
struct ProfilerWindowCase {
  id : String
  op : String
}

///|
fn run_profiler_window(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : ProfilerWindowCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "frame_work" {
      let refresh = 10.0
      let frame = fn(dirty : Double?, signal : Double?) {
        @diagnostics.ProfilerFrameTiming::new(
          1,
          dirty,
          1L,
          1.0,
          2.0,
          Some(refresh),
          signal,
        )
      }
      let work = fn(dirty : Double?, signal : Double?) {
        match frame(dirty, signal).work(50.0) {
          Some(value) => Json::number(value)
          None => Json::null()
        }
      }
      let missed = fn(submitted : Double) {
        match frame(Some(0.0), Some(0.0)).missed_refreshes(submitted) {
          Some(value) => Json::number(value.to_double())
          None => Json::null()
        }
      }
      results[c.id] = Json::object({
        "waiting_late_signal": work(Some(0.0), Some(8.0)),
        "waiting_short_signal": work(Some(0.0), Some(40.0)),
        "needed_after_signal": work(Some(5.0), Some(0.0)),
        "animation": work(None, Some(0.0)),
        "no_signal": work(Some(0.0), None),
        "missed": Json::array([
          missed(7.0),
          missed(10.0),
          missed(20.0),
          missed(25.0),
        ]),
      })
    } else if c.op == "interruptions" {
      let run = fn(sleep : Bool) {
        let profiler = @diagnostics.WindowProfiler::new(1)
        let old = 1000.0
        profiler.record_draw_timing(
          @diagnostics.ProfilerFrameTiming::new(
            1,
            Some(old - 4.0),
            1L,
            old - 2.0,
            old,
            None,
            None,
          ),
        )
        profiler.record_present_at(old, old, true, true, false)
        profiler.begin_input("test", old)
        profiler.end_input(true, old)
        profiler.begin_draw(1010.0)
        if sleep {
          profiler.notify_power_suspended(1011.0)
          profiler.notify_power_awake(1011.0)
        } else {
          profiler.notify_visibility_change(1011.0)
        }
        ignore(profiler.end_draw(Some(old), 1L, 1012.0))
        let now = 1013.0
        profiler.record_present_at(now, now, true, true, false)
        let snapshot = profiler.frame_duration_snapshot()
        let input_snapshot = profiler.input_latency_snapshot()
        let first_draw = snapshot.draw_duration_histogram().len()
        let first_dirty = snapshot.dirty_to_present_histogram().len()
        let first_input = input_snapshot.latency_histogram().len()
        let first_interval = snapshot.present_interval_histogram().len()
        profiler.begin_draw(1014.0)
        ignore(profiler.end_draw(Some(1014.0), 1L, 1016.0))
        profiler.record_present_at(1017.0, 1017.0, true, true, false)
        let final_dirty = profiler
          .frame_duration_snapshot()
          .dirty_to_present_histogram()
          .len()
        Json::object({
          "draw": Json::number(first_draw.to_double()),
          "input": Json::number(first_input.to_double()),
          "dirty": Json::number(first_dirty.to_double()),
          "interval": Json::number(first_interval.to_double()),
          "final_dirty": Json::number(final_dirty.to_double()),
        })
      }
      results[c.id] = Json::object({ "sleep": run(true), "hidden": run(false) })
    } else if c.op == "split_refresh" {
      let profiler = @diagnostics.WindowProfiler::new(1)
      let base = 1000.0
      let at = fn(ms : Double) { base + ms }
      let sixty = 1000.0 / 60.0
      let one_twenty = 1000.0 / 120.0
      let three_sixty = 1000.0 / 360.0
      let frames : Array[(Double?, Double?, Double, Bool)] = [
        (Some(sixty), Some(1.0), 5.0, true),
        (Some(sixty), Some(0.0), 40.0, true),
        (Some(sixty), None, 5.0, false),
        (Some(sixty), Some(40.0), 42.0, false),
        (Some(one_twenty), Some(0.0), 12.0, false),
        (Some(three_sixty), Some(0.0), 6.0, false),
        (Some(three_sixty), Some(0.0), 9.0, false),
        (None, Some(0.0), 2.0, false),
      ]
      for entry in frames {
        let (refresh, signal, present_start, responded) = entry
        profiler.set_refresh_interval(refresh)
        profiler.record_draw_timing(
          @diagnostics.ProfilerFrameTiming::new(
            1,
            Some(at(0.0)),
            1L,
            at(0.0),
            at(1.0),
            refresh,
            match signal {
              Some(ms) => Some(at(ms))
              None => None
            },
          ),
        )
        if responded {
          profiler.begin_input("test", at(0.0))
          profiler.end_input(true, at(0.0))
        }
        profiler.record_present_at(
          at(present_start),
          at(present_start + 1.0),
          true,
          false,
          false,
        )
      }
      let snapshot = profiler.frame_duration_snapshot()
      let stats_for = fn(refresh : Double?) {
        let mut found : @diagnostics.RefreshIntervalFrames? = None
        for stats in snapshot.by_refresh_interval() {
          let matches = match (stats.refresh_interval(), refresh) {
            (None, None) => true
            (Some(a), Some(b)) => a == b
            _ => false
          }
          if matches {
            found = Some(stats)
          }
        }
        match found {
          Some(stats) => stats
          None => abort("missing refresh interval")
        }
      }
      let describe = fn(refresh : Double?, include_work : Bool) {
        let stats = stats_for(refresh)
        let base_json = {
          "frames_drawn": Json::number(stats.frames_drawn().to_double()),
          "frames_on_time": Json::number(stats.frames_on_time().to_double()),
          "frames_late": Json::number(stats.frames_late().to_double()),
          "missed": Json::number(stats.missed_refreshes().to_double()),
          "unmeasured": Json::number(stats.frames_unmeasured().to_double()),
          "input_on_time": Json::number(
            stats.input_frames_on_time().to_double(),
          ),
          "input_late": Json::number(stats.input_frames_late().to_double()),
        }
        if include_work {
          let interval = match refresh {
            Some(value) => value
            None => abort("expected known refresh")
          }
          let bounds = @diagnostics.profiler_work_bucket_bounds(interval)
          let buckets = @diagnostics.profiler_histogram_bucket_counts(
            stats.work(),
            bounds,
          )
          let input_buckets = @diagnostics.profiler_histogram_bucket_counts(
            stats.input_work(),
            bounds,
          )
          Json::object({
            "frames_drawn": base_json["frames_drawn"],
            "frames_on_time": base_json["frames_on_time"],
            "frames_late": base_json["frames_late"],
            "missed": base_json["missed"],
            "unmeasured": base_json["unmeasured"],
            "input_on_time": base_json["input_on_time"],
            "input_late": base_json["input_late"],
            "work": Json::array(
              buckets.map(fn(count) { Json::number(count.to_double()) }),
            ),
            "input_work": Json::array(
              input_buckets.map(fn(count) { Json::number(count.to_double()) }),
            ),
          })
        } else {
          Json::object({
            "frames_drawn": base_json["frames_drawn"],
            "frames_on_time": base_json["frames_on_time"],
            "frames_late": base_json["frames_late"],
            "missed": base_json["missed"],
            "unmeasured": base_json["unmeasured"],
            "input_on_time": base_json["input_on_time"],
            "input_late": base_json["input_late"],
          })
        }
      }
      let delta = stats_for(Some(sixty)).since(stats_for(Some(sixty)))
      results[c.id] = Json::object({
        "sixty": describe(Some(sixty), true),
        "one_twenty": describe(Some(one_twenty), false),
        "three_sixty": describe(Some(three_sixty), false),
        "unknown": describe(None, false),
        "delta_sum": Json::number(
          (delta.frames_drawn() + delta.frames_on_time() + delta.frames_late()).to_double(),
        ),
        "delta_hist": Json::number(
          (delta.draw_duration().len() +
          delta.work().len() +
          delta.input_work().len()).to_double(),
        ),
      })
    } else if c.op == "draw_events_trace" {
      let profiler = @diagnostics.WindowProfiler::new(0xD0A0)
      let mut off_events = 0
      let mut on_events = 0
      let mut dirty = -1.0
      let mut invalidations = 0L
      let mut start_ge = false
      let collector_off = @diagnostics.FrameTimingCollector::new()
      profiler.begin_draw(100.0)
      ignore(profiler.end_draw(Some(100.0), 3L, 101.0))
      for event in collector_off.collect_unseen() {
        if event.window_id() == 0xD0A0 {
          off_events += 1
        }
      }
      @diagnostics.profiler_set_trace_enabled(true)
      let collector = @diagnostics.FrameTimingCollector::new()
      profiler.begin_draw(110.0)
      ignore(profiler.end_draw(Some(108.0), 3L, 112.0))
      for event in collector.collect_unseen() {
        match event {
          @diagnostics.ProfilerDrawEvent(timing) =>
            if timing.window_id() == 0xD0A0 {
              on_events += 1
              dirty = match timing.dirty_at() {
                Some(value) => value
                None => -1.0
              }
              invalidations = timing.invalidations()
              start_ge = timing.draw_start() >= dirty
            }
          @diagnostics.ProfilerPresentEvent(_) => ()
        }
      }
      @diagnostics.profiler_set_trace_enabled(false)
      results[c.id] = Json::object({
        "off_events": Json::number(off_events.to_double()),
        "on_events": Json::number(on_events.to_double()),
        "dirty": Json::number(dirty),
        "invalidations": Json::number(invalidations.to_double()),
        "start_ge_dirty": Json::boolean(start_ge),
      })
    } else if c.op == "present_events" {
      @diagnostics.profiler_set_trace_enabled(true)
      let window_id = 0xA11E
      let profiler = @diagnostics.WindowProfiler::new(window_id)
      let collector = @diagnostics.FrameTimingCollector::new()
      profiler.record_draw_timing(
        @diagnostics.ProfilerFrameTiming::new(
          window_id,
          Some(96.0),
          1L,
          98.0,
          100.0,
          None,
          None,
        ),
      )
      profiler.record_present_at(100.0, 100.0, true, true, false)
      profiler.record_draw_timing(
        @diagnostics.ProfilerFrameTiming::new(
          window_id,
          Some(112.0),
          1L,
          114.0,
          116.0,
          None,
          None,
        ),
      )
      profiler.record_present_at(116.0, 116.0, true, true, false)
      profiler.record_present_at(124.0, 124.0, true, true, false)
      let mut present_count = 0
      let mut first_interval_none = false
      let mut second_interval = -1.0
      let mut index = 0
      for event in collector.collect_unseen() {
        match event {
          @diagnostics.ProfilerPresentEvent(timing) =>
            if timing.window_id() == window_id {
              if index == 0 {
                first_interval_none = timing.animation_interval() is None
              } else if index == 1 {
                second_interval = match timing.animation_interval() {
                  Some(value) => value
                  None => -1.0
                }
              }
              index += 1
              present_count += 1
            }
          @diagnostics.ProfilerDrawEvent(_) => ()
        }
      }
      let snapshot = profiler.frame_duration_snapshot()
      @diagnostics.profiler_set_trace_enabled(false)
      results[c.id] = Json::object({
        "present_count": Json::number(present_count.to_double()),
        "first_interval_none": Json::boolean(first_interval_none),
        "second_interval": Json::number(second_interval),
        "hist_len": Json::number(
          snapshot.present_interval_histogram().len().to_double(),
        ),
        "hist_max_ge": Json::boolean(
          snapshot.present_interval_histogram().max() >= 16L,
        ),
      })
    } else if c.op == "disable_tracing" {
      @diagnostics.profiler_set_trace_enabled(true)
      let window_id = 0xC1EA
      let profiler = @diagnostics.WindowProfiler::new(window_id)
      let collector = @diagnostics.FrameTimingCollector::new()
      profiler.begin_draw(100.0)
      ignore(profiler.end_draw(None, 0L, 101.0))
      let recorded = collector
        .collect_unseen()
        .any(fn(event) { event.window_id() == window_id })
      @diagnostics.profiler_set_trace_enabled(false)
      let after_disable = collector
        .collect_unseen()
        .any(fn(event) { event.window_id() == window_id })
      results[c.id] = Json::object({
        "recorded": Json::boolean(recorded),
        "after_disable": Json::boolean(after_disable),
      })
    } else if c.op == "intervals_animation" {
      let profiler = @diagnostics.WindowProfiler::new(1)
      let draw_and_present = fn(at : Double, active : Bool, next : Bool) {
        profiler.record_draw_timing(
          @diagnostics.ProfilerFrameTiming::new(
            1,
            Some(at - 4.0),
            1L,
            at - 2.0,
            at,
            None,
            None,
          ),
        )
        profiler.record_present_at(at, at, active, next, false)
      }
      draw_and_present(100.0, true, true)
      let first = profiler
        .frame_duration_snapshot()
        .present_interval_histogram()
        .len()
      draw_and_present(116.0, true, true)
      let second = profiler
        .frame_duration_snapshot()
        .present_interval_histogram()
        .len()
      draw_and_present(132.0, true, false)
      let third = profiler
        .frame_duration_snapshot()
        .present_interval_histogram()
        .len()
      draw_and_present(1700.0, true, true)
      let fourth = profiler
        .frame_duration_snapshot()
        .present_interval_histogram()
        .len()
      results[c.id] = Json::object({
        "lens": Json::array([
          Json::number(first.to_double()),
          Json::number(second.to_double()),
          Json::number(third.to_double()),
          Json::number(fourth.to_double()),
        ]),
      })
    } else if c.op == "missed_stretch" {
      let profiler = @diagnostics.WindowProfiler::new(2)
      let draw_and_present = fn(at : Double) {
        profiler.record_draw_timing(
          @diagnostics.ProfilerFrameTiming::new(
            2,
            Some(at - 4.0),
            1L,
            at - 2.0,
            at,
            None,
            None,
          ),
        )
        profiler.record_present_at(at, at, true, true, false)
      }
      draw_and_present(100.0)
      draw_and_present(180.0)
      results[c.id] = Json::object({
        "max_ge_64": Json::boolean(
          profiler.frame_duration_snapshot().present_interval_histogram().max() >=
          64L,
        ),
      })
    } else if c.op == "ignores_represents" {
      let profiler = @diagnostics.WindowProfiler::new(3)
      let draw_and_present = fn(at : Double) {
        profiler.record_draw_timing(
          @diagnostics.ProfilerFrameTiming::new(
            3,
            Some(at - 4.0),
            1L,
            at - 2.0,
            at,
            None,
            None,
          ),
        )
        profiler.record_present_at(at, at, true, true, false)
      }
      draw_and_present(100.0)
      profiler.record_present_at(108.0, 108.0, true, true, false)
      draw_and_present(116.0)
      let histogram = profiler
        .frame_duration_snapshot()
        .present_interval_histogram()
      results[c.id] = Json::object({
        "len": Json::number(histogram.len().to_double()),
        "max_ge_12": Json::boolean(histogram.max() >= 12L),
      })
    } else if c.op == "gpu_animation" {
      let profiler = @diagnostics.WindowProfiler::new(10)
      profiler.record_draw_timing(
        @diagnostics.ProfilerFrameTiming::new(
          10,
          Some(96.0),
          1L,
          98.0,
          100.0,
          None,
          None,
        ),
      )
      profiler.record_present_at(100.0, 100.0, true, true, false)
      for frame in 1..<=3 {
        let presented_at = 100.0 + 16.0 * frame.to_double()
        profiler.record_present_at(presented_at, presented_at, true, true, true)
      }
      let during = profiler
        .frame_duration_snapshot()
        .present_interval_histogram()
        .len()
      let max_during = profiler
        .frame_duration_snapshot()
        .present_interval_histogram()
        .max()
      profiler.record_present_at(164.0, 164.0, true, false, true)
      let after_end = profiler
        .frame_duration_snapshot()
        .present_interval_histogram()
        .len()
      profiler.record_present_at(900.0, 900.0, true, true, true)
      let last_len = profiler
        .frame_duration_snapshot()
        .present_interval_histogram()
        .len()
      results[c.id] = Json::object({
        "during": Json::number(during.to_double()),
        "max_lt_32": Json::boolean(max_during < 32L),
        "after_end": Json::number(after_end.to_double()),
        "final": Json::number(last_len.to_double()),
      })
    } else if c.op == "inactive_windows" {
      let profiler = @diagnostics.WindowProfiler::new(4)
      let draw_and_present = fn(at : Double, active : Bool) {
        profiler.record_draw_timing(
          @diagnostics.ProfilerFrameTiming::new(
            4,
            Some(at - 4.0),
            1L,
            at - 2.0,
            at,
            None,
            None,
          ),
        )
        profiler.record_present_at(at, at, active, true, false)
      }
      draw_and_present(100.0, false)
      draw_and_present(116.0, false)
      let first = profiler
        .frame_duration_snapshot()
        .present_interval_histogram()
        .len()
      draw_and_present(132.0, true)
      let second = profiler
        .frame_duration_snapshot()
        .present_interval_histogram()
        .len()
      draw_and_present(148.0, true)
      let third = profiler
        .frame_duration_snapshot()
        .present_interval_histogram()
        .len()
      results[c.id] = Json::object({
        "lens": Json::array([
          Json::number(first.to_double()),
          Json::number(second.to_double()),
          Json::number(third.to_double()),
        ]),
      })
    } else if c.op == "dirty_present" {
      let profiler = @diagnostics.WindowProfiler::new(8)
      profiler.record_draw_timing(
        @diagnostics.ProfilerFrameTiming::new(
          8,
          Some(100.0),
          1L,
          102.0,
          104.0,
          None,
          None,
        ),
      )
      profiler.record_present_at(110.0, 110.0, true, false, false)
      let histogram = profiler
        .frame_duration_snapshot()
        .dirty_to_present_histogram()
      results[c.id] = Json::object({
        "len": Json::number(histogram.len().to_double()),
        "max_ge_10": Json::boolean(histogram.max() >= 10L),
      })
    } else if c.op == "every_draw" {
      let profiler = @diagnostics.WindowProfiler::new(5)
      profiler.record_draw_duration(2.0)
      profiler.record_draw_duration(40.0)
      let histogram = profiler
        .frame_duration_snapshot()
        .draw_duration_histogram()
      results[c.id] = Json::object({
        "len": Json::number(histogram.len().to_double()),
        "max_ge_39": Json::boolean(histogram.max() >= 39L),
      })
    } else if c.op == "input_latency" {
      let profiler = @diagnostics.WindowProfiler::new(6)
      profiler.begin_input("test", 100.0)
      profiler.end_input(true, 100.0)
      profiler.begin_input("test", 102.0)
      profiler.end_input(true, 102.0)
      profiler.record_draw_timing(
        @diagnostics.ProfilerFrameTiming::new(
          6,
          Some(108.0),
          1L,
          110.0,
          112.0,
          None,
          None,
        ),
      )
      profiler.record_present_at(112.0, 112.0, true, false, false)
      let snapshot = profiler.input_latency_snapshot()
      results[c.id] = Json::object({
        "latency_len": Json::number(
          snapshot.latency_histogram().len().to_double(),
        ),
        "latency_max_ge_12": Json::boolean(
          snapshot.latency_histogram().max() >= 12L,
        ),
        "events_len": Json::number(
          snapshot.events_per_frame_histogram().len().to_double(),
        ),
        "events_max": Json::number(
          snapshot.events_per_frame_histogram().max().to_double(),
        ),
        "mid_draw": Json::number(snapshot.mid_draw_events_dropped().to_double()),
      })
    } else if c.op == "mid_draw_input" {
      let profiler = @diagnostics.WindowProfiler::new(7)
      profiler.begin_draw(100.0)
      profiler.begin_input("test", 100.0)
      profiler.end_input(true, 100.0)
      ignore(profiler.end_draw(None, 0L, 101.0))
      let snapshot = profiler.input_latency_snapshot()
      results[c.id] = Json::object({
        "latency_empty": Json::boolean(snapshot.latency_histogram().len() == 0),
        "events_empty": Json::boolean(
          snapshot.events_per_frame_histogram().len() == 0,
        ),
        "mid_draw": Json::number(snapshot.mid_draw_events_dropped().to_double()),
      })
    } else if c.op == "trace_scopes" {
      @diagnostics.profiler_set_trace_enabled(false)
      let first = @diagnostics.profiler_trace_scope()
      let second = @diagnostics.profiler_trace_scope()
      let both = @diagnostics.profiler_trace_enabled()
      first.release()
      let after_first = @diagnostics.profiler_trace_enabled()
      second.release()
      let after_second = @diagnostics.profiler_trace_enabled()
      results[c.id] = Json::object({
        "both": Json::boolean(both),
        "after_first": Json::boolean(after_first),
        "after_second": Json::boolean(after_second),
      })
    } else {
      abort("unknown profiler window scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
