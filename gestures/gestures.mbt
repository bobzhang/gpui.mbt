///|
#derive(Eq)
pub(all) struct GesturePoint {
  x : Double
  y : Double
}

///|
pub fn gesture_point(x : Double, y : Double) -> GesturePoint {
  { x, y, }
}

///|
pub fn GesturePoint::magnitude(self : GesturePoint) -> Double {
  @math.pow(self.x * self.x + self.y * self.y, 0.5)
}

///|
pub fn GesturePoint::is_zero(self : GesturePoint) -> Bool {
  self.x == 0.0 && self.y == 0.0
}

///|
pub fn GesturePoint::dot(self : GesturePoint, other : GesturePoint) -> Double {
  self.x * other.x + self.y * other.y
}

///|
#derive(Eq)
pub(all) enum GestureAxis {
  Vertical
  Horizontal
}

///|
#derive(Eq)
pub(all) enum GestureTouchPhase {
  Started
  Moved
  Ended
  Cancelled
}

///|
fn dominant_axis(delta : GesturePoint) -> GestureAxis {
  if delta.x.abs() <= delta.y.abs() {
    Vertical
  } else {
    Horizontal
  }
}

///|
fn lock_delta_to_axis(delta : GesturePoint, axis : GestureAxis) -> GesturePoint {
  match axis {
    Vertical => { x: 0.0, y: delta.y, }
    Horizontal => { x: delta.x, y: 0.0, }
  }
}

///|
fn movements_oppose(left : GesturePoint, right : GesturePoint) -> Bool {
  left.dot(right) < 0.0
}

///|
pub const SCROLL_EVENT_SEPARATION_MS : Double = 28.0

///|
/// Tracks the dominant axis across the events in a scroll gesture.
pub struct OngoingScroll {
  priv last_event : Ref[Double?]
  priv axis : Ref[GestureAxis?]
}

///|
pub fn OngoingScroll::new() -> OngoingScroll {
  { last_event: Ref(None), axis: Ref(None), }
}

///|
pub fn OngoingScroll::axis(self : OngoingScroll) -> GestureAxis? {
  self.axis.val
}

///|
/// Filter `delta` to the dominant axis of the current gesture. Returns the
/// filtered delta.
pub fn OngoingScroll::filter_at(
  self : OngoingScroll,
  delta : GesturePoint,
  touch_phase : GestureTouchPhase,
  now : Double,
) -> GesturePoint {
  let unlock_percent = 1.9
  let unlock_lower_bound = 6.0
  if touch_phase == Ended || touch_phase == Cancelled {
    self.last_event.val = None
    self.axis.val = None
    return delta
  }
  let x = delta.x.abs()
  let y = delta.y.abs()
  if x == 0.0 && y == 0.0 {
    if touch_phase == Started {
      self.last_event.val = None
      self.axis.val = None
    }
    return delta
  }
  let starts_new_gesture = touch_phase == Started ||
    (match self.last_event.val {
      None => true
      Some(last) => now - last >= SCROLL_EVENT_SEPARATION_MS
    })
  let mut axis = self.axis.val
  if starts_new_gesture {
    axis = Some(dominant_axis(delta))
  } else if x.max(y) >= unlock_lower_bound {
    match axis {
      Some(Vertical) => if x > y && x >= y * unlock_percent { axis = None }
      Some(Horizontal) => if y > x && y >= x * unlock_percent { axis = None }
      None => ()
    }
  }
  self.last_event.val = Some(now)
  self.axis.val = axis
  match axis {
    Some(axis) => lock_delta_to_axis(delta, axis)
    None => delta
  }
}

///|
/// How free scrolling decelerates after a fling.
pub(all) enum GestureScrollPhysics {
  Exponential(Double)
  FrictionSpline(Double, Double)
}

///|
pub fn GestureScrollPhysics::ios() -> GestureScrollPhysics {
  Exponential(0.998)
}

///|
pub fn GestureScrollPhysics::android() -> GestureScrollPhysics {
  FrictionSpline(0.015, 160.0)
}

