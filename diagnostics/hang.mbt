///|
/// A drawn window frame in a hang snapshot.
pub struct HangFrameTiming {
  priv window_id : Int32
  priv dirty_at : Double?
  priv invalidations : Int64
  priv draw_start : Double
  priv draw_end : Double
  priv refresh_interval : Double?
  priv signal_at : Double?
}

///|
pub fn hang_frame_timing(
  window_id : Int32,
  dirty_at : Double?,
  invalidations : Int64,
  draw_start : Double,
  draw_end : Double,
  refresh_interval : Double?,
  signal_at : Double?,
) -> HangFrameTiming {
  {
    window_id,
    dirty_at,
    invalidations,
    draw_start,
    draw_end,
    refresh_interval,
    signal_at,
  }
}

///|
pub fn HangFrameTiming::window_id(self : HangFrameTiming) -> Int32 {
  self.window_id
}

///|
pub fn HangFrameTiming::dirty_at(self : HangFrameTiming) -> Double? {
  self.dirty_at
}

///|
pub fn HangFrameTiming::invalidations(self : HangFrameTiming) -> Int64 {
  self.invalidations
}

///|
pub fn HangFrameTiming::draw_start(self : HangFrameTiming) -> Double {
  self.draw_start
}

///|
pub fn HangFrameTiming::draw_end(self : HangFrameTiming) -> Double {
  self.draw_end
}

///|
pub fn HangFrameTiming::refresh_interval(self : HangFrameTiming) -> Double? {
  self.refresh_interval
}

///|
pub fn HangFrameTiming::work_start(self : HangFrameTiming) -> Double? {
  let signal = match self.signal_at {
    Some(signal) => signal
    None => return None
  }
  Some(
    match self.dirty_at {
      Some(dirty) => if dirty > signal { dirty } else { signal }
      None => signal
    },
  )
}

///|
pub fn HangFrameTiming::budget(self : HangFrameTiming) -> Double {
  match self.refresh_interval {
    Some(interval) => if interval > 8.333333 { interval } else { 8.333333 }
    None => 16.666667
  }
}

///|
pub fn HangFrameTiming::is_late(
  self : HangFrameTiming,
  submitted_at : Double,
) -> Bool {
  match self.work_start() {
    Some(start) => submitted_at - start > self.budget()
    None => false
  }
}

///|
pub fn HangFrameTiming::dirty_to_draw_duration(
  self : HangFrameTiming,
) -> Double? {
  match self.dirty_at {
    Some(dirty) => Some(self.draw_end - dirty)
    None => None
  }
}

///|
/// A platform presentation in a hang snapshot.
pub struct HangPresentTiming {
  priv window_id : Int32
  priv present_start : Double
  priv present_end : Double
}

///|
pub fn hang_present_timing(
  window_id : Int32,
  present_start : Double,
  present_end : Double,
) -> HangPresentTiming {
  { window_id, present_start, present_end, }
}

///|
pub fn HangPresentTiming::window_id(self : HangPresentTiming) -> Int32 {
  self.window_id
}

///|
pub fn HangPresentTiming::present_start(self : HangPresentTiming) -> Double {
  self.present_start
}

///|
pub fn HangPresentTiming::present_end(self : HangPresentTiming) -> Double {
  self.present_end
}

///|
/// One foreground event in a hang snapshot.
pub(all) enum HangEvent {
  HangTaskPoll(Double, Double)
  HangAction(String, Double, Double)
  HangInput(String, Double, Double, Bool)
  HangDraw(HangFrameTiming)
  HangPresent(HangPresentTiming)
}

///|
pub fn HangEvent::start_time(self : HangEvent) -> Double {
  match self {
    HangTaskPoll(start, _) => start
    HangAction(_, start, _) => start
    HangInput(_, start, _, _) => start
    HangDraw(frame) => frame.draw_start
    HangPresent(presentation) => presentation.present_start
  }
}

