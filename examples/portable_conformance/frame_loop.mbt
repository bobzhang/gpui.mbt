///|
#derive(FromJson)
struct FrameLoopCase {
  id : String
  op : String
}

///|
fn fl_bools(values : Array[Bool]) -> Json {
  Json::array(values.map(fn(value) { Json::boolean(value) }))
}

///|
fn run_frame_loop(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : FrameLoopCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "frame_waker" {
      let demand = @testing_support.FrameDemandModel::open()
      let open_woke = demand.wake_count() >= 1
      ignore(demand.simulate_frame_request())
      let baseline = demand.wake_count()
      ignore(demand.simulate_frame_request())
      demand.plain_update()
      let idle_stable = demand.wake_count() == baseline
      demand.notify()
      let notify_woke = demand.wake_count() > baseline
      ignore(demand.simulate_frame_request())
      let served_base = demand.wake_count()
      ignore(demand.simulate_frame_request())
      let served_idle = demand.wake_count() == served_base
      demand.on_next_frame()
      let callback_woke = demand.wake_count() > served_base
      results[c.id] = Json::object({
        "open_woke": Json::boolean(open_woke),
        "idle_stable": Json::boolean(idle_stable),
        "notify_woke": Json::boolean(notify_woke),
        "served_idle": Json::boolean(served_idle),
        "callback_woke": Json::boolean(callback_woke),
      })
    } else if c.op == "queued_callback_wakes" {
      let render = @testing_support.RenderLoopModel::open()
      let first = render.simulate_scheduled_frame()
      let second = render.simulate_scheduled_frame()
      let drained = !render.frame_scheduled()
      render.queue_callback()
      let queued = render.frame_scheduled()
      let serve1 = render.simulate_scheduled_frame()
      let awaiting = render.frame_scheduled()
      let serve2 = render.simulate_scheduled_frame()
      let parked = !render.frame_scheduled()
      results[c.id] = Json::object({
        "frames": fl_bools([
          first, second, drained, queued, serve1, awaiting, serve2, parked,
        ]),
      })
    } else if c.op == "pending_presentation_wakes" {
      let render = @testing_support.RenderLoopModel::open()
      ignore(render.simulate_scheduled_frame())
      ignore(render.simulate_scheduled_frame())
      let drained = !render.frame_scheduled()
      render.draw()
      results[c.id] = Json::object({
        "drained": Json::boolean(drained),
        "scheduled": Json::boolean(render.frame_scheduled()),
      })
    } else if c.op == "callback_during_frame" {
      let render = @testing_support.RenderLoopModel::open()
      render.queue_chained_callback()
      let serve1 = render.simulate_scheduled_frame()
      let ran_early = render.second_callback_ran()
      let follow_up = render.frame_scheduled()
      let serve2 = render.simulate_scheduled_frame()
      let ran = render.second_callback_ran()
      results[c.id] = Json::object({
        "frames": fl_bools([serve1, ran_early, follow_up, serve2, ran]),
      })
    } else {
      abort("unknown frame loop scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