///|
/// Feel constants consumed by the recognizer.
pub struct GestureTuning {
  touch_slop : Double
  multi_tap_interval_ms : Double
  multi_tap_slop : Double
  long_press_duration_ms : Double
  scroll_physics : GestureScrollPhysics
  min_fling_velocity : Double
}

///|
pub fn GestureTuning::default() -> GestureTuning {
  {
    touch_slop: 8.0,
    multi_tap_interval_ms: 400.0,
    multi_tap_slop: 16.0,
    long_press_duration_ms: 500.0,
    scroll_physics: GestureScrollPhysics::ios(),
    min_fling_velocity: 50.0,
  }
}

///|
pub fn GestureTuning::with_scroll_physics(
  self : GestureTuning,
  scroll_physics : GestureScrollPhysics,
) -> GestureTuning {
  {
    touch_slop: self.touch_slop,
    multi_tap_interval_ms: self.multi_tap_interval_ms,
    multi_tap_slop: self.multi_tap_slop,
    long_press_duration_ms: self.long_press_duration_ms,
    scroll_physics,
    min_fling_velocity: self.min_fling_velocity,
  }
}

///|
const MOMENTUM_STOP_VELOCITY : Double = 10.0

///|
const MAX_FLING_VELOCITY : Double = 8000.0

///|
const VELOCITY_WINDOW_MS : Double = 100.0

///|
const VELOCITY_ASSUME_STOPPED_GAP_MS : Double = 40.0

///|
const VELOCITY_MAX_SAMPLES : Int32 = 20

///|
const FRICTION_NB_SAMPLES : Int32 = 100

///|
const FRICTION_INFLEXION : Double = 0.35

///|
const FRICTION_START_TENSION : Double = 0.5

///|
const FRICTION_END_TENSION : Double = 1.0

///|
const FRICTION_P1 : Double = FRICTION_START_TENSION * FRICTION_INFLEXION

///|
const FRICTION_P2 : Double = 1.0 -
  FRICTION_END_TENSION * (1.0 - FRICTION_INFLEXION)

///|
fn friction_deceleration_rate() -> Double {
  finfr(0.78) / finfr(0.9)
}

///|
fn gexp(value : Double) -> Double {
  @math.pow(2.718281828459045, value)
}

///|
fn finfr(value : Double) -> Double {
  @math.log10(value) * 2.302585092994046
}

///|
fn friction_physical_coefficient(pixels_per_inch : Double) -> Double {
  9.80665 * 39.37 * pixels_per_inch * 0.84
}

///|
fn friction_deceleration(
  speed : Double,
  friction : Double,
  pixels_per_inch : Double,
) -> Double {
  finfr(
    FRICTION_INFLEXION *
    speed /
    (friction * friction_physical_coefficient(pixels_per_inch)),
  )
}

///|
let friction_spline_table : Ref[Array[Double]?] = Ref(None)

///|
/// The AOSP spline position table, computed on first use.
pub fn friction_spline_samples() -> Array[Double] {
  match friction_spline_table.val {
    Some(table) => table
    None => {
      let samples : Array[Double] = []
      let mut x_min = 0.0
      for i in 0..<FRICTION_NB_SAMPLES {
        let alpha = i.to_double() / FRICTION_NB_SAMPLES.to_double()
        let mut x_max = 1.0
        let mut found_x = 0.0
        let mut found_coefficient = 0.0
        while true {
          let x = x_min + (x_max - x_min) / 2.0
          let coefficient = 3.0 * x * (1.0 - x)
          let time = coefficient * ((1.0 - x) * FRICTION_P1 + x * FRICTION_P2) +
            x * x * x
          if (time - alpha).abs() < 0.00001 {
            found_x = x
            found_coefficient = coefficient
            break
          } else if time > alpha {
            x_max = x
          } else {
            x_min = x
          }
        }
        samples.push(
          found_coefficient *
          ((1.0 - found_x) * FRICTION_START_TENSION + found_x) +
          found_x * found_x * found_x,
        )
      }
      samples.push(1.0)
      friction_spline_table.val = Some(samples)
      samples
    }
  }
}