///|
pub fn HangEvent::end_time(self : HangEvent) -> Double {
  match self {
    HangTaskPoll(_, end) => end
    HangAction(_, _, end) => end
    HangInput(_, _, end, _) => end
    HangDraw(frame) => frame.draw_end
    HangPresent(presentation) => presentation.present_end
  }
}

///|
pub fn HangEvent::duration(self : HangEvent) -> Double {
  self.end_time() - self.start_time()
}

///|
/// Aggregate of task polls below the journal floor.
pub struct HangSmallPoll {
  priv count : Int64
  priv total : Double
  priv since : Double
  priv until : Double
}

///|
pub fn hang_small_poll(
  count : Int64,
  total : Double,
  since : Double,
  until : Double,
) -> HangSmallPoll {
  { count, total, since, until, }
}

///|
/// An explicit interval boundary.
pub(all) enum HangBoundary {
  HangPresented(HangFrameTiming, HangPresentTiming)
  HangIdle(Double)
  HangFrameSkipped(Double)
  HangPowerTransition(Double)
}

///|
pub fn HangBoundary::end_time(self : HangBoundary) -> Double {
  match self {
    HangPresented(_, presentation) => presentation.present_end
    HangIdle(ended_at) => ended_at
    HangFrameSkipped(at) => at
    HangPowerTransition(ended_at) => ended_at
  }
}

///|
pub fn HangBoundary::dirty_at(self : HangBoundary) -> Double? {
  match self {
    HangPresented(frame, _) => frame.dirty_at
    _ => None
  }
}

///|
/// One sealed interval.
pub struct HangSnapshot {
  priv interval_start : Double
  priv boundary : HangBoundary
  priv events : Array[HangEvent]
  priv small_polls : Array[HangSmallPoll]
  priv dropped_events : Int64
  priv journal_discontinuous : Bool
}

///|
pub fn hang_snapshot(
  interval_start : Double,
  boundary : HangBoundary,
  events : Array[HangEvent],
  small_polls : Array[HangSmallPoll],
  dropped_events : Int64,
  journal_discontinuous : Bool,
) -> HangSnapshot {
  {
    interval_start,
    boundary,
    events,
    small_polls,
    dropped_events,
    journal_discontinuous,
  }
}

///|
pub fn HangSnapshot::interval_start(self : HangSnapshot) -> Double {
  self.interval_start
}

///|
pub fn HangSnapshot::boundary(self : HangSnapshot) -> HangBoundary {
  self.boundary
}

///|
pub fn HangSnapshot::events(self : HangSnapshot) -> Array[HangEvent] {
  self.events.copy()
}

///|
pub fn HangSnapshot::dropped_events(self : HangSnapshot) -> Int64 {
  self.dropped_events
}

///|
pub fn HangSnapshot::journal_discontinuous(self : HangSnapshot) -> Bool {
  self.journal_discontinuous
}

///|
fn HangSnapshot::interval_end(self : HangSnapshot) -> Double {
  self.boundary.end_time()
}

///|
fn HangSnapshot::small_poll_count(self : HangSnapshot) -> Int64 {
  let mut count = 0L
  for flush in self.small_polls {
    count += flush.count
  }
  count
}

///|
fn HangSnapshot::small_poll_total(self : HangSnapshot) -> Double {
  let mut total = 0.0
  for flush in self.small_polls {
    total += flush.total
  }
  total
}

///|
fn HangSnapshot::occupancy_within(
  self : HangSnapshot,
  start : Double,
  end : Double,
) -> Double {
  let mut occupied = 0.0
  for event in self.events {
    let event_start = event.start_time()
    let event_end = event.end_time()
    let overlap = (if event_end < end { event_end } else { end }) -
      (if event_start > start { event_start } else { start })
    if overlap > 0.0 {
      occupied += overlap
    }
  }
  for flush in self.small_polls {
    let overlap = (if flush.until < end { flush.until } else { end }) -
      (if flush.since > start { flush.since } else { start })
    let span = flush.until - flush.since
    if overlap > 0.0 && span > 0.0 {
      occupied += flush.total * (overlap / span)
    }
  }
  occupied
}

