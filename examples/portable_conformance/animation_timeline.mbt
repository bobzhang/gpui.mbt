///|
#derive(FromJson)
struct AnimationTimelineCase {
  id : String
  op : String
}

///|
fn at_anim(duration_ms : Double) -> @animation.TimelineAnimation {
  @animation.TimelineAnimation::new(duration_ms)
}

///|
fn at_deltas(frames : Array[@animation.TimelineFrame]) -> Json {
  Json::array(frames.map(fn(frame) { Json::number(frame.delta) }))
}

///|
fn run_animation_timeline(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : AnimationTimelineCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "max_fps" {
      let timeline = @animation.AnimationTimeline::mount(
        [at_anim(1000.0).repeat_synced().with_max_fps(10.0)],
        0.0,
        false,
      )
      let simulate = timeline.simulate_next_frame()
      timeline.advance(105.0)
      ignore(timeline.run_timers())
      timeline.advance(105.0)
      ignore(timeline.run_timers())
      results[c.id] = Json::object({
        "simulate": Json::number(simulate.to_double()),
        "deltas": at_deltas(timeline.history()),
      })
    } else if c.op == "synced_steps" {
      let uptime = 300.0 * 24.0 * 60.0 * 60.0 * 1000.0 + 30.0
      let timeline = @animation.AnimationTimeline::mount(
        [at_anim(1000.0).repeat_synced().with_steps(7)],
        uptime,
        false,
      )
      let simulate = timeline.simulate_next_frame()
      timeline.notify()
      timeline.advance(1000.0)
      ignore(timeline.run_notify())
      ignore(timeline.run_timers())
      results[c.id] = Json::object({
        "simulate": Json::number(simulate.to_double()),
        "deltas": at_deltas(timeline.history()),
      })
    } else if c.op == "steps_finish_and_repeat" {
      let quarters = at_anim(1000.0).with_steps(4)
      let chained = @animation.AnimationTimeline::mount(
        [quarters.with_max_fps(0.1), at_anim(1000.0).with_max_fps(0.1)],
        0.0,
        false,
      )
      let repeating = @animation.AnimationTimeline::mount(
        [quarters.repeat()],
        0.0,
        false,
      )
      chained.advance(1500.0)
      repeating.advance(1500.0)
      ignore(chained.run_timers())
      ignore(repeating.run_timers())
      let chained_before = chained.history()
      let repeating_before = repeating.history()
      let simulate = chained.simulate_next_frame()
      results[c.id] = Json::object({
        "chained": at_deltas(chained_before),
        "repeating": at_deltas(repeating_before),
        "simulate": Json::number(simulate.to_double()),
        "last": Json::number(chained.last().delta),
      })
    } else if c.op == "chain_can_get_shorter" {
      let timeline = @animation.AnimationTimeline::mount(
        [at_anim(1000.0), at_anim(1000.0)],
        0.0,
        false,
      )
      timeline.advance(1500.0)
      let simulate = timeline.simulate_next_frame()
      timeline.advance(250.0)
      timeline.set_animations([at_anim(1000.0)])
      timeline.notify()
      ignore(timeline.run_notify())
      results[c.id] = Json::object({
        "simulate": Json::number(simulate.to_double()),
        "last": Json::number(timeline.last().delta),
      })
    } else if c.op == "synced_share_phase" {
      let timeline = @animation.SyncedPhaseTimeline::mount(1000.0)
      let initial = timeline.initial()
      timeline.advance(250.0)
      ignore(timeline.simulate_next_frame())
      let first_after = timeline.last()
      timeline.mount_second()
      let second_mount = timeline.last()
      timeline.advance(250.0)
      ignore(timeline.simulate_next_frame())
      let shared = timeline.last()
      timeline.advance(2250.0)
      ignore(timeline.simulate_next_frame())
      let wrapped = timeline.last()
      timeline.advance(300.0 * 24.0 * 60.0 * 60.0 * 1000.0 + 500.0)
      ignore(timeline.simulate_next_frame())
      let precise = timeline.last()
      results[c.id] = Json::object({
        "initial": Json::array(initial.map(fn(value) { Json::number(value) })),
        "first_after": Json::array(
          first_after.map(fn(value) { Json::number(value) }),
        ),
        "second_mount": Json::number(second_mount[1]),
        "shared": Json::array(shared.map(fn(value) { Json::number(value) })),
        "wrapped": Json::array(wrapped.map(fn(value) { Json::number(value) })),
        "precise": Json::array(precise.map(fn(value) { Json::number(value) })),
      })
    } else {
      abort("unknown animation timeline scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