///|
pub fn friction_bezier_time_and_position(
  parameter : Double,
) -> (Double, Double) {
  let coefficient = 3.0 * parameter * (1.0 - parameter)
  let cubed = parameter * parameter * parameter
  (
    coefficient * ((1.0 - parameter) * FRICTION_P1 + parameter * FRICTION_P2) +
    cubed,
    coefficient * ((1.0 - parameter) * FRICTION_START_TENSION + parameter) +
    cubed,
  )
}

///|
fn friction_distance_coefficient(time : Double) -> Double {
  if time >= 1.0 {
    return 1.0
  }
  let samples = friction_spline_samples()
  let index = (FRICTION_NB_SAMPLES.to_double() * time)
    .to_int()
    .min(FRICTION_NB_SAMPLES - 1)
  let time_lower = index.to_double() / FRICTION_NB_SAMPLES.to_double()
  let time_upper = (index + 1).to_double() / FRICTION_NB_SAMPLES.to_double()
  let distance_lower = samples[index]
  let distance_upper = samples[index + 1]
  let velocity_coefficient = (distance_upper - distance_lower) /
    (time_upper - time_lower)
  distance_lower + (time - time_lower) * velocity_coefficient
}

///|
pub fn GestureScrollPhysics::fling_duration(
  self : GestureScrollPhysics,
  speed : Double,
) -> Double {
  match self {
    Exponential(decay_per_ms) =>
      if speed <= MOMENTUM_STOP_VELOCITY {
        0.0
      } else {
        finfr(MOMENTUM_STOP_VELOCITY / speed) / finfr(decay_per_ms) / 1000.0
      }
    FrictionSpline(friction, pixels_per_inch) =>
      if speed <= 0.0 {
        0.0
      } else {
        let deceleration = friction_deceleration(
          speed, friction, pixels_per_inch,
        )
        gexp(deceleration / (friction_deceleration_rate() - 1.0))
      }
  }
}

///|
pub fn GestureScrollPhysics::fling_distance(
  self : GestureScrollPhysics,
  speed : Double,
  elapsed : Double,
) -> Double {
  let duration = self.fling_duration(speed)
  if duration == 0.0 {
    return 0.0
  }
  let elapsed = elapsed.min(duration)
  match self {
    Exponential(decay_per_ms) => {
      let milliseconds = elapsed * 1000.0
      speed /
      1000.0 *
      ((@math.pow(decay_per_ms, milliseconds) - 1.0) / finfr(decay_per_ms))
    }
    FrictionSpline(friction, pixels_per_inch) => {
      let deceleration = friction_deceleration(speed, friction, pixels_per_inch)
      let rate = friction_deceleration_rate()
      let total_distance = friction *
        friction_physical_coefficient(pixels_per_inch) *
        gexp(rate / (rate - 1.0) * deceleration)
      total_distance * friction_distance_coefficient(elapsed / duration)
    }
  }
}

///|
/// Estimates the velocity a touch had at its newest sample.
pub struct GestureVelocityTracker {
  priv samples : Array[(Double, GesturePoint)]
}

///|
pub fn GestureVelocityTracker::new() -> GestureVelocityTracker {
  { samples: [], }
}

///|
pub fn GestureVelocityTracker::push(
  self : GestureVelocityTracker,
  time : Double,
  position : GesturePoint,
) -> Unit {
  self.samples.push((time, position))
  while self.samples.length() > VELOCITY_MAX_SAMPLES {
    ignore(self.samples.remove(0))
  }
}

///|
pub fn GestureVelocityTracker::latest_sample_time(
  self : GestureVelocityTracker,
) -> Double? {
  if self.samples.length() == 0 {
    None
  } else {
    Some(self.samples[self.samples.length() - 1].0)
  }
}