///|
/// The detection rule that qualified an interval.
#derive(Eq)
pub(all) enum HangTrigger {
  HangThreshold
  HangLateFrame
  HangBlockingWork
}

///|
pub fn HangTrigger::as_str(self : HangTrigger) -> String {
  match self {
    HangThreshold => "threshold"
    HangLateFrame => "late_frame"
    HangBlockingWork => "blocking_work"
  }
}

///|
/// One sealed interval that contained a hang.
pub struct HangIncident {
  priv snapshot : HangSnapshot
  priv trigger : HangTrigger
  priv contributors : Array[HangEvent]
}

///|
pub fn HangIncident::trigger(self : HangIncident) -> HangTrigger {
  self.trigger
}

///|
pub fn HangIncident::contributors(self : HangIncident) -> Array[HangEvent] {
  self.contributors.copy()
}

///|
fn HangIncident::active_window(self : HangIncident) -> (Double, Double) {
  let snapshot = self.snapshot
  let dirty_at = snapshot.boundary.dirty_at()
  let mut earliest : Double? = None
  for event in self.contributors {
    match earliest {
      Some(value) =>
        if event.start_time() < value {
          earliest = Some(event.start_time())
        }
      None => earliest = Some(event.start_time())
    }
  }
  let start = match (dirty_at, earliest) {
    (Some(dirty), Some(earliest)) =>
      if dirty < earliest {
        dirty
      } else {
        earliest
      }
    (Some(dirty), None) => dirty
    (None, Some(earliest)) => earliest
    (None, None) => snapshot.interval_start
  }
  (start, snapshot.interval_end())
}

///|
/// Detect an incident in a sealed interval.
pub fn hang_detect(
  snapshot : HangSnapshot,
  threshold : Double,
  frame_budget : Double,
) -> HangIncident? {
  let at_least = fn(minimum : Double) {
    let picked : Array[HangEvent] = []
    for event in snapshot.events {
      if event.duration() >= minimum {
        picked.push(event)
      }
    }
    picked
  }
  let mut contributors = at_least(threshold)
  let measured = match snapshot.boundary {
    HangPresented(frame, presentation) =>
      match frame.work_start() {
        Some(work_start) => Some((frame, presentation, work_start))
        None => None
      }
    _ => None
  }
  let trigger = if contributors.length() > 0 {
    HangThreshold
  } else if measured is Some(_) {
    let (frame, presentation, work_start) = match measured {
      Some(value) => value
      None => abort("measured frame")
    }
    let submitted_at = presentation.present_start
    if snapshot.journal_discontinuous || !frame.is_late(submitted_at) {
      return None
    }
    let overlapping : Array[HangEvent] = []
    for event in snapshot.events {
      if event.end_time() > work_start && event.start_time() < submitted_at {
        overlapping.push(event)
      }
    }
    contributors = overlapping
    HangLateFrame
  } else {
    contributors = at_least(frame_budget)
    if contributors.length() == 0 {
      return None
    }
    HangBlockingWork
  }
  // Longest first.
  let sorted : Array[HangEvent] = []
  let remaining = contributors.copy()
  while remaining.length() > 0 {
    let mut best_index = 0
    let mut best_duration = remaining[0].duration()
    for index in 1..<remaining.length() {
      if remaining[index].duration() > best_duration {
        best_duration = remaining[index].duration()
        best_index = index
      }
    }
    sorted.push(remaining[best_index])
    ignore(remaining.remove(best_index))
  }
  Some({ snapshot, trigger, contributors: sorted, })
}

///|
/// Whether an event kind is deliberate input rather than a passive pointer
/// event.
fn is_deliberate_input(kind : String) -> Bool {
  kind != "mouse_move" && kind != "mouse_exited" && kind != "mouse_pressure"
}

