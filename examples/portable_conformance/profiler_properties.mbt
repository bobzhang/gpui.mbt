///|
#derive(FromJson)
struct ProfilerPropertiesCase {
  id : String
  op : String
}

///|
priv struct RefSealState {
  interval_start : Ref[UInt64]
  events : Array[@diagnostics.JournalSpan]
  small_polls : Array[@diagnostics.JournalPollSpan]
  snapshots : Array[String]
  dropped : Ref[UInt64]
  discontinuous : Ref[Bool]
}

///|
fn ref_seal_new() -> RefSealState {
  {
    interval_start: Ref(0UL),
    events: [],
    small_polls: [],
    snapshots: [],
    dropped: Ref(0UL),
    discontinuous: Ref(false),
  }
}

///|
fn ref_seal_empty(state : RefSealState) -> Bool {
  state.events.length() == 0 &&
  state.small_polls.length() == 0 &&
  state.dropped.val == 0UL &&
  !state.discontinuous.val
}

///|
fn ref_seal_snapshot(
  state : RefSealState,
  boundary : String,
  interval_end : UInt64,
) -> Unit {
  let events : Array[String] = []
  for event in state.events {
    events.push("\{event.start}-\{event.end}")
  }
  let polls : Array[String] = []
  for poll in state.small_polls {
    polls.push("\{poll.since}-\{poll.until}-\{poll.total}")
  }
  state.snapshots.push(
    "\{state.interval_start.val}/\{boundary}/\{interval_end}/\{p_join(events)}/" +
    "\{p_join(polls)}/\{state.dropped.val}/\{state.discontinuous.val}",
  )
  state.events.clear()
  state.small_polls.clear()
  state.dropped.val = 0UL
  state.discontinuous.val = false
  state.interval_start.val = interval_end
}

///|
fn ref_seal_push(
  state : RefSealState,
  entry : @diagnostics.JournalEntry,
) -> Unit {
  match entry {
    @diagnostics.JInput(start, end)
    | @diagnostics.JAction(start, end)
    | @diagnostics.JTaskPoll(start, end) => {
      if ref_seal_empty(state) {
        state.interval_start.val = state.interval_start.val.max(start)
      }
      state.events.push({ start, end, })
    }
    @diagnostics.JSmallPolls(_, total, since, until) => {
      if ref_seal_empty(state) {
        state.interval_start.val = state.interval_start.val.max(since)
      }
      state.small_polls.push({ since, until, total, })
    }
    @diagnostics.JPresent(_, start, end) => {
      if ref_seal_empty(state) {
        state.interval_start.val = state.interval_start.val.max(start)
      }
      state.events.push({ start, end, })
    }
    @diagnostics.JPresented(_, start, end, _) => {
      if ref_seal_empty(state) {
        state.interval_start.val = state.interval_start.val.max(start)
      }
      state.events.push({ start, end, })
      ref_seal_snapshot(state, "presented", end)
    }
    @diagnostics.JIdle(at) =>
      if ref_seal_empty(state) {
        state.interval_start.val = state.interval_start.val.max(at)
      } else {
        ref_seal_snapshot(state, "idle", at)
      }
    @diagnostics.JFrameSkipped(_, at) =>
      if ref_seal_empty(state) {
        state.interval_start.val = state.interval_start.val.max(at)
      } else {
        ref_seal_snapshot(state, "frame_skipped", at)
      }
    @diagnostics.JPowerTransition(at) =>
      if ref_seal_empty(state) {
        state.interval_start.val = state.interval_start.val.max(at)
      } else {
        ref_seal_snapshot(state, "power_transition", at)
      }
    @diagnostics.JDiscontinuity(lost) => {
      state.dropped.val = state.dropped.val + lost
      state.discontinuous.val = true
    }
    _ => ()
  }
}

///|
fn snapshot_key(snapshot : @diagnostics.JournalSnapshot) -> String {
  let events : Array[String] = []
  for event in snapshot.events() {
    events.push("\{event.start}-\{event.end}")
  }
  let polls : Array[String] = []
  for poll in snapshot.small_polls() {
    polls.push("\{poll.since}-\{poll.until}-\{poll.total}")
  }
  "\{snapshot.interval_start()}/\{snapshot.boundary()}/\{snapshot.interval_end()}/" +
  "\{p_join(events)}/\{p_join(polls)}/\{snapshot.dropped_events()}/" +
  "\{snapshot.is_discontinuous()}"
}

