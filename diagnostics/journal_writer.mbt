///|
pub const JOURNAL_FRAME_DEADLINE : UInt64 = 1_000_000UL

///|
pub const JOURNAL_MAX_INTERVAL_EVENTS : Int32 = 16384

///|
/// One foreground journal entry, with times in microseconds since an origin.
pub(all) enum JournalEntry {
  JInput(UInt64, UInt64)
  JAction(UInt64, UInt64)
  JTaskPoll(UInt64, UInt64)
  JDraw(Int32, UInt64, UInt64)
  JSmallPolls(UInt64, UInt64, UInt64, UInt64)
  JPending(Int32, UInt64)
  JClosed(Int32, UInt64)
  JPresent(Int32, UInt64, UInt64)
  JPresented(Int32, UInt64, UInt64, UInt64?)
  JIdle(UInt64)
  JFrameSkipped(Int32, UInt64)
  JPlatformSignal(Int32, UInt64)
  JReentrantSkip(Int32, UInt64)
  JPowerTransition(UInt64)
  JDiscontinuity(UInt64)
}

///|
pub fn JournalEntry::kind(self : JournalEntry) -> String {
  match self {
    JInput(_, _) => "input"
    JAction(_, _) => "action"
    JTaskPoll(_, _) => "task_poll"
    JDraw(_, _, _) => "draw"
    JSmallPolls(_, _, _, _) => "small_polls"
    JPending(_, _) => "pending"
    JClosed(_, _) => "closed"
    JPresent(_, _, _) => "present"
    JPresented(_, _, _, _) => "presented"
    JIdle(_) => "idle"
    JFrameSkipped(_, _) => "frame_skipped"
    JPlatformSignal(_, _) => "platform_signal"
    JReentrantSkip(_, _) => "reentrant_skip"
    JPowerTransition(_) => "power_transition"
    JDiscontinuity(_) => "discontinuity"
  }
}

///|
pub fn JournalWriter::window_dirty(
  self : JournalWriter,
  window : Int32,
) -> UInt64? {
  match self.windows.get(window) {
    Some(state) => state.dirty_at.val
    None => None
  }
}

///|
pub fn JournalWriter::has_window(self : JournalWriter, window : Int32) -> Bool {
  self.windows.contains(window)
}

///|
pub fn JournalWriter::power_changed_at(self : JournalWriter) -> UInt64? {
  self.power_changed_at.val
}

///|
/// The visibility of one tracked window.
pub struct JournalWindowState {
  visibility : Ref[Int32]
  dirty_at : Ref[UInt64?]
  visibility_changed_at : Ref[UInt64?]
}

///|
fn journal_window_state(visibility : Int32) -> JournalWindowState {
  {
    visibility: Ref(visibility),
    dirty_at: Ref(None),
    visibility_changed_at: Ref(None),
  }
}

///|
/// The foreground journal writer state machine.
pub struct JournalWriter {
  priv turn_depth : Ref[Int32]
  priv runnables : Ref[Int32]
  priv windows : Map[Int32, JournalWindowState]
  priv power : Ref[Int32]
  priv power_changed_at : Ref[UInt64?]
  priv retained_since_boundary : Ref[Bool]
  priv small_polls : Ref[(UInt64, UInt64, UInt64, UInt64)?]
  priv entries : Array[JournalEntry]
  priv suspended_clock : Ref[UInt64]
  priv suspended_time : Ref[UInt64?]
}

///|
pub fn JournalWriter::new() -> JournalWriter {
  {
    turn_depth: Ref(0),
    runnables: Ref(0),
    windows: Map([]),
    power: Ref(0),
    power_changed_at: Ref(None),
    retained_since_boundary: Ref(false),
    small_polls: Ref(None),
    entries: [],
    suspended_clock: Ref(0UL),
    suspended_time: Ref(Some(0UL)),
  }
}

///|
pub fn JournalWriter::drain(self : JournalWriter) -> Array[JournalEntry] {
  let drained = self.entries.copy()
  self.entries.clear()
  drained
}