///|
pub const HANG_ACTIVE_USE_WINDOW : Double = 60000.0

///|
/// Accumulates the time the user was actively using the app.
pub struct HangActiveUse {
  priv recent_inputs : Array[Double]
  priv accounted_until : Ref[Double?]
  priv active_until : Ref[Double?]
  priv first_input : Ref[Double?]
  priv last_input : Ref[Double?]
  priv suspended : Ref[Bool]
}

///|
pub fn HangActiveUse::new() -> HangActiveUse {
  {
    recent_inputs: [],
    accounted_until: Ref(None),
    active_until: Ref(None),
    first_input: Ref(None),
    last_input: Ref(None),
    suspended: Ref(false),
  }
}

///|
pub fn HangActiveUse::observe(self : HangActiveUse, event : HangEvent) -> Unit {
  match event {
    HangInput(kind, start, end, _) =>
      if is_deliberate_input(kind) {
        self.recent_inputs.push(end)
        if self.first_input.val is None {
          self.first_input.val = Some(start)
        }
        self.last_input.val = Some(
          match self.last_input.val {
            Some(last) => if end > last { end } else { last }
            None => end
          },
        )
      }
    _ => ()
  }
}

///|
pub fn HangActiveUse::observe_power_transition(self : HangActiveUse) -> Unit {
  self.suspended.val = true
}

///|
pub fn HangActiveUse::debug_state(
  self : HangActiveUse,
) -> (Double?, Double?, Double?, Double?) {
  (
    self.accounted_until.val,
    self.active_until.val,
    self.first_input.val,
    self.last_input.val,
  )
}

///|
pub fn HangActiveUse::was_active_during(
  self : HangActiveUse,
  start : Double,
  end : Double,
) -> Bool {
  let since = start - HANG_ACTIVE_USE_WINDOW
  for input in self.recent_inputs {
    if input >= since && input <= end {
      return true
    }
  }
  false
}

///|
pub fn HangActiveUse::take(
  self : HangActiveUse,
  now : Double,
  max_elapsed : Double,
) -> Double {
  let retained_since = now - HANG_ACTIVE_USE_WINDOW * 10.0
  while self.recent_inputs.length() > 0 &&
        self.recent_inputs[0] < retained_since {
    ignore(self.recent_inputs.remove(0))
  }
  let since = self.accounted_until.val
  self.accounted_until.val = Some(now)
  let previous_until = self.active_until.val
  let first_input = self.first_input.val
  self.first_input.val = None
  let last_input = self.last_input.val
  self.last_input.val = None
  match last_input {
    Some(last) => {
      let until = last + HANG_ACTIVE_USE_WINDOW
      self.active_until.val = Some(
        match previous_until {
          Some(previous) => if previous > until { previous } else { until }
          None => until
        },
      )
    }
    None => ()
  }
  let was_suspended = self.suspended.val
  self.suspended.val = false
  match since {
    None => return 0.0
    Some(since) => {
      if was_suspended {
        return 0.0
      }
      let continued_until = match previous_until {
        Some(until) => {
          let capped = if until < now { until } else { now }
          if capped > since {
            capped
          } else {
            since
          }
        }
        None => since
      }
      let mut active = continued_until - since
      match (first_input, self.active_until.val) {
        (Some(first), Some(active_until)) => {
          let start = if first > continued_until {
            first
          } else {
            continued_until
          }
          let end = if active_until < now { active_until } else { now }
          if end > start {
            active += end - start
          }
        }
        _ => ()
      }
      if active > max_elapsed {
        max_elapsed
      } else {
        active
      }
    }
  }
}

///|
/// A serialized contributor.
pub(all) enum SerializedHangContributor {
  SerializedTaskPoll(Double, Double, Int32)
  SerializedAction(String, Double, Double, Int32)
  SerializedInput(String, Double, Double, Bool, Int32)
  SerializedDraw(Int32, Double, Double, Double?, Int64, Int32)
  SerializedPresent(Int32, Double, Double, Int32)
}

