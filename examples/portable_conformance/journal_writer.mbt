///|
#derive(FromJson)
struct JournalWriterCase {
  id : String
  op : String
}

///|
fn jw_kinds(entries : Array[@diagnostics.JournalEntry]) -> Json {
  Json::array(entries.map(fn(entry) { Json::string(entry.kind()) }))
}

///|
fn jw_has_kind(
  entries : Array[@diagnostics.JournalEntry],
  kind : String,
) -> Bool {
  let mut found = false
  for entry in entries {
    if entry.kind() == kind {
      found = true
    }
  }
  found
}

///|
fn jw_idle_end(entries : Array[@diagnostics.JournalEntry]) -> UInt64? {
  let mut result : UInt64? = None
  for entry in entries {
    match entry {
      @diagnostics.JIdle(at) => if result is None { result = Some(at) }
      _ => ()
    }
  }
  result
}

///|
fn jw_first_snapshot(snapshots : Array[@diagnostics.JournalSnapshot]) -> Json {
  if snapshots.length() == 0 {
    Json::null()
  } else {
    let snapshot = snapshots[0]
    Json::object({
      "boundary": Json::string(snapshot.boundary()),
      "start": Json::number(snapshot.interval_start().to_double()),
      "end": Json::number(snapshot.interval_end().to_double()),
      "occupancy": Json::number(snapshot.occupancy().to_double()),
      "events": Json::number(snapshot.events_len().to_double()),
      "dropped": Json::number(snapshot.dropped_events().to_double()),
      "dirty": match snapshot.boundary_dirty_to_present() {
        Some(value) => Json::number(value.to_double())
        None => Json::null()
      },
      "last_duration": match snapshot.last_event_duration() {
        Some(value) => Json::number(value.to_double())
        None => Json::null()
      },
    })
  }
}

///|
fn jw_option_us(value : UInt64?) -> Json {
  match value {
    Some(value) => Json::number(value.to_double())
    None => Json::null()
  }
}

///|
fn jw_entry_key(entry : @diagnostics.JournalEntry) -> String {
  match entry {
    @diagnostics.JInput(start, end) => "input:\{start}:\{end}"
    @diagnostics.JSmallPolls(count, total, since, until) =>
      "small:\{count}:\{total}:\{since}:\{until}"
    @diagnostics.JPending(window, at) => "pending:\{window}:\{at}"
    @diagnostics.JClosed(window, at) => "closed:\{window}:\{at}"
    @diagnostics.JPresent(window, start, end) =>
      "present:\{window}:\{start}:\{end}"
    @diagnostics.JPresented(window, start, end, _) =>
      "presented:\{window}:\{start}:\{end}"
    @diagnostics.JIdle(at) => "idle:\{at}"
    @diagnostics.JAction(start, end) => "action:\{start}:\{end}"
    @diagnostics.JTaskPoll(start, end) => "task:\{start}:\{end}"
    @diagnostics.JDraw(window, start, end) => "draw:\{window}:\{start}:\{end}"
    @diagnostics.JFrameSkipped(window, at) => "skip:\{window}:\{at}"
    @diagnostics.JPlatformSignal(window, at) => "signal:\{window}:\{at}"
    @diagnostics.JReentrantSkip(window, at) => "reentrant:\{window}:\{at}"
    @diagnostics.JPowerTransition(at) => "power:\{at}"
    @diagnostics.JDiscontinuity(lost) => "lost:\{lost}"
  }
}

///|
priv struct RefModelPolls {
  count : UInt64
  total : UInt64
  since : UInt64
  until : UInt64
}

///|
priv struct RefWriter {
  turn_depth : Ref[Int32]
  runnables : Ref[Int32]
  pending : Map[Int32, UInt64]
  retained : Ref[Bool]
  small_polls : Ref[RefModelPolls?]
  entries : Array[String]
}

///|
fn ref_writer_new() -> RefWriter {
  {
    turn_depth: Ref(0),
    runnables: Ref(0),
    pending: Map([]),
    retained: Ref(false),
    small_polls: Ref(None),
    entries: [],
  }
}

///|
fn RefWriter::record_entry(
  self : RefWriter,
  entry : String,
  boundary : Bool,
) -> Unit {
  match self.small_polls.val {
    Some(polls) => {
      self.entries.push(
        "small:\{polls.count}:\{polls.total}:\{polls.since}:\{polls.until}",
      )
      self.small_polls.val = None
    }
    None => ()
  }
  self.entries.push(entry)
  if boundary {
    self.retained.val = false
  }
}

