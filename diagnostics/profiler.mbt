///|
/// A bounded sample histogram of durations in nanoseconds.
pub struct ProfilerHistogram {
  samples : Array[Int64]
}

///|
pub fn ProfilerHistogram::new() -> ProfilerHistogram {
  { samples: [], }
}

///|
pub fn ProfilerHistogram::record(self : ProfilerHistogram, ns : Int64) -> Unit {
  self.samples.push(ns)
}

///|
pub fn ProfilerHistogram::len(self : ProfilerHistogram) -> Int32 {
  self.samples.length()
}

///|
pub fn ProfilerHistogram::max(self : ProfilerHistogram) -> Int64 {
  let mut result = 0L
  for sample in self.samples {
    if sample > result {
      result = sample
    }
  }
  result
}

///|
pub fn ProfilerHistogram::count_between(
  self : ProfilerHistogram,
  low : Int64,
  high : Int64,
) -> Int64 {
  let mut count = 0L
  for sample in self.samples {
    if sample >= low && sample <= high {
      count += 1L
    }
  }
  count
}

///|
fn histogram_subtract(
  current : ProfilerHistogram,
  earlier : ProfilerHistogram,
) -> ProfilerHistogram {
  let remaining = earlier.samples.copy()
  let result : Array[Int64] = []
  for sample in current.samples {
    let mut removed = false
    let mut index = 0
    while index < remaining.length() {
      if remaining[index] == sample {
        ignore(remaining.remove(index))
        removed = true
        break
      }
      index += 1
    }
    if !removed {
      result.push(sample)
    }
  }
  { samples: result, }
}

///|
/// One drawn window frame.
pub struct ProfilerFrameTiming {
  priv window_id : Int32
  priv dirty_at : Double?
  priv invalidations : Int64
  priv draw_start : Double
  priv draw_end : Double
  priv refresh_interval : Double?
  priv signal_at : Double?
}