///|
/// A serialized incident.
pub struct SerializedHangIncident {
  priv phase : String
  priv trigger : HangTrigger
  priv during_active_use : Bool
  priv start_ms : Double
  priv active_ms : Double
  priv stall_ms : Double
  priv dirty_to_present_ms : Double?
  priv sealed_by : String
  priv busy_fraction : Double
  priv event_count : Int32
  priv small_poll_count : Int64
  priv small_poll_total_ms : Double
  priv dropped_events : Int64
  priv journal_discontinuous : Bool
  priv contributors : Array[SerializedHangContributor]
  priv contributors_elided : Int32
}

///|
pub fn SerializedHangIncident::phase(self : SerializedHangIncident) -> String {
  self.phase
}

///|
pub fn SerializedHangIncident::trigger(
  self : SerializedHangIncident,
) -> HangTrigger {
  self.trigger
}

///|
pub fn SerializedHangIncident::during_active_use(
  self : SerializedHangIncident,
) -> Bool {
  self.during_active_use
}

///|
pub fn SerializedHangIncident::start_ms(
  self : SerializedHangIncident,
) -> Double {
  self.start_ms
}

///|
pub fn SerializedHangIncident::active_ms(
  self : SerializedHangIncident,
) -> Double {
  self.active_ms
}

///|
pub fn SerializedHangIncident::stall_ms(
  self : SerializedHangIncident,
) -> Double {
  self.stall_ms
}

///|
pub fn SerializedHangIncident::dirty_to_present_ms(
  self : SerializedHangIncident,
) -> Double? {
  self.dirty_to_present_ms
}

///|
pub fn SerializedHangIncident::sealed_by(
  self : SerializedHangIncident,
) -> String {
  self.sealed_by
}

///|
pub fn SerializedHangIncident::busy_fraction(
  self : SerializedHangIncident,
) -> Double {
  self.busy_fraction
}

///|
pub fn SerializedHangIncident::event_count(
  self : SerializedHangIncident,
) -> Int32 {
  self.event_count
}

///|
pub fn SerializedHangIncident::small_poll_count(
  self : SerializedHangIncident,
) -> Int64 {
  self.small_poll_count
}

///|
pub fn SerializedHangIncident::small_poll_total_ms(
  self : SerializedHangIncident,
) -> Double {
  self.small_poll_total_ms
}

///|
pub fn SerializedHangIncident::dropped_events(
  self : SerializedHangIncident,
) -> Int64 {
  self.dropped_events
}

///|
pub fn SerializedHangIncident::journal_discontinuous(
  self : SerializedHangIncident,
) -> Bool {
  self.journal_discontinuous
}

///|
pub fn SerializedHangIncident::contributors(
  self : SerializedHangIncident,
) -> Array[SerializedHangContributor] {
  self.contributors.copy()
}

///|
pub fn SerializedHangIncident::contributors_elided(
  self : SerializedHangIncident,
) -> Int32 {
  self.contributors_elided
}

///|
fn hang_nesting_depth(event : HangEvent, events : Array[HangEvent]) -> Int32 {
  let start = event.start_time()
  let end = event.end_time()
  let mut depth = 0
  for other in events {
    let other_start = other.start_time()
    let other_end = other.end_time()
    if other_start <= start &&
      end <= other_end &&
      (other_start < start || end < other_end) {
      depth += 1
    }
  }
  depth
}

///|
fn hang_as_millis(value : Double) -> Double {
  (value * 1000.0).round() / 1000.0
}