///|
fn sealer_tail_key(sealer : @diagnostics.JournalSealer) -> String {
  let events : Array[String] = []
  for event in sealer.events_state() {
    events.push("\{event.start}-\{event.end}")
  }
  let polls : Array[String] = []
  for poll in sealer.small_polls_state() {
    polls.push("\{poll.since}-\{poll.until}-\{poll.total}")
  }
  "\{sealer.interval_start_state()}/\{p_join(events)}/\{p_join(polls)}/" +
  "\{sealer.dropped_events_state()}/\{sealer.is_discontinuous_state()}"
}

///|
fn ref_tail_key(state : RefSealState) -> String {
  let events : Array[String] = []
  for event in state.events {
    events.push("\{event.start}-\{event.end}")
  }
  let polls : Array[String] = []
  for poll in state.small_polls {
    polls.push("\{poll.since}-\{poll.until}-\{poll.total}")
  }
  "\{state.interval_start.val}/\{p_join(events)}/\{p_join(polls)}/" +
  "\{state.dropped.val}/\{state.discontinuous.val}"
}

///|
fn p_join(parts : Array[String]) -> String {
  let mut rendered = ""
  for index in 0..<parts.length() {
    if index > 0 {
      rendered = rendered + ","
    }
    rendered = rendered + parts[index]
  }
  rendered
}

///|
fn p_window(id : UInt64) -> Int32 {
  let value = (id % 4UL).to_int()
  if value == 0 {
    0
  } else if value == 1 {
    1
  } else if value == 2 {
    2
  } else {
    3
  }
}

///|
fn p_next(state : Ref[UInt64]) -> UInt64 {
  let value = state.val * 6364136223846793005UL + 1442695040888963407UL
  state.val = value
  value
}

///|
fn generate_spec_entries(
  state : Ref[UInt64],
  count : Int32,
) -> Array[@diagnostics.JournalEntry] {
  let entries : Array[@diagnostics.JournalEntry] = []
  let mut completed = 1UL
  for _index in 0..<count {
    let advance = (p_next(state) >> 33).to_int() % 16
    let span = (p_next(state) >> 33).to_int() % 128
    let kind = (p_next(state) >> 33).to_int() % 7
    completed = completed + advance.to_uint64() + 1UL
    let started = if completed >= span.to_uint64() {
      completed - span.to_uint64()
    } else {
      0UL
    }
    match kind {
      0 => entries.push(@diagnostics.JInput(started, completed))
      1 => entries.push(@diagnostics.JAction(started, completed))
      2 => entries.push(@diagnostics.JTaskPoll(started, completed))
      3 =>
        entries.push(
          @diagnostics.JSmallPolls(
            (span % 5 + 1).to_uint64(),
            span.to_uint64(),
            started,
            completed,
          ),
        )
      4 => entries.push(@diagnostics.JPending(p_window(completed), started))
      5 => entries.push(@diagnostics.JIdle(completed))
      _ =>
        entries.push(
          @diagnostics.JPresented(
            p_window(completed),
            started,
            completed,
            Some(started),
          ),
        )
    }
  }
  entries
}