///|
/// The velocity at the newest sample, in pixels per second.
pub fn GestureVelocityTracker::velocity(
  self : GestureVelocityTracker,
) -> GesturePoint {
  if self.samples.length() == 0 {
    return { x: 0.0, y: 0.0, }
  }
  let newest_time = self.samples[self.samples.length() - 1].0
  let times : Array[Double] = []
  let horizontal : Array[Double] = []
  let vertical : Array[Double] = []
  let mut previous_time = newest_time
  let mut index = self.samples.length() - 1
  while index >= 0 {
    let (time, position) = self.samples[index]
    let age = newest_time - time
    if age > VELOCITY_WINDOW_MS ||
      previous_time - time > VELOCITY_ASSUME_STOPPED_GAP_MS {
      break
    }
    previous_time = time
    times.push(-age / 1000.0)
    horizontal.push(position.x)
    vertical.push(position.y)
    index -= 1
  }
  let endpoint_estimate = fn(values : Array[Double]) -> Double {
    let elapsed = -times[times.length() - 1]
    if elapsed <= 0.0000001 {
      return 0.0
    }
    (values[0] - values[values.length() - 1]) / elapsed
  }
  if times.length() < 3 {
    return { x: endpoint_estimate(horizontal), y: endpoint_estimate(vertical), }
  }
  let result = fn(values : Array[Double]) -> Double {
    match quadratic_velocity_at_newest(times, values) {
      Some(value) => value
      None => endpoint_estimate(values)
    }
  }
  { x: result(horizontal), y: result(vertical), }
}

///|
fn quadratic_velocity_at_newest(
  times : Array[Double],
  values : Array[Double],
) -> Double? {
  let count = times.length().to_double()
  let mut sum_t1 = 0.0
  let mut sum_t2 = 0.0
  let mut sum_t3 = 0.0
  let mut sum_t4 = 0.0
  let mut sum_v = 0.0
  let mut sum_vt = 0.0
  let mut sum_vt2 = 0.0
  let mut index = 0
  while index < times.length() {
    let time = times[index]
    let value = values[index]
    let time_squared = time * time
    sum_t1 += time
    sum_t2 += time_squared
    sum_t3 += time_squared * time
    sum_t4 += time_squared * time_squared
    sum_v += value
    sum_vt += value * time
    sum_vt2 += value * time_squared
    index += 1
  }
  let determinant = count * (sum_t2 * sum_t4 - sum_t3 * sum_t3) -
    sum_t1 * (sum_t1 * sum_t4 - sum_t3 * sum_t2) +
    sum_t2 * (sum_t1 * sum_t3 - sum_t2 * sum_t2)
  if determinant.abs() < 0.000000000001 {
    return None
  }
  let linear_determinant = count * (sum_vt * sum_t4 - sum_t3 * sum_vt2) -
    sum_v * (sum_t1 * sum_t4 - sum_t3 * sum_t2) +
    sum_t2 * (sum_t1 * sum_vt2 - sum_vt * sum_t2)
  Some(linear_determinant / determinant)
}

///|
/// A raw touch event in the portable recognizer's coordinate space.
pub struct GestureTouchEvent {
  id : Int32
  phase : GestureTouchPhase
  position : GesturePoint
  predicted_position : GesturePoint?
}

///|
pub fn gesture_touch_event(
  id : Int32,
  phase : GestureTouchPhase,
  position : GesturePoint,
  predicted_position : GesturePoint?,
) -> GestureTouchEvent {
  { id, phase, position, predicted_position, }
}

///|
/// A semantic event recognized from raw touches.
pub(all) enum RecognizedGesture {
  RecognizedScroll(GesturePoint, GesturePoint, GestureTouchPhase)
  RecognizedTap(GesturePoint, Int32)
  RecognizedTouchDrag(GesturePoint, GesturePoint, GestureTouchPhase)
  RecognizedLongPress(GesturePoint, GesturePoint, GestureTouchPhase)
}