///|
/// Convert an incident into its stable report form.
pub fn hang_serialize(
  startup : Double,
  incident : HangIncident,
  max_contributors : Int32,
  first_present_at : Double?,
) -> SerializedHangIncident {
  let snapshot = incident.snapshot
  let (active_start, active_end) = incident.active_window()
  let active = active_end - active_start
  let busy_fraction = if active == 0.0 {
    1.0
  } else {
    let fraction = snapshot.occupancy_within(active_start, active_end) / active
    if fraction > 1.0 {
      1.0
    } else {
      fraction
    }
  }
  let phase = match first_present_at {
    Some(first) => if active_start >= first { "steady" } else { "startup" }
    None => "startup"
  }
  let sealed_by = match snapshot.boundary {
    HangPresented(_, _) => "present"
    HangIdle(_) => "idle"
    HangFrameSkipped(_) => "frame_skipped"
    HangPowerTransition(_) => "power_transition"
  }
  let dirty_to_present = match snapshot.boundary {
    HangPresented(frame, presentation) =>
      match frame.dirty_at {
        Some(dirty) => Some(presentation.present_end - dirty)
        None => None
      }
    _ => None
  }
  let kept : Array[HangEvent] = []
  let mut index = 0
  while index < incident.contributors.length() && index < max_contributors {
    kept.push(incident.contributors[index])
    index += 1
  }
  // Sort kept contributors by start time.
  let ordered : Array[HangEvent] = []
  let remaining = kept.copy()
  while remaining.length() > 0 {
    let mut best = 0
    for i in 1..<remaining.length() {
      if remaining[i].start_time() < remaining[best].start_time() {
        best = i
      }
    }
    ordered.push(remaining[best])
    ignore(remaining.remove(best))
  }
  let contributors : Array[SerializedHangContributor] = []
  for event in ordered {
    let depth = hang_nesting_depth(event, snapshot.events)
    let start = hang_as_millis(event.start_time() - startup)
    let duration = hang_as_millis(event.duration())
    match event {
      HangTaskPoll(_, _) =>
        contributors.push(SerializedTaskPoll(start, duration, depth))
      HangAction(name, _, _) =>
        contributors.push(SerializedAction(name, start, duration, depth))
      HangInput(kind, _, _, invalidated) =>
        contributors.push(
          SerializedInput(kind, start, duration, invalidated, depth),
        )
      HangDraw(frame) =>
        contributors.push(
          SerializedDraw(
            frame.window_id,
            start,
            duration,
            match frame.dirty_to_draw_duration() {
              Some(value) => Some(hang_as_millis(value))
              None => None
            },
            frame.invalidations,
            depth,
          ),
        )
      HangPresent(presentation) =>
        contributors.push(
          SerializedPresent(presentation.window_id, start, duration, depth),
        )
    }
  }
  {
    phase,
    trigger: incident.trigger,
    during_active_use: false,
    start_ms: hang_as_millis(active_start - startup),
    active_ms: hang_as_millis(active),
    stall_ms: match incident.contributors {
      [first, ..] => hang_as_millis(first.duration())
      [] => 0.0
    },
    dirty_to_present_ms: match dirty_to_present {
      Some(value) => Some(hang_as_millis(value))
      None => None
    },
    sealed_by,
    busy_fraction: (busy_fraction * 1000.0).round() / 1000.0,
    event_count: snapshot.events.length(),
    small_poll_count: snapshot.small_poll_count(),
    small_poll_total_ms: hang_as_millis(snapshot.small_poll_total()),
    dropped_events: snapshot.dropped_events,
    journal_discontinuous: snapshot.journal_discontinuous,
    contributors,
    contributors_elided: incident.contributors.length() - kept.length(),
  }
}

///|
/// A latch for the first observed presentation.
pub struct HangFirstPresent {
  priv first_present_at : Ref[Double?]
}

///|
pub fn HangFirstPresent::new() -> HangFirstPresent {
  { first_present_at: Ref(None), }
}

///|
pub fn HangFirstPresent::observe(
  self : HangFirstPresent,
  present_end : Double,
) -> Unit {
  if self.first_present_at.val is None {
    self.first_present_at.val = Some(present_end)
  }
}

///|
pub fn HangFirstPresent::first_present_at(self : HangFirstPresent) -> Double? {
  self.first_present_at.val
}