///|
pub fn ProfilerFrameTiming::new(
  window_id : Int32,
  dirty_at : Double?,
  invalidations : Int64,
  draw_start : Double,
  draw_end : Double,
  refresh_interval : Double?,
  signal_at : Double?,
) -> ProfilerFrameTiming {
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
pub fn ProfilerFrameTiming::window_id(self : ProfilerFrameTiming) -> Int32 {
  self.window_id
}

///|
pub fn ProfilerFrameTiming::dirty_at(self : ProfilerFrameTiming) -> Double? {
  self.dirty_at
}

///|
pub fn ProfilerFrameTiming::invalidations(self : ProfilerFrameTiming) -> Int64 {
  self.invalidations
}

///|
pub fn ProfilerFrameTiming::draw_start(self : ProfilerFrameTiming) -> Double {
  self.draw_start
}

///|
pub fn ProfilerFrameTiming::draw_end(self : ProfilerFrameTiming) -> Double {
  self.draw_end
}

///|
pub fn ProfilerFrameTiming::draw_duration(self : ProfilerFrameTiming) -> Double {
  self.draw_end - self.draw_start
}

///|
pub fn ProfilerFrameTiming::work_start(self : ProfilerFrameTiming) -> Double? {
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
pub fn ProfilerFrameTiming::work(
  self : ProfilerFrameTiming,
  submitted_at : Double,
) -> Double? {
  match self.work_start() {
    Some(start) =>
      Some(if submitted_at > start { submitted_at - start } else { 0.0 })
    None => None
  }
}

///|
pub fn ProfilerFrameTiming::budget(self : ProfilerFrameTiming) -> Double {
  match self.refresh_interval {
    Some(interval) =>
      if interval > FRAME_BUDGET_FLOOR_HIGH {
        interval
      } else {
        FRAME_BUDGET_FLOOR_HIGH
      }
    None => UNKNOWN_REFRESH_FRAME_BUDGET_HIGH
  }
}

///|
pub fn ProfilerFrameTiming::is_late(
  self : ProfilerFrameTiming,
  submitted_at : Double,
) -> Bool? {
  match self.work(submitted_at) {
    Some(work) => Some(work > self.budget())
    None => None
  }
}

///|
pub fn ProfilerFrameTiming::missed_refreshes(
  self : ProfilerFrameTiming,
  submitted_at : Double,
) -> Int64? {
  let interval = match self.refresh_interval {
    Some(interval) => interval
    None => return None
  }
  let work = match self.work(submitted_at) {
    Some(work) => work
    None => return None
  }
  let refreshes = if interval <= 0.0 {
    1L
  } else {
    (work / interval).ceil().to_int64().max(1L)
  }
  Some(refreshes - 1L)
}

///|
/// One presented window frame.
pub struct ProfilerPresentTiming {
  priv window_id : Int32
  priv present_start : Double
  priv present_end : Double
  priv animation_interval : Double?
}

///|
pub fn ProfilerPresentTiming::window_id(self : ProfilerPresentTiming) -> Int32 {
  self.window_id
}

///|
pub fn ProfilerPresentTiming::present_start(
  self : ProfilerPresentTiming,
) -> Double {
  self.present_start
}

///|
pub fn ProfilerPresentTiming::present_end(
  self : ProfilerPresentTiming,
) -> Double {
  self.present_end
}

///|
pub fn ProfilerPresentTiming::animation_interval(
  self : ProfilerPresentTiming,
) -> Double? {
  self.animation_interval
}

///|
/// A frame event observed while tracing.
pub(all) enum ProfilerFrameEvent {
  ProfilerDrawEvent(ProfilerFrameTiming)
  ProfilerPresentEvent(ProfilerPresentTiming)
}

///|
pub fn ProfilerFrameEvent::window_id(self : ProfilerFrameEvent) -> Int32 {
  match self {
    ProfilerDrawEvent(timing) => timing.window_id
    ProfilerPresentEvent(timing) => timing.window_id
  }
}

///|
const FRAME_BUDGET_FLOOR_HIGH : Double = 8.333333

///|
const UNKNOWN_REFRESH_FRAME_BUDGET_HIGH : Double = 16.666667

///|
fn frame_work_buckets_percent() -> Array[Int64] {
  [25L, 50L, 75L, 100L, 150L, 200L, 400L]
}

///|
/// Per-refresh-interval statistics for drawn and presented frames.
pub struct RefreshIntervalFrames {
  priv refresh_interval : Double?
  priv frames_drawn : Ref[Int64]
  priv draw_duration : ProfilerHistogram
  priv frames_on_time : Ref[Int64]
  priv frames_late : Ref[Int64]
  priv missed_refreshes : Ref[Int64]
  priv frames_unmeasured : Ref[Int64]
  priv work : ProfilerHistogram
  priv input_frames_on_time : Ref[Int64]
  priv input_frames_late : Ref[Int64]
  priv input_work : ProfilerHistogram
}

///|
fn RefreshIntervalFrames::new(
  refresh_interval : Double?,
) -> RefreshIntervalFrames {
  {
    refresh_interval,
    frames_drawn: Ref(0L),
    draw_duration: ProfilerHistogram::new(),
    frames_on_time: Ref(0L),
    frames_late: Ref(0L),
    missed_refreshes: Ref(0L),
    frames_unmeasured: Ref(0L),
    work: ProfilerHistogram::new(),
    input_frames_on_time: Ref(0L),
    input_frames_late: Ref(0L),
    input_work: ProfilerHistogram::new(),
  }
}

///|
pub fn RefreshIntervalFrames::refresh_interval(
  self : RefreshIntervalFrames,
) -> Double? {
  self.refresh_interval
}

///|
pub fn RefreshIntervalFrames::frames_drawn(
  self : RefreshIntervalFrames,
) -> Int64 {
  self.frames_drawn.val
}

///|
pub fn RefreshIntervalFrames::frames_on_time(
  self : RefreshIntervalFrames,
) -> Int64 {
  self.frames_on_time.val
}

///|
pub fn RefreshIntervalFrames::frames_late(
  self : RefreshIntervalFrames,
) -> Int64 {
  self.frames_late.val
}

///|
pub fn RefreshIntervalFrames::missed_refreshes(
  self : RefreshIntervalFrames,
) -> Int64 {
  self.missed_refreshes.val
}

///|
pub fn RefreshIntervalFrames::frames_unmeasured(
  self : RefreshIntervalFrames,
) -> Int64 {
  self.frames_unmeasured.val
}

///|
pub fn RefreshIntervalFrames::draw_duration(
  self : RefreshIntervalFrames,
) -> ProfilerHistogram {
  self.draw_duration
}

///|
pub fn RefreshIntervalFrames::work(
  self : RefreshIntervalFrames,
) -> ProfilerHistogram {
  self.work
}

///|
pub fn RefreshIntervalFrames::input_work(
  self : RefreshIntervalFrames,
) -> ProfilerHistogram {
  self.input_work
}

///|
pub fn RefreshIntervalFrames::input_frames_on_time(
  self : RefreshIntervalFrames,
) -> Int64 {
  self.input_frames_on_time.val
}

///|
pub fn RefreshIntervalFrames::input_frames_late(
  self : RefreshIntervalFrames,
) -> Int64 {
  self.input_frames_late.val
}

///|
fn RefreshIntervalFrames::record_presented_frame(
  self : RefreshIntervalFrames,
  frame : ProfilerFrameTiming,
  submitted_at : Double,
  responded_to_input : Bool,
) -> Unit {
  let work = match frame.work(submitted_at) {
    Some(work) => work
    None => {
      self.frames_unmeasured.val = self.frames_unmeasured.val + 1L
      return
    }
  }
  let late = match frame.is_late(submitted_at) {
    Some(late) => late
    None => return
  }
  self.work.record(work.to_int64())
  if responded_to_input {
    self.input_work.record(work.to_int64())
  }
  let missed = match frame.missed_refreshes(submitted_at) {
    Some(missed) => missed
    None => 0L
  }
  self.missed_refreshes.val = self.missed_refreshes.val + missed
  if late {
    self.frames_late.val = self.frames_late.val + 1L
    if responded_to_input {
      self.input_frames_late.val = self.input_frames_late.val + 1L
    }
  } else {
    self.frames_on_time.val = self.frames_on_time.val + 1L
    if responded_to_input {
      self.input_frames_on_time.val = self.input_frames_on_time.val + 1L
    }
  }
}

///|
/// A snapshot of a window's frame-duration histograms.
pub struct FrameDurationSnapshot {
  priv dirty_to_present : ProfilerHistogram
  priv draw_duration : ProfilerHistogram
  priv present_interval : ProfilerHistogram
  priv by_refresh_interval : Array[RefreshIntervalFrames]
}

///|
pub fn FrameDurationSnapshot::dirty_to_present_histogram(
  self : FrameDurationSnapshot,
) -> ProfilerHistogram {
  self.dirty_to_present
}

///|
pub fn FrameDurationSnapshot::draw_duration_histogram(
  self : FrameDurationSnapshot,
) -> ProfilerHistogram {
  self.draw_duration
}

///|
pub fn FrameDurationSnapshot::present_interval_histogram(
  self : FrameDurationSnapshot,
) -> ProfilerHistogram {
  self.present_interval
}

///|
pub fn FrameDurationSnapshot::by_refresh_interval(
  self : FrameDurationSnapshot,
) -> Array[RefreshIntervalFrames] {
  self.by_refresh_interval.copy()
}

///|
/// A snapshot of a window's input-latency histograms.
pub struct InputLatencySnapshot {
  priv latency_histogram : ProfilerHistogram
  priv events_per_frame_histogram : ProfilerHistogram
  priv mid_draw_events_dropped : Int64
}

///|
pub fn InputLatencySnapshot::latency_histogram(
  self : InputLatencySnapshot,
) -> ProfilerHistogram {
  self.latency_histogram
}

///|
pub fn InputLatencySnapshot::events_per_frame_histogram(
  self : InputLatencySnapshot,
) -> ProfilerHistogram {
  self.events_per_frame_histogram
}

///|
pub fn InputLatencySnapshot::mid_draw_events_dropped(
  self : InputLatencySnapshot,
) -> Int64 {
  self.mid_draw_events_dropped
}

///|
/// One window activity in progress.
priv enum WindowActivity {
  InputActivity(Double)
  DrawActivity(Double)
}

///|
/// Profiling collector for one window. All timestamps are monotonic
/// milliseconds so callers stay platform independent.
pub struct WindowProfiler {
  priv window_id : Int32
  priv active_activities : Array[WindowActivity]
  priv dirty_to_present : ProfilerHistogram
  priv draw_duration : ProfilerHistogram
  priv present_interval : ProfilerHistogram
  priv first_input_at : Ref[Double?]
  priv pending_input_count : Ref[Int64]
  priv input_latency : ProfilerHistogram
  priv events_per_frame : ProfilerHistogram
  priv mid_draw_events_dropped : Ref[Int64]
  priv last_present_at : Ref[Double?]
  priv animating_at_last_present : Ref[Bool]
  priv throttled_since_present : Ref[Bool]
  priv pending_frame : Ref[ProfilerFrameTiming?]
  priv refresh_interval : Ref[Double?]
  priv frame_signal_at : Ref[Double?]
  priv by_refresh_interval : Array[RefreshIntervalFrames]
  priv invalid_before : Ref[Double?]
  priv power_interrupted_draw : Ref[Bool]
}

///|
pub fn WindowProfiler::new(window_id : Int32) -> WindowProfiler {
  {
    window_id,
    active_activities: [],
    dirty_to_present: ProfilerHistogram::new(),
    draw_duration: ProfilerHistogram::new(),
    present_interval: ProfilerHistogram::new(),
    first_input_at: Ref(None),
    pending_input_count: Ref(0L),
    input_latency: ProfilerHistogram::new(),
    events_per_frame: ProfilerHistogram::new(),
    mid_draw_events_dropped: Ref(0L),
    last_present_at: Ref(None),
    animating_at_last_present: Ref(false),
    throttled_since_present: Ref(false),
    pending_frame: Ref(None),
    refresh_interval: Ref(None),
    frame_signal_at: Ref(None),
    by_refresh_interval: [],
    invalid_before: Ref(None),
    power_interrupted_draw: Ref(false),
  }
}

///|
pub fn WindowProfiler::window_id(self : WindowProfiler) -> Int32 {
  self.window_id
}

///|
fn WindowProfiler::sample_valid(self : WindowProfiler, at : Double) -> Bool {
  match self.invalid_before.val {
    Some(bound) => at >= bound
    None => true
  }
}

///|
/// Record a visibility transition. Samples taken before it are no longer valid
/// for cross-boundary measurements.
pub fn WindowProfiler::notify_visibility_change(
  self : WindowProfiler,
  at : Double,
) -> Unit {
  self.invalid_before.val = Some(at)
}

///|
/// Record a power interruption during a draw. The draw is not recorded.
pub fn WindowProfiler::notify_power_suspended(
  self : WindowProfiler,
  at : Double,
) -> Unit {
  self.invalid_before.val = Some(at)
  if self.active_activities.any(fn(activity) {
      match activity {
        DrawActivity(_) => true
        _ => false
      }
    }) {
    self.power_interrupted_draw.val = true
  }
}

///|
/// Record the resumption after a power interruption.
pub fn WindowProfiler::notify_power_awake(
  self : WindowProfiler,
  at : Double,
) -> Unit {
  self.invalid_before.val = Some(at)
}

///|
pub fn WindowProfiler::begin_input(
  self : WindowProfiler,
  kind : String,
  at : Double,
) -> Unit {
  let _ = kind
  self.active_activities.push(InputActivity(at))
}

///|
pub fn WindowProfiler::end_input(
  self : WindowProfiler,
  caused_invalidation : Bool,
  at : Double,
) -> Unit {
  let started_at = match self.active_activities.pop() {
    Some(InputActivity(started_at)) => started_at
    _ => return
  }
  if !caused_invalidation || !self.sample_valid(started_at) {
    return
  }
  match self.first_input_at.val {
    Some(first) =>
      if !self.sample_valid(first) {
        self.first_input_at.val = None
        self.pending_input_count.val = 0L
      }
    None => ()
  }
  let during_draw = self.active_activities.any(fn(activity) {
    match activity {
      DrawActivity(_) => true
      _ => false
    }
  })
  if during_draw {
    self.mid_draw_events_dropped.val = self.mid_draw_events_dropped.val + 1L
  } else {
    if self.first_input_at.val is None {
      self.first_input_at.val = Some(started_at)
    }
    self.pending_input_count.val = self.pending_input_count.val + 1L
  }
  let _ = at
}

///|
pub fn WindowProfiler::set_refresh_interval(
  self : WindowProfiler,
  interval : Double?,
) -> Unit {
  self.refresh_interval.val = interval
}

///|
pub fn WindowProfiler::record_frame_signal(
  self : WindowProfiler,
  at : Double?,
) -> Unit {
  self.frame_signal_at.val = at
}

///|
pub fn WindowProfiler::record_frame_throttled(self : WindowProfiler) -> Unit {
  self.throttled_since_present.val = true
}

///|
pub fn WindowProfiler::begin_draw(self : WindowProfiler, at : Double) -> Unit {
  self.active_activities.push(DrawActivity(at))
}

///|
pub fn WindowProfiler::end_draw(
  self : WindowProfiler,
  dirty_at : Double?,
  invalidations : Int64,
  at : Double,
) -> Double {
  let draw_start = match self.active_activities.pop() {
    Some(DrawActivity(started_at)) => started_at
    _ => return 0.0
  }
  let signal_at = self.frame_signal_at.val
  self.frame_signal_at.val = None
  let dirty_at = match dirty_at {
    Some(dirty) => if self.sample_valid(dirty) { Some(dirty) } else { None }
    None => None
  }
  let timing = ProfilerFrameTiming::new(
    self.window_id,
    dirty_at,
    invalidations,
    draw_start,
    at,
    self.refresh_interval.val,
    signal_at,
  )
  let duration = timing.draw_duration()
  if !self.power_interrupted_draw.val {
    self.record_draw_timing(timing)
  }
  self.power_interrupted_draw.val = false
  duration
}

///|
pub fn WindowProfiler::record_draw_timing(
  self : WindowProfiler,
  timing : ProfilerFrameTiming,
) -> Unit {
  self.record_draw_duration(timing.draw_duration())
  let stats = self.frames_for(timing.refresh_interval)
  stats.frames_drawn.val = stats.frames_drawn.val + 1L
  stats.draw_duration.record(timing.draw_duration().to_int64())
  self.pending_frame.val = Some(timing)
  record_profiler_frame_event(ProfilerDrawEvent(timing))
}

///|
pub fn WindowProfiler::record_draw_duration(
  self : WindowProfiler,
  duration : Double,
) -> Unit {
  self.draw_duration.record(duration.to_int64())
}

///|
fn WindowProfiler::frames_for(
  self : WindowProfiler,
  refresh_interval : Double?,
) -> RefreshIntervalFrames {
  let mut index = 0
  while index < self.by_refresh_interval.length() {
    let matches = match
      (self.by_refresh_interval[index].refresh_interval, refresh_interval) {
      (None, None) => true
      (Some(a), Some(b)) => a == b
      _ => false
    }
    if matches {
      return self.by_refresh_interval[index]
    }
    index += 1
  }
  let created = RefreshIntervalFrames::new(refresh_interval)
  self.by_refresh_interval.push(created)
  created
}

///|
pub fn WindowProfiler::record_present_at(
  self : WindowProfiler,
  present_start : Double,
  present_end : Double,
  window_active : Bool,
  next_frame_scheduled : Bool,
  scene_animating : Bool,
) -> Unit {
  let throttled = self.throttled_since_present.val
  self.throttled_since_present.val = false
  let mut responded_to_input = false
  match self.first_input_at.val {
    Some(first) => {
      if !throttled && self.sample_valid(first) {
        responded_to_input = true
        let latency = present_end - first
        self.input_latency.record(latency.to_int64())
        if self.pending_input_count.val > 0L {
          self.events_per_frame.record(self.pending_input_count.val)
        }
      }
      self.first_input_at.val = None
    }
    None => ()
  }
  self.pending_input_count.val = 0L

  let pending = self.pending_frame.val
  self.pending_frame.val = None
  let frame = match pending {
    Some(timing) =>
      if self.sample_valid(timing.draw_start()) {
        let dirty = match timing.dirty_at() {
          Some(dirty) =>
            if !throttled && self.sample_valid(dirty) {
              Some(dirty)
            } else {
              None
            }
          None => None
        }
        Some(
          ProfilerFrameTiming::new(
            timing.window_id,
            dirty,
            timing.invalidations,
            timing.draw_start,
            timing.draw_end,
            timing.refresh_interval,
            timing.signal_at,
          ),
        )
      } else {
        None
      }
    None => None
  }
  let is_animation_frame = frame is Some(_) || scene_animating
  let mut animation_interval : Double? = None
  if is_animation_frame && self.animating_at_last_present.val && window_active {
    match self.last_present_at.val {
      Some(last) =>
        if self.sample_valid(last) {
          animation_interval = Some(present_end - last)
        }
      None => ()
    }
  }
  let present_timing = {
    window_id: self.window_id,
    present_start,
    present_end,
    animation_interval,
  }
  if is_animation_frame {
    record_profiler_frame_event(ProfilerPresentEvent(present_timing))
  }

  if is_animation_frame {
    match animation_interval {
      Some(interval) => self.present_interval.record(interval.to_int64())
      None => ()
    }
    self.last_present_at.val = Some(present_end)
    self.animating_at_last_present.val = next_frame_scheduled && window_active
  }

  match frame {
    Some(frame) => {
      let stats = self.frames_for(frame.refresh_interval)
      stats.record_presented_frame(frame, present_start, responded_to_input)
      match frame.dirty_at {
        Some(dirty) =>
          self.dirty_to_present.record((present_end - dirty).to_int64())
        None => ()
      }
    }
    None => ()
  }
}

///|
pub fn WindowProfiler::input_latency_snapshot(
  self : WindowProfiler,
) -> InputLatencySnapshot {
  {
    latency_histogram: self.input_latency,
    events_per_frame_histogram: self.events_per_frame,
    mid_draw_events_dropped: self.mid_draw_events_dropped.val,
  }
}

///|
pub fn WindowProfiler::frame_duration_snapshot(
  self : WindowProfiler,
) -> FrameDurationSnapshot {
  {
    dirty_to_present: self.dirty_to_present,
    draw_duration: self.draw_duration,
    present_interval: self.present_interval,
    by_refresh_interval: self.by_refresh_interval.copy(),
  }
}

///|
/// Per-refresh-interval statistics for a snapshot delta.
pub fn RefreshIntervalFrames::since(
  self : RefreshIntervalFrames,
  earlier : RefreshIntervalFrames,
) -> RefreshIntervalFrames {
  {
    refresh_interval: self.refresh_interval,
    frames_drawn: Ref(
      (self.frames_drawn.val - earlier.frames_drawn.val).max(0L),
    ),
    draw_duration: histogram_subtract(self.draw_duration, earlier.draw_duration),
    frames_on_time: Ref(
      (self.frames_on_time.val - earlier.frames_on_time.val).max(0L),
    ),
    frames_late: Ref((self.frames_late.val - earlier.frames_late.val).max(0L)),
    missed_refreshes: Ref(
      (self.missed_refreshes.val - earlier.missed_refreshes.val).max(0L),
    ),
    frames_unmeasured: Ref(
      (self.frames_unmeasured.val - earlier.frames_unmeasured.val).max(0L),
    ),
    work: histogram_subtract(self.work, earlier.work),
    input_frames_on_time: Ref(
      (self.input_frames_on_time.val - earlier.input_frames_on_time.val).max(0L),
    ),
    input_frames_late: Ref(
      (self.input_frames_late.val - earlier.input_frames_late.val).max(0L),
    ),
    input_work: histogram_subtract(self.input_work, earlier.input_work),
  }
}

///|
/// Count values of `histogram` in the buckets delimited by `bounds`, plus a
/// final bucket for values above the last bound.
pub fn profiler_histogram_bucket_counts(
  histogram : ProfilerHistogram,
  bounds : Array[Int64],
) -> Array[Int64] {
  let counts : Array[Int64] = []
  let mut counted = 0L
  for bound in bounds {
    let cumulative = histogram.count_between(0L, bound)
    counts.push((cumulative - counted).max(0L))
    if cumulative > counted {
      counted = cumulative
    }
  }
  counts.push((histogram.len().to_int64() - counted).max(0L))
  counts
}

///|
/// Work bucket bounds, in nanoseconds, for a refresh interval.
pub fn profiler_work_bucket_bounds(refresh_interval : Double) -> Array[Int64] {
  frame_work_buckets_percent().map(fn(percent) {
    (refresh_interval * percent.to_double() / 100.0).to_int64()
  })
}

///|
/// Global frame-event ring and trace state.
priv struct ProfilerTraceState {
  mut enabled : Bool
  mut depth : Int32
  events : Array[ProfilerFrameEvent]
  mut total : Int64
}

///|
let profiler_trace : Ref[ProfilerTraceState] = Ref({
  enabled: false,
  depth: 0,
  events: [],
  total: 0L,
})

///|
fn record_profiler_frame_event(event : ProfilerFrameEvent) -> Unit {
  let state = profiler_trace.val
  if !state.enabled {
    return
  }
  state.events.push(event)
  state.total = state.total + 1L
}

///|
pub fn profiler_trace_enabled() -> Bool {
  profiler_trace.val.enabled
}

///|
/// Enable or disable tracing. Disabling clears retained events.
pub fn profiler_set_trace_enabled(enabled : Bool) -> Unit {
  let state = profiler_trace.val
  state.enabled = enabled
  if !enabled {
    state.events.clear()
    state.total = 0L
  }
}

///|
/// Start a nested trace scope. Returns a token passed to `profiler_release_scope`.
pub fn profiler_trace_scope() -> ProfilerTraceScope {
  let state = profiler_trace.val
  state.depth = state.depth + 1
  state.enabled = true
  { state: profiler_trace, }
}

///|
pub struct ProfilerTraceScope {
  priv state : Ref[ProfilerTraceState]
}

///|
pub fn ProfilerTraceScope::release(self : ProfilerTraceScope) -> Unit {
  self.state.val.depth = (self.state.val.depth - 1).max(0)
  if self.state.val.depth == 0 {
    self.state.val.enabled = false
  }
}

///|
/// Drains frame events recorded after this collector was created.
pub struct FrameTimingCollector {
  priv cursor : Ref[Int64]
}

///|
pub fn FrameTimingCollector::new() -> FrameTimingCollector {
  { cursor: Ref(profiler_trace.val.total), }
}

///|
pub fn FrameTimingCollector::collect_unseen(
  self : FrameTimingCollector,
) -> Array[ProfilerFrameEvent] {
  let events = profiler_trace.val.events.copy()
  let buffer_len = events.length().to_int64()
  let start = self.cursor.val.max(0L)
  let skip = if start > buffer_len { buffer_len } else { start }
  let result : Array[ProfilerFrameEvent] = []
  let mut i = skip.to_int()
  while i < events.length() {
    result.push(events[i])
    i += 1
  }
  self.cursor.val = profiler_trace.val.total
  result
}