///|
priv struct ActiveTouch {
  id : Int32
  start_position : GesturePoint
  last_position : Ref[GesturePoint]
  emitted_position : Ref[GesturePoint]
  last_movement : Ref[GesturePoint]
  velocity_tracker : GestureVelocityTracker
}

///|
priv struct CompletedTap {
  position : GesturePoint
  time : Double
  count : Int32
}

///|
priv struct GestureMomentum {
  position : GesturePoint
  direction : GesturePoint
  speed : Double
  started_at : Double
  duration : Double
  emitted_distance : Double
}

///|
priv enum TouchGestureState {
  TouchIdle
  TouchPending(ActiveTouch, Double, Bool, Bool)
  TouchPanning(ActiveTouch, GestureAxis)
  TouchCaught(ActiveTouch)
  TouchLongPressing(ActiveTouch)
  TouchDragging(ActiveTouch)
}

///|
/// The portable recognizer behind raw touch input.
pub struct TouchGestureRecognizer {
  priv tuning : GestureTuning
  priv state : Ref[TouchGestureState]
  priv momentum : Ref[GestureMomentum?]
  priv last_tap : Ref[CompletedTap?]
}

///|
pub fn TouchGestureRecognizer::new(
  tuning : GestureTuning,
) -> TouchGestureRecognizer {
  { tuning, state: Ref(TouchIdle), momentum: Ref(None), last_tap: Ref(None), }
}

///|
fn scroll_gesture(
  position : GesturePoint,
  delta : GesturePoint,
  phase : GestureTouchPhase,
) -> RecognizedGesture {
  RecognizedScroll(position, delta, phase)
}

///|
pub fn TouchGestureRecognizer::has_momentum(
  self : TouchGestureRecognizer,
) -> Bool {
  self.momentum.val is Some(_)
}

///|
/// Handle one touch event with a zero timestamp; for tests that only inspect
/// offer state.
pub fn TouchGestureRecognizer::handle_event(
  self : TouchGestureRecognizer,
  event : GestureTouchEvent,
) -> Unit {
  ignore(self.handle_event_at(event, 0.0))
}

///|
/// Handle one touch event at an explicit monotonic-millisecond timestamp.
pub fn TouchGestureRecognizer::handle_event_at(
  self : TouchGestureRecognizer,
  event : GestureTouchEvent,
  now : Double,
) -> Array[RecognizedGesture] {
  self.handle_event_inner(event, now, 0)
}