///|
fn run_profiler_properties(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : ProfilerPropertiesCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "sealer_batching" {
      let state = Ref(31UL)
      let mut all_match = true
      let mut rounds = 0
      for _round in 0..<200 {
        let count = 1 + (p_next(state) >> 33).to_int() % 96
        let entries = generate_spec_entries(state, count)
        let reference = ref_seal_new()
        for entry in entries {
          ref_seal_push(reference, entry)
        }
        let one_batch = @diagnostics.JournalSealer::new(0)
        let one_snapshots = one_batch.push_entries(entries)
        let one_keys = one_snapshots.map(snapshot_key)
        if one_keys != reference.snapshots {
          all_match = false
        }
        if sealer_tail_key(one_batch) != ref_tail_key(reference) {
          all_match = false
        }
        // Batched feeding must produce the same snapshots and tail.
        let batched = @diagnostics.JournalSealer::new(0)
        let batched_keys : Array[String] = []
        let mut offset = 0
        let mut batch_index = 0
        let batch_sizes : Array[Int32] = [
          1 + (p_next(state) >> 33).to_int() % 12,
          1 + (p_next(state) >> 33).to_int() % 12,
          1 + (p_next(state) >> 33).to_int() % 12,
        ]
        while offset < entries.length() {
          let size = batch_sizes[batch_index % batch_sizes.length()]
          let end = (offset + size).min(entries.length())
          let batch : Array[@diagnostics.JournalEntry] = []
          for index in offset..<end {
            batch.push(entries[index])
          }
          for snapshot in batched.push_entries(batch) {
            batched_keys.push(snapshot_key(snapshot))
          }
          offset = end
          batch_index += 1
        }
        if batched_keys != one_keys ||
          sealer_tail_key(batched) != ref_tail_key(reference) {
          all_match = false
        }
        rounds += 1
      }
      results[c.id] = Json::object({
        "all_match": Json::boolean(all_match),
        "rounds": Json::number(rounds.to_double()),
      })
    } else if c.op == "detection_property" {
      let state = Ref(53UL)
      let mut all_match = true
      let mut checks = 0
      for _round in 0..<300 {
        let durations_count = (p_next(state) >> 33).to_int() % 17
        let threshold = (p_next(state) >> 33).to_int() % 61
        let frame_budget = (p_next(state) >> 33).to_int() % 61
        let small_total = (p_next(state) >> 33).to_int() % 101
        let durations : Array[Int32] = []
        for _index in 0..<durations_count {
          durations.push((p_next(state) >> 33).to_int() % 51)
        }
        let mut cursor = 0UL
        let events : Array[@diagnostics.HangEvent] = []
        for duration in durations {
          let start = cursor
          cursor = cursor + duration.to_uint64()
          let end = cursor
          cursor += 1UL
          events.push(
            @diagnostics.HangTaskPoll(start.to_double(), end.to_double()),
          )
        }
        let interval_end = if cursor > 0UL { cursor } else { 1UL }
        let snapshot = @diagnostics.hang_snapshot(
          0.0,
          @diagnostics.HangPresented(
            @diagnostics.hang_frame_timing(
              1,
              Some(0.0),
              1L,
              interval_end.to_double(),
              interval_end.to_double(),
              None,
              None,
            ),
            @diagnostics.hang_present_timing(
              1,
              interval_end.to_double(),
              interval_end.to_double(),
            ),
          ),
          events,
          [
            @diagnostics.hang_small_poll(
              if small_total > 0 {
                1L
              } else {
                0L
              },
              small_total.to_double(),
              0.0,
              interval_end.to_double(),
            ),
          ],
          0L,
          false,
        )
        let qualifying : Array[Int32] = []
        let blocking : Array[Int32] = []
        for duration in durations {
          if duration >= threshold {
            qualifying.push(duration)
          }
          if duration >= frame_budget {
            blocking.push(duration)
          }
        }
        let expected_incident = qualifying.length() > 0 || blocking.length() > 0
        let incident = @diagnostics.hang_detect(
          snapshot,
          threshold.to_double(),
          frame_budget.to_double(),
        )
        if (incident is Some(_)) != expected_incident {
          all_match = false
        }
        if incident is Some(incident) {
          let expected = if qualifying.length() == 0 {
            blocking
          } else {
            qualifying
          }
          expected.sort_by(fn(left, right) {
            if left > right {
              -1
            } else if left < right {
              1
            } else {
              0
            }
          })
          let observed : Array[Int32] = []
          for contributor in incident.contributors() {
            observed.push(contributor.duration().to_int())
          }
          if observed != expected {
            all_match = false
          }
        }
        checks += 1
      }
      results[c.id] = Json::object({
        "all_match": Json::boolean(all_match),
        "checks": Json::number(checks.to_double()),
      })
    } else if c.op == "skip_serialize" {
      let sealer = @diagnostics.JournalSealer::new(0)
      let snapshots = sealer.push_entries([
        @diagnostics.JTaskPoll(10, 30),
        @diagnostics.JDiscontinuity(1),
        @diagnostics.JFrameSkipped(1, 60),
      ])
      let snapshot = snapshots[0]
      let events : Array[@diagnostics.HangEvent] = []
      for event in snapshot.events() {
        events.push(
          @diagnostics.HangTaskPoll(
            event.start.to_double(),
            event.end.to_double(),
          ),
        )
      }
      let hang_snapshot = @diagnostics.hang_snapshot(
        0.0,
        @diagnostics.HangFrameSkipped(60.0),
        events,
        [],
        snapshot.dropped_events().reinterpret_as_int64(),
        snapshot.is_discontinuous(),
      )
      let incident = @diagnostics.hang_detect(hang_snapshot, 10.0, 10.0)
      match incident {
        Some(incident) => {
          let serialized = @diagnostics.hang_serialize(0.0, incident, 10, None)
          results[c.id] = Json::object({
            "sealed_by": Json::string(serialized.sealed_by()),
            "dirty": match serialized.dirty_to_present_ms() {
              Some(value) => Json::number(value)
              None => Json::null()
            },
            "start": Json::number(serialized.start_ms()),
            "active": Json::number(serialized.active_ms()),
            "discontinuous": Json::boolean(serialized.journal_discontinuous()),
            "event_count": Json::number(serialized.event_count().to_double()),
          })
        }
        None => abort("expected an incident for a long task poll")
      }
    } else {
      abort("unknown profiler property scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