///|
pub fn JournalWriter::queued(self : JournalWriter) -> Unit {
  self.runnables.val = self.runnables.val + 1
}

///|
pub fn JournalWriter::finished(self : JournalWriter) -> Unit {
  if self.runnables.val > 0 {
    self.runnables.val = self.runnables.val - 1
  }
}

///|
fn JournalWriter::push_entry(
  self : JournalWriter,
  entry : JournalEntry,
) -> Unit {
  self.entries.push(entry)
}

///|
fn JournalWriter::flush_small_polls(self : JournalWriter) -> Unit {
  match self.small_polls.val {
    Some((count, total, since, until)) => {
      self.push_entry(JSmallPolls(count, total, since, until))
      self.small_polls.val = None
    }
    None => ()
  }
}

///|
fn JournalWriter::record_entry(
  self : JournalWriter,
  entry : JournalEntry,
) -> Unit {
  self.flush_small_polls()
  let boundary = match entry {
    JIdle(_) => true
    JPresented(_, _, _, _) => true
    JFrameSkipped(_, _) => true
    JPowerTransition(_) => true
    _ => false
  }
  self.push_entry(entry)
  if boundary {
    self.retained_since_boundary.val = false
  }
}

///|
pub fn JournalWriter::begin_turn(self : JournalWriter) -> Unit {
  self.detect_suspend(self.suspended_clock.val)
  self.turn_depth.val = self.turn_depth.val + 1
}

///|
pub fn JournalWriter::turn_depth(self : JournalWriter) -> Int32 {
  self.turn_depth.val
}

///|
pub fn JournalWriter::retained_since_boundary(self : JournalWriter) -> Bool {
  self.retained_since_boundary.val
}

///|
pub fn JournalWriter::pending_frame_count(self : JournalWriter) -> Int32 {
  let mut count = 0
  for window in self.windows.values() {
    if window.dirty_at.val is Some(_) {
      count += 1
    }
  }
  count
}

///|
pub fn JournalWriter::small_polls_pending(self : JournalWriter) -> Bool {
  self.small_polls.val is Some(_)
}

///|
pub fn JournalWriter::advance_test_suspended_time(
  self : JournalWriter,
  delta : UInt64,
) -> Unit {
  self.suspended_clock.val = self.suspended_clock.val + delta
}

///|
fn JournalWriter::detect_suspend(self : JournalWriter, at : UInt64) -> Unit {
  let current = self.suspended_clock.val
  let previous = self.suspended_time.val
  self.suspended_time.val = Some(current)
  match previous {
    Some(previous) =>
      if current >= previous && current - previous >= 50000UL {
        self.interrupt_measurements(at)
      }
    None => ()
  }
}

///|
fn JournalWriter::interrupt_measurements(
  self : JournalWriter,
  at : UInt64,
) -> Unit {
  self.record_entry(JPowerTransition(at))
  self.power_changed_at.val = Some(at)
  for window in self.windows.values() {
    window.dirty_at.val = None
  }
}

///|
pub fn JournalWriter::power_interrupted_since(
  self : JournalWriter,
  start : UInt64,
) -> Bool {
  if self.power.val == 1 {
    return true
  }
  match self.power_changed_at.val {
    Some(at) => start <= at
    None => false
  }
}

///|
/// Record a task poll the way the global recorder does: detect suspends,
/// drop interrupted polls, fold short ones, then close the turn.
pub fn JournalWriter::record_foreground_task_poll(
  self : JournalWriter,
  start : UInt64,
  end : UInt64,
) -> Unit {
  self.detect_suspend(end)
  if self.power_interrupted_since(start) {
    self.end_turn(end)
    return
  }
  if end >= start && end - start >= 100UL {
    self.retained_since_boundary.val = true
    self.record_entry(JTaskPoll(start, end))
  } else {
    self.fold_small_poll(start, end)
  }
  self.end_turn(end)
}