///|
fn TouchGestureRecognizer::handle_event_inner(
  self : TouchGestureRecognizer,
  event : GestureTouchEvent,
  now : Double,
  depth : Int32,
) -> Array[RecognizedGesture] {
  let recognized : Array[RecognizedGesture] = []
  match event.phase {
    Started => {
      let caught_fling = match self.momentum.val {
        Some(momentum) => {
          recognized.push(
            scroll_gesture(momentum.position, { x: 0.0, y: 0.0, }, Ended),
          )
          self.momentum.val = None
          true
        }
        None => false
      }
      match self.state.val {
        TouchIdle => {
          let tracker = GestureVelocityTracker::new()
          tracker.push(now, event.position)
          let touch = {
            id: event.id,
            start_position: event.position,
            last_position: Ref(event.position),
            emitted_position: Ref(event.position),
            last_movement: Ref({ x: 0.0, y: 0.0, }),
            velocity_tracker: tracker,
          }
          if caught_fling {
            recognized.push(
              scroll_gesture(event.position, { x: 0.0, y: 0.0, }, Started),
            )
            self.state.val = TouchCaught(touch)
          } else {
            self.state.val = TouchPending(
              touch,
              now + self.tuning.long_press_duration_ms,
              false,
              false,
            )
          }
        }
        _ => ()
      }
    }
    Moved => {
      let state = self.state.val
      self.state.val = TouchIdle
      match state {
        TouchPending(touch, deadline, long_press_offered, touch_drag_offered) =>
          if touch.id == event.id {
            touch.velocity_tracker.push(now, event.position)
            let accumulated = {
              x: event.position.x - touch.start_position.x,
              y: event.position.y - touch.start_position.y,
            }
            if accumulated.magnitude() > self.tuning.touch_slop {
              let mut target = match event.predicted_position {
                Some(predicted) => predicted
                None => event.position
              }
              let axis = dominant_axis(accumulated)
              let mut delta = {
                x: target.x - touch.start_position.x,
                y: target.y - touch.start_position.y,
              }
              delta = lock_delta_to_axis(delta, axis)
              touch.last_movement.val = lock_delta_to_axis(accumulated, axis)
              if movements_oppose(delta, touch.last_movement.val) {
                target = event.position
                delta = {
                  x: target.x - touch.start_position.x,
                  y: target.y - touch.start_position.y,
                }
                delta = lock_delta_to_axis(delta, axis)
              }
              touch.emitted_position.val = target
              recognized.push(
                scroll_gesture(touch.start_position, delta, Started),
              )
              self.state.val = TouchPanning(touch, axis)
            } else {
              touch.last_position.val = event.position
              self.state.val = TouchPending(
                touch, deadline, long_press_offered, touch_drag_offered,
              )
            }
          } else {
            self.state.val = TouchPending(
              touch, deadline, long_press_offered, touch_drag_offered,
            )
          }
        TouchCaught(touch) =>
          if touch.id == event.id {
            let accumulated = {
              x: event.position.x - touch.start_position.x,
              y: event.position.y - touch.start_position.y,
            }
            if accumulated.is_zero() {
              self.state.val = TouchCaught(touch)
            } else {
              let axis = dominant_axis(accumulated)
              self.state.val = TouchPanning(touch, axis)
              if depth < 1 {
                return self.handle_event_inner(event, now, depth + 1)
              }
            }
          } else {
            self.state.val = TouchCaught(touch)
          }
        TouchPanning(touch, axis) =>
          if touch.id == event.id {
            let mut raw_delta = {
              x: event.position.x - touch.last_position.val.x,
              y: event.position.y - touch.last_position.val.y,
            }
            raw_delta = lock_delta_to_axis(raw_delta, axis)
            if !raw_delta.is_zero() {
              touch.last_movement.val = raw_delta
            }
            touch.velocity_tracker.push(now, event.position)
            touch.last_position.val = event.position
            let mut target = match event.predicted_position {
              Some(predicted) => predicted
              None => event.position
            }
            let mut delta = {
              x: target.x - touch.emitted_position.val.x,
              y: target.y - touch.emitted_position.val.y,
            }
            delta = lock_delta_to_axis(delta, axis)
            if movements_oppose(delta, touch.last_movement.val) {
              target = event.position
              delta = {
                x: target.x - touch.emitted_position.val.x,
                y: target.y - touch.emitted_position.val.y,
              }
              delta = lock_delta_to_axis(delta, axis)
              if movements_oppose(delta, touch.last_movement.val) {
                target = touch.emitted_position.val
                delta = { x: 0.0, y: 0.0, }
              }
            }
            touch.emitted_position.val = target
            recognized.push(scroll_gesture(touch.start_position, delta, Moved))
            self.state.val = TouchPanning(touch, axis)
          } else {
            self.state.val = TouchPanning(touch, axis)
          }
        TouchLongPressing(touch) =>
          if touch.id == event.id {
            touch.last_position.val = event.position
            recognized.push(
              RecognizedLongPress(touch.start_position, event.position, Moved),
            )
            self.state.val = TouchLongPressing(touch)
          } else {
            self.state.val = TouchLongPressing(touch)
          }
        TouchDragging(touch) =>
          if touch.id == event.id {
            touch.last_position.val = event.position
            recognized.push(
              RecognizedTouchDrag(touch.start_position, event.position, Moved),
            )
            self.state.val = TouchDragging(touch)
          } else {
            self.state.val = TouchDragging(touch)
          }
        TouchIdle => ()
      }
    }
    Ended => {
      let state = self.state.val
      self.state.val = TouchIdle
      match state {
        TouchPending(touch, _, _, _) =>
          if touch.id == event.id {
            let tap_count = match self.last_tap.val {
              Some(tap) =>
                if now - tap.time <= self.tuning.multi_tap_interval_ms &&
                  (event.position.x - tap.position.x).abs() <=
                  self.tuning.multi_tap_slop &&
                  (event.position.y - tap.position.y).abs() <=
                  self.tuning.multi_tap_slop {
                  tap.count + 1
                } else {
                  1
                }
              None => 1
            }
            self.last_tap.val = Some({
              position: event.position,
              time: now,
              count: tap_count,
            })
            recognized.push(RecognizedTap(event.position, tap_count))
          } else {
            self.state.val = TouchPending(touch, 0.0, false, false)
          }
        TouchCaught(touch) =>
          if touch.id == event.id {
            recognized.push(
              scroll_gesture(touch.start_position, { x: 0.0, y: 0.0, }, Ended),
            )
          } else {
            self.state.val = TouchCaught(touch)
          }
        TouchPanning(touch, axis) =>
          if touch.id == event.id {
            let finger_stopped = match
              touch.velocity_tracker.latest_sample_time() {
              Some(latest) => now - latest > VELOCITY_ASSUME_STOPPED_GAP_MS
              None => true
            }
            let mut velocity = if finger_stopped {
              { x: 0.0, y: 0.0, }
            } else {
              touch.velocity_tracker.velocity()
            }
            match axis {
              Vertical => velocity = { x: 0.0, y: velocity.y, }
              Horizontal => velocity = { x: velocity.x, y: 0.0, }
            }
            let speed = velocity.magnitude()
            let mut release_delta = {
              x: event.position.x - touch.emitted_position.val.x,
              y: event.position.y - touch.emitted_position.val.y,
            }
            release_delta = lock_delta_to_axis(release_delta, axis)
            if speed >= self.tuning.min_fling_velocity {
              let direction = { x: velocity.x / speed, y: velocity.y / speed, }
              let speed = speed.min(MAX_FLING_VELOCITY)
              let duration = self.tuning.scroll_physics.fling_duration(speed)
              if duration > 0.0 {
                let total_distance = self.tuning.scroll_physics.fling_distance(
                  speed, duration,
                )
                let overshoot = -release_delta.dot(direction)
                let mut emitted_distance = 0.0
                if overshoot > 0.0 && overshoot < total_distance {
                  release_delta = {
                    x: release_delta.x + direction.x * overshoot,
                    y: release_delta.y + direction.y * overshoot,
                  }
                  emitted_distance = overshoot
                }
                self.momentum.val = Some({
                  position: touch.start_position,
                  direction,
                  speed,
                  started_at: now,
                  duration,
                  emitted_distance,
                })
              }
            }
            recognized.push(
              scroll_gesture(touch.start_position, release_delta, Ended),
            )
          } else {
            self.state.val = TouchPanning(touch, axis)
          }
        TouchLongPressing(touch) =>
          if touch.id == event.id {
            recognized.push(
              RecognizedLongPress(touch.start_position, event.position, Ended),
            )
          } else {
            self.state.val = TouchLongPressing(touch)
          }
        TouchDragging(touch) =>
          if touch.id == event.id {
            recognized.push(
              RecognizedTouchDrag(touch.start_position, event.position, Ended),
            )
          } else {
            self.state.val = TouchDragging(touch)
          }
        TouchIdle => ()
      }
    }
    Cancelled => {
      let state = self.state.val
      self.state.val = TouchIdle
      match state {
        TouchPending(touch, _, _, _) =>
          if touch.id != event.id {
            self.state.val = TouchPending(touch, 0.0, false, false)
          }
        TouchPanning(touch, axis) =>
          if touch.id == event.id {
            recognized.push(
              scroll_gesture(
                touch.start_position,
                { x: 0.0, y: 0.0, },
                Cancelled,
              ),
            )
          } else {
            self.state.val = TouchPanning(touch, axis)
          }
        TouchCaught(touch) =>
          if touch.id == event.id {
            recognized.push(
              scroll_gesture(
                touch.start_position,
                { x: 0.0, y: 0.0, },
                Cancelled,
              ),
            )
          } else {
            self.state.val = TouchCaught(touch)
          }
        TouchLongPressing(touch) =>
          if touch.id == event.id {
            recognized.push(
              RecognizedLongPress(
                touch.start_position,
                event.position,
                Cancelled,
              ),
            )
          } else {
            self.state.val = TouchLongPressing(touch)
          }
        TouchDragging(touch) =>
          if touch.id == event.id {
            recognized.push(
              RecognizedTouchDrag(
                touch.start_position,
                event.position,
                Cancelled,
              ),
            )
          } else {
            self.state.val = TouchDragging(touch)
          }
        TouchIdle => ()
      }
    }
  }
  recognized
}