///|
fn RefWriter::end_turn(self : RefWriter, at : UInt64) -> Unit {
  if self.turn_depth.val == 0 {
    return
  }
  self.turn_depth.val = self.turn_depth.val - 1
  if self.turn_depth.val > 0 || self.runnables.val > 0 {
    return
  }
  let stale : Array[Int32] = []
  for window, dirty in self.pending {
    if at < dirty || at - dirty >= 1000000UL {
      stale.push(window)
    }
  }
  for window in stale {
    ignore(self.pending.remove(window))
  }
  if self.pending.length() > 0 {
    return
  }
  if !self.retained.val {
    self.small_polls.val = None
    return
  }
  self.record_entry("idle:\{at}", true)
}

///|
fn RefWriter::record_pending(
  self : RefWriter,
  window : Int32,
  at : UInt64,
) -> Unit {
  let should = match self.pending.get(window) {
    Some(previous) => at >= previous && at - previous >= 1000000UL
    None => true
  }
  if should {
    self.pending[window] = at
    self.record_entry("pending:\{window}:\{at}", false)
  }
}

///|
fn RefWriter::record_closed(
  self : RefWriter,
  window : Int32,
  at : UInt64,
) -> Unit {
  ignore(self.pending.remove(window))
  self.record_entry("closed:\{window}:\{at}", false)
}

///|
fn RefWriter::record_present(
  self : RefWriter,
  window : Int32,
  at : UInt64,
  has_frame : Bool,
) -> Unit {
  ignore(self.pending.remove(window))
  if has_frame {
    self.record_entry("presented:\{window}:\{at}:\{at}", true)
  } else {
    self.retained.val = true
    self.record_entry("present:\{window}:\{at}:\{at}", false)
  }
}

///|
fn jw_next(state : Ref[UInt64]) -> UInt64 {
  let value = state.val * 6364136223846793005UL + 1442695040888963407UL
  state.val = value
  value
}