///|
pub fn JournalWriter::has_unexpired_pending_frame(
  self : JournalWriter,
  now : UInt64,
) -> Bool {
  for window in self.windows.values() {
    match window.dirty_at.val {
      Some(dirty_at) =>
        if now >= dirty_at && now - dirty_at >= JOURNAL_FRAME_DEADLINE {
          window.dirty_at.val = None
        }
      None => ()
    }
  }
  self.power.val == 0 && self.window_has_pending()
}

///|
fn JournalWriter::window_has_pending(self : JournalWriter) -> Bool {
  for window in self.windows.values() {
    if window.dirty_at.val is Some(_) {
      return true
    }
  }
  false
}

///|
pub fn JournalWriter::end_turn(self : JournalWriter, ended_at : UInt64) -> Unit {
  if self.turn_depth.val <= 0 {
    return
  }
  self.turn_depth.val = self.turn_depth.val - 1
  if self.turn_depth.val > 0 ||
    self.runnables.val > 0 ||
    self.has_unexpired_pending_frame(ended_at) {
    return
  }
  if !self.retained_since_boundary.val {
    self.small_polls.val = None
    return
  }
  self.record_entry(JIdle(ended_at))
}

///|
pub fn JournalWriter::record_input(
  self : JournalWriter,
  start : UInt64,
  end : UInt64,
) -> Unit {
  self.retained_since_boundary.val = true
  self.record_entry(JInput(start, end))
}

///|
pub fn JournalWriter::record_action(
  self : JournalWriter,
  start : UInt64,
  end : UInt64,
) -> Unit {
  self.retained_since_boundary.val = true
  self.record_entry(JAction(start, end))
}

///|
pub fn JournalWriter::record_task_poll(
  self : JournalWriter,
  start : UInt64,
  end : UInt64,
) -> Unit {
  self.retained_since_boundary.val = true
  self.record_entry(JTaskPoll(start, end))
}

///|
pub fn JournalWriter::record_draw(
  self : JournalWriter,
  window : Int32,
  start : UInt64,
  end : UInt64,
) -> Unit {
  self.retained_since_boundary.val = true
  self.record_entry(JDraw(window, start, end))
}

///|
pub fn JournalWriter::fold_small_poll(
  self : JournalWriter,
  start : UInt64,
  end : UInt64,
) -> Unit {
  match self.small_polls.val {
    Some((count, total, since, until)) =>
      self.small_polls.val = Some(
        (count + 1UL, total + (end - start), since.min(start), until.max(end)),
      )
    None => self.small_polls.val = Some((1UL, end - start, start, end))
  }
}

///|
pub fn JournalWriter::set_visibility(
  self : JournalWriter,
  window : Int32,
  visibility : Int32,
  at : UInt64,
) -> Unit {
  if !self.windows.contains(window) {
    self.windows[window] = journal_window_state(visibility)
  }
  let state = self.windows[window]
  if state.visibility.val != visibility {
    state.visibility.val = visibility
    state.visibility_changed_at.val = Some(at)
    state.dirty_at.val = None
  }
}

///|
pub fn JournalWriter::power_transition(
  self : JournalWriter,
  power : Int32,
  at : UInt64,
) -> Unit {
  if self.power.val == power {
    return
  }
  self.power.val = power
  self.suspended_time.val = Some(self.suspended_clock.val)
  self.interrupt_measurements(at)
}

///|
pub fn JournalWriter::record_window_closed(
  self : JournalWriter,
  window : Int32,
  at : UInt64,
) -> Unit {
  ignore(self.windows.remove(window))
  self.record_entry(JClosed(window, at))
}

///|
pub fn JournalWriter::record_frame_pending(
  self : JournalWriter,
  window : Int32,
  dirty_at : UInt64,
) -> Unit {
  if !self.windows.contains(window) {
    self.windows[window] = journal_window_state(1)
  }
  let state = self.windows[window]
  if self.power.val != 0 || state.visibility.val != 1 {
    return
  }
  match state.dirty_at.val {
    Some(previous) =>
      if dirty_at >= previous && dirty_at - previous < JOURNAL_FRAME_DEADLINE {
        return
      }
    None => ()
  }
  state.dirty_at.val = Some(dirty_at)
  self.record_entry(JPending(window, dirty_at))
}