///|
pub fn TouchGestureRecognizer::offer_long_press(
  self : TouchGestureRecognizer,
  id : Int32,
) -> RecognizedGesture? {
  match self.state.val {
    TouchPending(touch, deadline, long_press_offered, touch_drag_offered) => {
      if touch.id != id || long_press_offered {
        return None
      }
      self.state.val = TouchPending(touch, deadline, true, touch_drag_offered)
      Some(
        RecognizedLongPress(
          touch.start_position,
          touch.last_position.val,
          Started,
        ),
      )
    }
    _ => None
  }
}

///|
pub fn TouchGestureRecognizer::resolve_long_press(
  self : TouchGestureRecognizer,
  claimed : Bool,
) -> Unit {
  if !claimed {
    return
  }
  match self.state.val {
    TouchPending(touch, _, true, _) => self.state.val = TouchLongPressing(touch)
    _ => ()
  }
}

///|
pub fn TouchGestureRecognizer::offer_touch_drag(
  self : TouchGestureRecognizer,
  id : Int32,
) -> RecognizedGesture? {
  match self.state.val {
    TouchPending(touch, deadline, long_press_offered, touch_drag_offered) => {
      if touch.id != id || touch_drag_offered {
        return None
      }
      self.state.val = TouchPending(touch, deadline, long_press_offered, true)
      Some(
        RecognizedTouchDrag(
          touch.start_position,
          touch.last_position.val,
          Started,
        ),
      )
    }
    _ => None
  }
}