///|
fn run_journal_writer(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : JournalWriterCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    let writer = @diagnostics.JournalWriter::new()
    if c.op == "platform_signals" {
      let sealer = @diagnostics.JournalSealer::new(0)
      let mut raw_ok = true
      let mut sealer_empty = true
      for source in [0, 1] {
        ignore(source)
        for signal_at in [None, Some(5000000UL)] {
          ignore(signal_at)
          writer.record_platform_signal(1, 5000)
          let entries = writer.drain()
          if entries.length() != 1 || entries[0].kind() != "platform_signal" {
            raw_ok = false
          }
          if sealer.push_entries(entries).length() != 0 {
            sealer_empty = false
          }
        }
      }
      let snapshots = sealer.push_entries([
        @diagnostics.JInput(0, 10000),
        @diagnostics.JIdle(10000),
      ])
      results[c.id] = Json::object({
        "raw_ok": Json::boolean(raw_ok),
        "sealer_empty": Json::boolean(sealer_empty),
        "snapshot": jw_first_snapshot(snapshots),
      })
    } else if c.op == "completed_skips" {
      writer.begin_turn()
      writer.record_frame_pending(1, 0)
      writer.record_input(0, 2000)
      writer.record_frame_skipped(1, 10000)
      let sealer = @diagnostics.JournalSealer::new(0)
      let snapshots = sealer.push_entries(writer.drain())
      writer.record_input(10000, 11000)
      writer.end_turn(11000)
      let later = writer.drain()
      let mut later_boundary = false
      for entry in later {
        if entry.kind() == "idle" {
          later_boundary = true
        }
      }
      results[c.id] = Json::object({
        "snapshot": jw_first_snapshot(snapshots),
        "later_boundary": Json::boolean(later_boundary),
      })
    } else if c.op == "idle_refreshes" {
      for refresh in 0..<3 {
        let at = 16000UL * refresh.to_uint64()
        writer.begin_turn()
        writer.fold_small_poll(at, at + 50)
        writer.record_platform_signal(1, at)
        writer.record_frame_skipped(1, at)
        writer.end_turn(at + 60)
      }
      let entries = writer.drain()
      let mut all_platform = true
      for entry in entries {
        if entry.kind() != "platform_signal" {
          all_platform = false
        }
      }
      let sealer = @diagnostics.JournalSealer::new(0)
      let snaps = sealer.push_entries(entries)
      results[c.id] = Json::object({
        "all_platform": Json::boolean(all_platform),
        "entries": Json::number(entries.length().to_double()),
        "sealer_empty": Json::boolean(snaps.length() == 0),
      })
    } else if c.op == "reentrant_skip" {
      writer.record_platform_signal(1, 5000)
      writer.record_reentrant_skip(1, 6000)
      let raw = writer.drain()
      let kinds = jw_kinds(raw)
      let sealer = @diagnostics.JournalSealer::new(0)
      let first_empty = sealer.push_entries(raw).length() == 0
      let snapshots = sealer.push_entries([
        @diagnostics.JDraw(1, 0, 20000),
        @diagnostics.JPresented(1, 20000, 20000, Some(0UL)),
      ])
      results[c.id] = Json::object({
        "kinds": kinds,
        "sealer_empty": Json::boolean(first_empty),
        "snapshot": jw_first_snapshot(snapshots),
      })
    } else if c.op == "outermost_turn_idle" {
      let ends : Array[Json] = []
      writer.begin_turn()
      writer.record_input(0, 1000)
      writer.end_turn(1000)
      writer.begin_turn()
      writer.record_action(2000, 3000)
      writer.end_turn(3000)
      writer.begin_turn()
      writer.record_task_poll(4000, 5000)
      writer.end_turn(5000)
      for entry in writer.drain() {
        match entry {
          @diagnostics.JIdle(at) => ends.push(Json::number(at.to_double()))
          _ => ()
        }
      }
      results[c.id] = Json::object({ "idle_ends": Json::array(ends) })
    } else if c.op == "nested_turns" {
      writer.begin_turn()
      writer.begin_turn()
      writer.record_action(0, 1000)
      writer.end_turn(1000)
      let after_inner = jw_idle_end(writer.drain())
      writer.record_input(0, 2000)
      writer.end_turn(2000)
      let after_outer = jw_idle_end(writer.drain())
      results[c.id] = Json::object({
        "after_inner": jw_option_us(after_inner),
        "after_outer": jw_option_us(after_outer),
      })
    } else if c.op == "runnable_prevents_idle" {
      writer.queued()
      writer.queued()
      writer.begin_turn()
      writer.record_task_poll(0, 1000)
      writer.finished()
      writer.end_turn(1000)
      let first = jw_idle_end(writer.drain())
      writer.begin_turn()
      writer.record_task_poll(2000, 3000)
      writer.finished()
      writer.end_turn(3000)
      let second = jw_idle_end(writer.drain())
      results[c.id] = Json::object({
        "first": jw_option_us(first),
        "second": jw_option_us(second),
      })
    } else if c.op == "pending_prevents_idle" {
      writer.record_frame_pending(0xd17a, 0)
      writer.begin_turn()
      writer.record_input(0, 1000)
      writer.end_turn(1000)
      let blocked = jw_idle_end(writer.drain())
      writer.record_present(0xd17a, 2000, 3000, Some(0UL), true)
      let entries = writer.drain()
      let mut presented = false
      for entry in entries {
        if entry.kind() == "presented" {
          presented = true
        }
      }
      results[c.id] = Json::object({
        "blocked": jw_option_us(blocked),
        "presented": Json::boolean(presented),
      })
    } else if c.op == "present_without_draw" {
      writer.record_frame_pending(0xd17b, 0)
      writer.begin_turn()
      writer.record_present(0xd17b, 1000, 1000, None, false)
      writer.end_turn(1000)
      let entries = writer.drain()
      results[c.id] = Json::object({
        "has_present": Json::boolean(jw_has_kind(entries, "present")),
        "idle_end": jw_option_us(jw_idle_end(entries)),
      })
    } else if c.op == "expired_frame" {
      writer.record_frame_pending(0xdea2, 0)
      writer.begin_turn()
      writer.record_input(0, 20000)
      writer.end_turn(20000)
      let blocked = jw_idle_end(writer.drain())
      writer.begin_turn()
      writer.record_input(1000000, 1001000)
      writer.end_turn(1001000)
      let unblocked = jw_idle_end(writer.drain())
      results[c.id] = Json::object({
        "blocked": jw_option_us(blocked),
        "unblocked": jw_option_us(unblocked),
      })
    } else if c.op == "close_window" {
      writer.record_frame_pending(0xdea7, 0)
      writer.record_window_closed(0xdea7, 1000)
      writer.begin_turn()
      writer.record_input(1000, 2000)
      writer.end_turn(2000)
      results[c.id] = Json::object({
        "idle_end": jw_option_us(jw_idle_end(writer.drain())),
      })
    } else if c.op == "one_window_presenting" {
      writer.record_frame_pending(0xdea5, 0)
      writer.record_frame_pending(0xdea6, 100000)
      writer.record_present(0xdea5, 0, 500000, Some(0UL), true)
      writer.begin_turn()
      writer.record_input(600000, 620000)
      writer.end_turn(620000)
      let entries = writer.drain()
      results[c.id] = Json::object({
        "presented": Json::boolean(jw_has_kind(entries, "presented")),
        "idle_at_620": Json::boolean(jw_idle_end(entries) == Some(620000UL)),
      })
    } else if c.op == "small_polls_flush" {
      writer.fold_small_poll(1000, 1020)
      writer.fold_small_poll(3000, 3030)
      writer.record_input(5000, 6000)
      let entries = writer.drain()
      let mut count = 0.0
      let mut total = 0.0
      let mut since = 0.0
      let mut until = 0.0
      let mut input_after = true
      for index in 0..<entries.length() {
        match entries[index] {
          @diagnostics.JSmallPolls(c, t, s, u) => {
            count = c.to_double()
            total = t.to_double()
            since = s.to_double()
            until = u.to_double()
            if index + 1 >= entries.length() ||
              entries[index + 1].kind() != "input" {
              input_after = false
            }
          }
          _ => ()
        }
      }
      results[c.id] = Json::object({
        "count": Json::number(count),
        "total": Json::number(total),
        "since": Json::number(since),
        "until": Json::number(until),
        "input_after": Json::boolean(input_after),
      })
    } else if c.op == "frame_state_flush" {
      writer.fold_small_poll(0, 50)
      writer.record_frame_pending(0xdea9, 50)
      let entries = writer.drain()
      let mut pending_after = false
      for index in 0..<entries.length() {
        match entries[index] {
          @diagnostics.JSmallPolls(_, _, _, _) =>
            if index + 1 < entries.length() &&
              entries[index + 1].kind() == "pending" {
              pending_after = true
            }
          _ => ()
        }
      }
      results[c.id] = Json::object({
        "kind_first": if entries.length() > 0 {
          Json::string(entries[0].kind())
        } else {
          Json::null()
        },
        "pending_after": Json::boolean(pending_after),
      })
    } else if c.op == "sparse_polls" {
      for second in 1..<=160 {
        let ended_at = second.to_uint64() * 1000000UL
        writer.begin_turn()
        writer.fold_small_poll(ended_at - 50UL, ended_at)
        writer.end_turn(ended_at)
      }
      let quiet = writer.drain()
      writer.begin_turn()
      writer.record_task_poll(161000000, 161001000)
      writer.end_turn(161001000)
      let entries = writer.drain()
      results[c.id] = Json::object({
        "quiet_empty": Json::boolean(quiet.length() == 0),
        "idle_end": jw_option_us(jw_idle_end(entries)),
        "has_small_polls": Json::boolean(jw_has_kind(entries, "small_polls")),
      })
    } else if c.op == "deadline_sealer" {
      let sealer = @diagnostics.JournalSealer::new(0)
      let snapshots = sealer.push_entries([
        @diagnostics.JPending(0xdea1, 0),
        @diagnostics.JInput(0, 20000),
        @diagnostics.JPresented(0xdea1, 1250000, 1250000, Some(0UL)),
      ])
      results[c.id] = Json::object({ "snapshot": jw_first_snapshot(snapshots) })
    } else if c.op == "note_lost" {
      let sealer = @diagnostics.JournalSealer::new(0)
      sealer.note_lost(7)
      let snapshots = sealer.push_entries([
        @diagnostics.JInput(0, 1000),
        @diagnostics.JIdle(1000),
        @diagnostics.JInput(2000, 3000),
        @diagnostics.JIdle(3000),
      ])
      let dropped : Array[Json] = []
      for snapshot in snapshots {
        dropped.push(Json::number(snapshot.dropped_events().to_double()))
      }
      results[c.id] = Json::object({
        "snapshots": Json::number(snapshots.length().to_double()),
        "dropped": Json::array(dropped),
      })
    } else if c.op == "losses_alone" {
      let sealer = @diagnostics.JournalSealer::new(0)
      sealer.note_lost(3)
      let snapshots = sealer.push_entries([@diagnostics.JIdle(1000)])
      results[c.id] = Json::object({
        "snapshots": Json::number(snapshots.length().to_double()),
        "snapshot": jw_first_snapshot(snapshots),
      })
    } else if c.op == "event_cap" {
      let sealer = @diagnostics.JournalSealer::new(0)
      let entries : Array[@diagnostics.JournalEntry] = []
      for index in 0..<16389 {
        entries.push(
          @diagnostics.JInput(index.to_uint64(), index.to_uint64() + 1UL),
        )
      }
      entries.push(@diagnostics.JIdle(16390))
      let snapshots = sealer.push_entries(entries)
      results[c.id] = Json::object({ "snapshot": jw_first_snapshot(snapshots) })
    } else if c.op == "draw_waits" {
      let sealer = @diagnostics.JournalSealer::new(0)
      let first = sealer.push_entries([
        @diagnostics.JInput(1000, 2000),
        @diagnostics.JDraw(1, 3000, 4000),
      ])
      let snapshots = sealer.push_entries([
        @diagnostics.JPresented(1, 5000, 6000, Some(1000UL)),
      ])
      results[c.id] = Json::object({
        "first": Json::number(first.length().to_double()),
        "snapshot": jw_first_snapshot(snapshots),
      })
    } else if c.op == "visibility_power" {
      writer.set_visibility(1, 0, 0)
      writer.record_frame_pending(1, 0)
      let hidden_blocked = !writer.has_unexpired_pending_frame(0)
      writer.record_frame_pending(2, 0)
      let second_pending = writer.has_unexpired_pending_frame(0)
      writer.set_visibility(2, 0, 0)
      let second_hidden = !writer.has_unexpired_pending_frame(0)
      writer.set_visibility(1, 1, 0)
      writer.record_frame_pending(1, 0)
      let visible_pending = writer.has_unexpired_pending_frame(0)
      writer.power_transition(1, 0)
      let cleared = writer.window_dirty(1) is None
      writer.record_frame_pending(1, 0)
      let suspended_blocked = !writer.has_unexpired_pending_frame(0)
      writer.power_transition(1, 1000000)
      let changed_at = writer.power_changed_at()
      writer.power_transition(0, 0)
      writer.record_frame_pending(1, 0)
      let awake_pending = writer.has_unexpired_pending_frame(0)
      writer.record_present(1, 1000000, 1000000, None, false)
      let present_cleared = writer.window_dirty(1) is None
      writer.record_window_closed(1, 0)
      let closed = !writer.has_window(1)
      results[c.id] = Json::object({
        "hidden_blocked": Json::boolean(hidden_blocked),
        "second_pending": Json::boolean(second_pending),
        "second_hidden": Json::boolean(second_hidden),
        "visible_pending": Json::boolean(visible_pending),
        "cleared": Json::boolean(cleared),
        "suspended_blocked": Json::boolean(suspended_blocked),
        "changed_at": jw_option_us(changed_at),
        "awake_pending": Json::boolean(awake_pending),
        "present_cleared": Json::boolean(present_cleared),
        "closed": Json::boolean(closed),
      })
    } else if c.op == "power_interruption" {
      writer.begin_turn()
      writer.power_transition(1, 0)
      writer.power_transition(0, 0)
      let interrupted1 = writer.power_interrupted_since(0)
      writer.record_foreground_task_poll(0, 10)
      let entries1 = writer.drain()
      let mut all_power = true
      for entry in entries1 {
        if entry.kind() != "power_transition" {
          all_power = false
        }
      }
      let small_none = !writer.small_polls_pending()
      writer.begin_turn()
      let interrupted2 = writer.power_interrupted_since(10)
      writer.record_foreground_task_poll(10, 110)
      let entries2 = writer.drain()
      results[c.id] = Json::object({
        "interrupted1": Json::boolean(interrupted1),
        "all_power": Json::boolean(all_power),
        "small_none": Json::boolean(small_none),
        "interrupted2": Json::boolean(interrupted2),
        "task_poll": Json::boolean(jw_has_kind(entries2, "task_poll")),
      })
    } else if c.op == "unnotified_suspend" {
      writer.record_frame_pending(1, 0)
      writer.begin_turn()
      writer.advance_test_suspended_time(2000000)
      writer.record_foreground_task_poll(0, 2000000)
      let entries1 = writer.drain()
      let dirty_cleared = writer.window_dirty(1) is None
      writer.begin_turn()
      writer.record_foreground_task_poll(2000100, 2000200)
      let entries2 = writer.drain()
      results[c.id] = Json::object({
        "power": Json::boolean(jw_has_kind(entries1, "power_transition")),
        "no_task_poll": Json::boolean(!jw_has_kind(entries1, "task_poll")),
        "dirty_cleared": Json::boolean(dirty_cleared),
        "second_task_poll": Json::boolean(jw_has_kind(entries2, "task_poll")),
        "no_second_power": Json::boolean(
          !jw_has_kind(entries2, "power_transition"),
        ),
      })
    } else if c.op == "suspend_jitter" {
      writer.power_transition(1, 0)
      writer.advance_test_suspended_time(60000000)
      writer.power_transition(0, 0)
      writer.advance_test_suspended_time(49999)
      writer.begin_turn()
      writer.record_foreground_task_poll(60050000, 60050100)
      let entries = writer.drain()
      let mut power_count = 0
      for entry in entries {
        if entry.kind() == "power_transition" {
          power_count += 1
        }
      }
      results[c.id] = Json::object({
        "power_transitions": Json::number(power_count.to_double()),
        "task_poll": Json::boolean(jw_has_kind(entries, "task_poll")),
      })
    } else if c.op == "presentation_delay" {
      let delays = [
        1UL, 10UL, 1000UL, 50000UL, 999999UL, 1000000UL, 1000001UL, 2000000UL,
      ]
      let mut all_ok = true
      for delay in delays {
        let sealer = @diagnostics.JournalSealer::new(0)
        let snapshots = sealer.push_entries([
          @diagnostics.JPending(0xdea8, 0),
          @diagnostics.JInput(0, 1),
          @diagnostics.JPresented(0xdea8, delay, delay, Some(0UL)),
        ])
        if snapshots.length() != 1 ||
          snapshots[0].boundary() != "presented" ||
          snapshots[0].interval_end() != delay {
          all_ok = false
        }
      }
      results[c.id] = Json::object({
        "all_ok": Json::boolean(all_ok),
        "checks": Json::number(delays.length().to_double()),
      })
    } else if c.op == "occupancy_property" {
      let state = Ref(17UL)
      let mut all_match = true
      let mut cases = 0
      for round in 0..<200 {
        let event_count = (jw_next(state) >> 33).to_int() % 17
        let poll_count = (jw_next(state) >> 33).to_int() % 13
        let expected_spans : Array[@diagnostics.JournalSpan] = []
        let expected_polls : Array[(UInt64, UInt64, UInt64)] = []
        let entries : Array[@diagnostics.JournalEntry] = [
          @diagnostics.JInput(0, 0),
        ]
        for _index in 0..<event_count {
          let a = (jw_next(state) >> 33).to_int() % 129
          let b = (jw_next(state) >> 33).to_int() % 129
          let start = (if a < b { a } else { b }).to_uint64()
          let end = (if a < b { b } else { a }).to_uint64()
          expected_spans.push({ start, end, })
          entries.push(@diagnostics.JInput(start, end))
        }
        for _index in 0..<poll_count {
          let a = (jw_next(state) >> 33).to_int() % 129
          let b = (jw_next(state) >> 33).to_int() % 129
          let factor = ((jw_next(state) >> 33).to_int() % 5).to_uint64()
          let since = (if a < b { a } else { b }).to_uint64()
          let until = (if a < b { b } else { a }).to_uint64()
          let total = if since == until {
            factor
          } else {
            (until - since) * factor
          }
          expected_polls.push((since, until, factor))
          entries.push(@diagnostics.JSmallPolls(1UL, total, since, until))
        }
        entries.push(@diagnostics.JIdle(128))
        let sealer = @diagnostics.JournalSealer::new(0)
        let snapshots = sealer.push_entries(entries)
        if snapshots.length() != 1 {
          all_match = false
        } else {
          let ws = (jw_next(state) >> 33).to_int() % 129
          let we = (jw_next(state) >> 33).to_int() % 129
          let window_start = (if ws < we { ws } else { we }).to_uint64()
          let window_end = (if ws < we { we } else { ws }).to_uint64()
          let observed = snapshots[0].occupancy_within(window_start, window_end)
          let sorted : Array[@diagnostics.JournalSpan] = []
          for span in expected_spans {
            sorted.push(span)
          }
          sorted.sort_by(fn(left, right) {
            if left.start < right.start {
              -1
            } else if left.start > right.start {
              1
            } else {
              0
            }
          })
          let mut occupied = 0UL
          let mut merged : UInt64? = None
          for span in sorted {
            let start = span.start.max(window_start)
            let end = span.end.min(window_end).max(start)
            let effective = match merged {
              Some(until) => start.max(until)
              None => start
            }
            occupied = occupied +
              (if end > effective { end - effective } else { 0UL })
            merged = Some(
              match merged {
                Some(until) => until.max(end)
                None => end
              },
            )
          }
          for poll in expected_polls {
            let (since, until, factor) = poll
            if since == until {
              if since >= window_start && since <= window_end {
                occupied = occupied + factor
              }
            } else {
              let overlap_start = since.max(window_start)
              let overlap_end = until.min(window_end).max(overlap_start)
              occupied = occupied + (overlap_end - overlap_start) * factor
            }
          }
          if observed != occupied {
            all_match = false
          }
        }
        cases += 1
        ignore(round)
      }
      results[c.id] = Json::object({
        "all_match": Json::boolean(all_match),
        "cases": Json::number(cases.to_double()),
      })
    } else if c.op == "writer_property" {
      let state = Ref(29UL)
      let mut all_match = true
      let mut checks = 0
      for round in 0..<200 {
        let writer = @diagnostics.JournalWriter::new()
        let model = ref_writer_new()
        let mut at = 100UL
        for operation_index in 0..<64 {
          let next = state.val * 6364136223846793005UL + 1442695040888963407UL
          state.val = next
          let kind = (next >> 33).to_int() % 10
          let advance = ((next >> 41).to_int() % 65536).to_uint64()
          let argument = (next >> 17).to_int() % 256
          if advance % 16 == 0 {
            at = at + 1000000UL
          } else {
            at = at + advance + 1UL
          }
          let window : Int32 = if argument % 4 == 0 {
            0
          } else if argument % 4 == 1 {
            1
          } else if argument % 4 == 2 {
            2
          } else {
            3
          }
          if kind == 0 {
            writer.begin_turn()
            model.turn_depth.val = model.turn_depth.val + 1
          } else if kind == 1 {
            if model.turn_depth.val > 0 {
              writer.end_turn(at)
              model.end_turn(at)
            }
          } else if kind == 2 {
            writer.record_input(at, at)
            model.retained.val = true
            model.record_entry("input:\{at}:\{at}", false)
          } else if kind == 3 {
            let duration = (argument % 100).to_uint64()
            writer.fold_small_poll(at - duration, at)
            let polls = match model.small_polls.val {
              Some(polls) => polls
              None =>
                { count: 0UL, total: 0UL, since: at - duration, until: at, }
            }
            model.small_polls.val = Some({
              count: polls.count + 1UL,
              total: polls.total + duration,
              since: polls.since.min(at - duration),
              until: polls.until.max(at),
            })
          } else if kind == 4 {
            writer.queued()
            model.runnables.val = model.runnables.val + 1
          } else if kind == 5 {
            if model.runnables.val > 0 {
              writer.finished()
              model.runnables.val = model.runnables.val - 1
            }
          } else if kind == 6 {
            writer.record_frame_pending(window, at)
            model.record_pending(window, at)
          } else if kind == 7 {
            writer.record_window_closed(window, at)
            model.record_closed(window, at)
          } else if kind == 8 {
            writer.record_present(window, at, at, Some(at), true)
            model.record_present(window, at, true)
          } else {
            writer.record_present(window, at, at, None, false)
            model.record_present(window, at, false)
          }
          let actual : Array[String] = writer.drain().map(jw_entry_key)
          if actual != model.entries ||
            writer.turn_depth().to_int() != model.turn_depth.val ||
            writer.retained_since_boundary() != model.retained.val ||
            writer.pending_frame_count().to_int() != model.pending.length() {
            all_match = false
          }
          model.entries.clear()
          checks += 1
          ignore(operation_index)
        }
        ignore(round)
      }
      results[c.id] = Json::object({
        "all_match": Json::boolean(all_match),
        "checks": Json::number(checks.to_double()),
      })
    } else {
      abort("unknown journal writer scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