///|
pub fn JournalWriter::record_frame_skipped(
  self : JournalWriter,
  window : Int32,
  at : UInt64,
) -> Unit {
  if !self.retained_since_boundary.val {
    return
  }
  self.record_entry(JFrameSkipped(window, at))
}

///|
pub fn JournalWriter::record_platform_signal(
  self : JournalWriter,
  window : Int32,
  handled_at : UInt64,
) -> Unit {
  self.push_entry(JPlatformSignal(window, handled_at))
}

///|
pub fn JournalWriter::record_reentrant_skip(
  self : JournalWriter,
  window : Int32,
  at : UInt64,
) -> Unit {
  self.push_entry(JReentrantSkip(window, at))
}

///|
pub fn JournalWriter::record_present(
  self : JournalWriter,
  window : Int32,
  present_start : UInt64,
  present_end : UInt64,
  dirty_at : UInt64?,
  has_frame : Bool,
) -> Unit {
  match self.windows.get(window) {
    Some(state) => state.dirty_at.val = None
    None => ()
  }
  if self.power.val != 0 {
    return
  }
  match self.power_changed_at.val {
    Some(changed_at) => if present_start <= changed_at { return }
    None => ()
  }
  if has_frame {
    self.record_entry(JPresented(window, present_start, present_end, dirty_at))
  } else {
    self.retained_since_boundary.val = true
    self.record_entry(JPresent(window, present_start, present_end))
  }
}

///|
/// The boundary that sealed an interval.
pub(all) enum JournalBoundaryKind {
  JBoundaryIdle
  JBoundaryPresented
  JBoundaryFrameSkipped
  JBoundaryPowerTransition
}

///|
fn journal_boundary_kind_text(kind : JournalBoundaryKind) -> String {
  match kind {
    JBoundaryIdle => "idle"
    JBoundaryPresented => "presented"
    JBoundaryFrameSkipped => "frame_skipped"
    JBoundaryPowerTransition => "power_transition"
  }
}

///|
/// One event span in an interval.
#derive(Eq)
pub(all) struct JournalSpan {
  start : UInt64
  end : UInt64
}

///|
/// One folded small-poll flush span.
#derive(Eq)
pub(all) struct JournalPollSpan {
  since : UInt64
  until : UInt64
  total : UInt64
}

///|
/// A completed journal interval.
pub struct JournalSnapshot {
  priv interval_start : UInt64
  priv interval_end : UInt64
  priv boundary : JournalBoundaryKind
  priv boundary_dirty : UInt64?
  priv events : Array[JournalSpan]
  priv small_polls : Array[JournalPollSpan]
  priv dropped_events : UInt64
  priv discontinuous : Bool
}

///|
pub fn JournalSnapshot::interval_start(self : JournalSnapshot) -> UInt64 {
  self.interval_start
}

///|
pub fn JournalSnapshot::interval_end(self : JournalSnapshot) -> UInt64 {
  self.interval_end
}

///|
pub fn JournalSnapshot::boundary(self : JournalSnapshot) -> String {
  journal_boundary_kind_text(self.boundary)
}

///|
pub fn JournalSnapshot::boundary_dirty_to_present(
  self : JournalSnapshot,
) -> UInt64? {
  self.boundary_dirty
}

///|
pub fn JournalSnapshot::events_len(self : JournalSnapshot) -> Int32 {
  self.events.length()
}

///|
pub fn JournalSnapshot::events(self : JournalSnapshot) -> Array[JournalSpan] {
  self.events.copy()
}

///|
pub fn JournalSnapshot::small_polls(
  self : JournalSnapshot,
) -> Array[JournalPollSpan] {
  self.small_polls.copy()
}

///|
pub fn JournalSealer::interval_start_state(self : JournalSealer) -> UInt64 {
  self.interval_start.val
}

///|
pub fn JournalSealer::events_state(self : JournalSealer) -> Array[JournalSpan] {
  self.events.copy()
}

///|
pub fn JournalSealer::small_polls_state(
  self : JournalSealer,
) -> Array[JournalPollSpan] {
  self.small_polls.copy()
}