///|
pub fn TouchGestureRecognizer::resolve_touch_drag(
  self : TouchGestureRecognizer,
  claimed : Bool,
) -> Unit {
  if !claimed {
    return
  }
  match self.state.val {
    TouchPending(touch, _, _, true) => self.state.val = TouchDragging(touch)
    _ => ()
  }
}

///|
/// Advance post-fling momentum to `now`, returning the scroll step to
/// dispatch, or `None` when no momentum is in progress.
pub fn TouchGestureRecognizer::tick_momentum_at(
  self : TouchGestureRecognizer,
  now : Double,
) -> RecognizedGesture? {
  let momentum = match self.momentum.val {
    Some(momentum) => momentum
    None => return None
  }
  let elapsed = (now - momentum.started_at) / 1000.0
  let distance = self.tuning.scroll_physics.fling_distance(
    momentum.speed,
    elapsed,
  )
  let step = (distance - momentum.emitted_distance).max(0.0)
  let emitted_distance = momentum.emitted_distance.max(distance)
  let delta = {
    x: momentum.direction.x * step,
    y: momentum.direction.y * step,
  }
  let position = momentum.position
  if elapsed >= momentum.duration {
    self.momentum.val = None
    Some(scroll_gesture(position, delta, Ended))
  } else {
    self.momentum.val = Some({
      position: momentum.position,
      direction: momentum.direction,
      speed: momentum.speed,
      started_at: momentum.started_at,
      duration: momentum.duration,
      emitted_distance,
    })
    Some(scroll_gesture(position, delta, Moved))
  }
}
