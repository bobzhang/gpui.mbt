///|
#derive(FromJson)
struct HangBoundariesCase {
  id : String
  op : String
}

///|
fn run_hang_boundaries(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : HangBoundariesCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "delayed_signals" {
      let sealer = @diagnostics.JournalSealer::new(0)
      let snapshots = sealer.push_entries([
        @diagnostics.JPlatformSignal(1, 5000000),
        @diagnostics.JFrameSkipped(1, 6000000),
      ])
      results[c.id] = Json::object({
        "snapshots": Json::number(snapshots.length().to_double()),
      })
    } else if c.op == "deadline_association" {
      let hang_end = 5000000.0
      let sealer = @diagnostics.JournalSealer::new(0)
      let mid = sealer.push_entries([
        @diagnostics.JPending(0x51e17, 0),
        @diagnostics.JTaskPoll(0, 5000000),
      ])
      let snapshots = sealer.push_entries([
        @diagnostics.JPresented(0x51e17, 5015000, 5016000, Some(0UL)),
      ])
      let snapshot = if snapshots.length() == 1 {
        @diagnostics.hang_snapshot(
          0.0,
          @diagnostics.HangPresented(
            @diagnostics.hang_frame_timing(
              0x51e17,
              Some(0.0),
              1L,
              5016000.0,
              5016000.0,
              None,
              None,
            ),
            @diagnostics.hang_present_timing(0x51e17, 5015000.0, 5016000.0),
          ),
          [@diagnostics.HangTaskPoll(0.0, hang_end)],
          [],
          0L,
          false,
        )
      } else {
        abort("expected one presented snapshot")
      }
      let incident = @diagnostics.hang_detect(snapshot, 10.0, 10.0)
      let mut contributor_end = 0.0
      let mut has_task_end = false
      match incident {
        Some(incident) =>
          for contributor in incident.contributors() {
            match contributor {
              @diagnostics.HangTaskPoll(_, end) => {
                contributor_end = end
                has_task_end = true
              }
              _ => ()
            }
          }
        None => ()
      }
      let snapshot_kind = if snapshots.length() > 0 {
        snapshots[0].boundary()
      } else {
        "none"
      }
      results[c.id] = Json::object({
        "mid": Json::number(mid.length().to_double()),
        "snapshots": Json::number(snapshots.length().to_double()),
        "boundary": Json::string(snapshot_kind),
        "task_end": Json::number(contributor_end),
        "has_task": Json::boolean(has_task_end),
      })
    } else {
      abort("unknown hang boundary scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