///|
pub fn JournalSealer::dropped_events_state(self : JournalSealer) -> UInt64 {
  self.dropped_events.val
}

///|
pub fn JournalSealer::is_discontinuous_state(self : JournalSealer) -> Bool {
  self.discontinuous.val
}

///|
pub fn JournalSnapshot::dropped_events(self : JournalSnapshot) -> UInt64 {
  self.dropped_events
}

///|
pub fn JournalSnapshot::is_discontinuous(self : JournalSnapshot) -> Bool {
  self.discontinuous
}

///|
pub fn JournalSnapshot::last_event_duration(self : JournalSnapshot) -> UInt64? {
  if self.events.length() == 0 {
    None
  } else {
    let event = self.events[self.events.length() - 1]
    Some(event.end - event.start)
  }
}

///|
pub fn JournalSnapshot::occupancy(self : JournalSnapshot) -> UInt64 {
  self.occupancy_within(self.interval_start, self.interval_end)
}

///|
pub fn JournalSnapshot::occupancy_within(
  self : JournalSnapshot,
  window_start : UInt64,
  window_end : UInt64,
) -> UInt64 {
  let spans : Array[JournalSpan] = []
  for event in self.events {
    let start = event.start.max(window_start)
    let end = event.end.min(window_end).max(start)
    spans.push({ start, end, })
  }
  spans.sort_by(fn(left, right) {
    if left.start < right.start {
      -1
    } else if left.start > right.start {
      1
    } else {
      0
    }
  })
  let mut occupied = 0UL
  let mut merged_until : UInt64? = None
  for span in spans {
    let start = match merged_until {
      Some(until) => span.start.max(until)
      None => span.start
    }
    occupied = occupied +
      (if span.end > start { span.end - start } else { 0UL })
    merged_until = Some(
      match merged_until {
        Some(until) => until.max(span.end)
        None => span.end
      },
    )
  }
  let mut apportioned = 0.0
  for flush in self.small_polls {
    let since = flush.since
    let until = flush.until
    let total = flush.total
    if since == until {
      if since >= window_start && since <= window_end {
        apportioned = apportioned + total.to_double()
      }
    } else {
      let overlap_start = since.max(window_start)
      let overlap_end = until.min(window_end).max(overlap_start)
      let overlap = (overlap_end - overlap_start).to_double()
      let span = (until - since).to_double()
      apportioned = apportioned + total.to_double() * (overlap / span)
    }
  }
  occupied + apportioned.round().to_uint64()
}

///|
pub fn JournalSnapshot::busy_fraction(self : JournalSnapshot) -> Double {
  let interval = self.interval_end - self.interval_start
  if interval == 0UL {
    1.0
  } else {
    (self.occupancy().to_double() / interval.to_double()).min(1.0)
  }
}

///|
/// A pure state machine that groups journal entries into snapshots.
pub struct JournalSealer {
  priv interval_start : Ref[UInt64]
  priv events : Array[JournalSpan]
  priv small_polls : Array[JournalPollSpan]
  priv dropped_events : Ref[UInt64]
  priv discontinuous : Ref[Bool]
}

///|
pub fn JournalSealer::new(start : UInt64) -> JournalSealer {
  {
    interval_start: Ref(start),
    events: [],
    small_polls: [],
    dropped_events: Ref(0UL),
    discontinuous: Ref(false),
  }
}

///|
pub fn JournalSealer::note_lost(self : JournalSealer, lost : UInt64) -> Unit {
  self.dropped_events.val = self.dropped_events.val + lost
  if lost > 0UL {
    self.discontinuous.val = true
  }
}

///|
fn JournalSealer::is_empty(self : JournalSealer) -> Bool {
  self.events.length() == 0 &&
  self.small_polls.length() == 0 &&
  self.dropped_events.val == 0UL &&
  !self.discontinuous.val
}

///|
fn JournalSealer::push_event(
  self : JournalSealer,
  start : UInt64,
  end : UInt64,
) -> Unit {
  if self.events.length() >= JOURNAL_MAX_INTERVAL_EVENTS {
    self.dropped_events.val = self.dropped_events.val + 1UL
  } else {
    self.events.push({ start, end, })
  }
}

///|
fn JournalSealer::push_small_polls(
  self : JournalSealer,
  count : UInt64,
  total : UInt64,
  since : UInt64,
  until : UInt64,
) -> Unit {
  if self.small_polls.length() >= JOURNAL_MAX_INTERVAL_EVENTS {
    let last_index = self.small_polls.length() - 1
    let last = self.small_polls[last_index]
    self.small_polls[last_index] = {
      since: last.since.min(since),
      until: last.until.max(until),
      total: last.total + total,
    }
    ignore(count)
  } else {
    self.small_polls.push({ since, until, total, })
  }
}

///|
fn JournalSealer::seal(
  self : JournalSealer,
  ended : UInt64,
  boundary : JournalBoundaryKind,
  boundary_dirty : UInt64?,
) -> JournalSnapshot {
  let snapshot = {
    interval_start: self.interval_start.val,
    interval_end: ended,
    boundary,
    boundary_dirty,
    events: self.events.copy(),
    small_polls: self.small_polls.copy(),
    dropped_events: self.dropped_events.val,
    discontinuous: self.discontinuous.val,
  }
  self.events.clear()
  self.small_polls.clear()
  self.dropped_events.val = 0UL
  self.discontinuous.val = false
  self.interval_start.val = ended
  snapshot
}

///|
/// Process a batch of entries, returning snapshots completed by boundaries.
pub fn JournalSealer::push_entries(
  self : JournalSealer,
  entries : Array[JournalEntry],
) -> Array[JournalSnapshot] {
  let snapshots : Array[JournalSnapshot] = []
  for entry in entries {
    match entry {
      JInput(start, end) => self.push_event_or_shift(start, end)
      JAction(start, end) => self.push_event_or_shift(start, end)
      JTaskPoll(start, end) => self.push_event_or_shift(start, end)
      JDraw(_, start, end) => self.push_event_or_shift(start, end)
      JPresent(_, start, end) => self.push_event_or_shift(start, end)
      JSmallPolls(count, total, since, until) => {
        if self.is_empty() {
          self.interval_start.val = self.interval_start.val.max(since)
        }
        self.push_small_polls(count, total, since, until)
      }
      JPending(_, _) => ()
      JClosed(_, _) => ()
      JPlatformSignal(_, _) => ()
      JReentrantSkip(_, _) => ()
      JPowerTransition(at) =>
        if self.is_empty() {
          self.interval_start.val = self.interval_start.val.max(at)
        } else {
          snapshots.push(self.seal(at, JBoundaryPowerTransition, None))
        }
      JPresented(_, present_start, present_end, dirty) => {
        if self.is_empty() {
          self.interval_start.val = self.interval_start.val.max(present_start)
        }
        self.push_event(present_start, present_end)
        snapshots.push(
          self.seal(
            present_end,
            JBoundaryPresented,
            match dirty {
              Some(dirty_at) =>
                if present_end >= dirty_at {
                  Some(present_end - dirty_at)
                } else {
                  None
                }
              None => None
            },
          ),
        )
      }
      JIdle(at) =>
        if self.is_empty() {
          self.interval_start.val = self.interval_start.val.max(at)
        } else {
          snapshots.push(self.seal(at, JBoundaryIdle, None))
        }
      JFrameSkipped(_, at) =>
        if self.is_empty() {
          self.interval_start.val = self.interval_start.val.max(at)
        } else {
          snapshots.push(self.seal(at, JBoundaryFrameSkipped, None))
        }
      JDiscontinuity(lost) => self.note_lost(lost)
    }
  }
  snapshots
}

///|
fn JournalSealer::push_event_or_shift(
  self : JournalSealer,
  start : UInt64,
  end : UInt64,
) -> Unit {
  if self.is_empty() {
    self.interval_start.val = self.interval_start.val.max(start)
  }
  self.push_event(start, end)
}
