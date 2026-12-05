///|
/// A long-press listener's response.
#derive(Eq)
pub(all) enum LongPressResponse {
  LongPressPreventDefault
  LongPressStopPropagation
  LongPressNone
}

///|
/// Touch phases in the long-press model.
#derive(Eq)
pub(all) enum LongPressPhase {
  TouchStarted
  TouchMoved
  TouchEnded
  TouchCancelled
}

///|
/// A long-press gesture state machine.
pub struct LongPressModel {
  priv response : LongPressResponse
  priv active_touch : Ref[Int32?]
  priv start_x : Ref[Double]
  priv timer_due : Ref[Double?]
  priv capture : Ref[Bool]
  priv phases : Array[LongPressPhase]
}

///|
pub fn LongPressModel::new(response : LongPressResponse) -> LongPressModel {
  {
    response,
    active_touch: Ref(None),
    start_x: Ref(0.0),
    timer_due: Ref(None),
    capture: Ref(false),
    phases: [],
  }
}

///|
fn long_press_code(phase : LongPressPhase) -> Int32 {
  match phase {
    TouchStarted => 0
    TouchMoved => 1
    TouchEnded => 2
    TouchCancelled => 3
  }
}

///|
fn LongPressModel::cancel(self : LongPressModel) -> Unit {
  self.active_touch.val = None
  self.timer_due.val = None
  self.capture.val = false
}

///|
pub fn LongPressModel::dispatch_touch(
  self : LongPressModel,
  now : Double,
  touch : Int32,
  phase : LongPressPhase,
  x : Double,
) -> Unit {
  match phase {
    TouchStarted => {
      self.cancel()
      self.active_touch.val = Some(touch)
      self.start_x.val = x
      self.timer_due.val = Some(now + 500.0)
      self.capture.val = false
    }
    TouchMoved =>
      match self.active_touch.val {
        Some(active) =>
          if active == touch {
            if self.capture.val {
              self.phases.push(TouchMoved)
            } else if (x - self.start_x.val).abs() > 10.0 {
              self.cancel()
            }
          }
        None => ()
      }
    TouchEnded | TouchCancelled =>
      match self.active_touch.val {
        Some(active) =>
          if active == touch {
            if self.capture.val {
              self.phases.push(phase)
            }
            self.cancel()
          }
        None => ()
      }
  }
}

///|
/// Fire the long-press timer if due.
pub fn LongPressModel::fire_timers(self : LongPressModel, now : Double) -> Unit {
  match self.timer_due.val {
    Some(due) =>
      if now >= due && self.active_touch.val is Some(_) {
        self.timer_due.val = None
        self.phases.push(TouchStarted)
        if self.response == LongPressPreventDefault {
          self.capture.val = true
        }
      }
    None => ()
  }
}

///|
pub fn LongPressModel::is_captured(self : LongPressModel) -> Bool {
  self.capture.val
}

///|
pub fn LongPressModel::phases(self : LongPressModel) -> Array[Int32] {
  self.phases.map(long_press_code)
}

///|
/// A claimable back gesture over two nested listeners.
pub struct BackGestureModel {
  priv claims : Array[String]
}

///|
pub fn BackGestureModel::new() -> BackGestureModel {
  { claims: [], }
}

///|
/// Dispatch a started back gesture at `x`; returns whether default was prevented.
pub fn BackGestureModel::dispatch_started(
  self : BackGestureModel,
  x : Double,
) -> Bool {
  if x < 50.0 {
    self.claims.push("inner")
    true
  } else if x < 100.0 {
    self.claims.push("outer")
    true
  } else {
    false
  }
}

///|
pub fn BackGestureModel::claims(self : BackGestureModel) -> Array[String] {
  self.claims.copy()
}

///|
/// A touch-drag listener that captures movement after preventing default.
pub struct TouchDragModel {
  priv captured : Ref[Bool]
  priv events : Array[(Int32, Double)]
}

///|
pub fn TouchDragModel::new() -> TouchDragModel {
  { captured: Ref(false), events: [], }
}

///|
pub fn TouchDragModel::dispatch(
  self : TouchDragModel,
  phase : LongPressPhase,
  x : Double,
) -> Unit {
  let code = long_press_code(phase)
  if phase == TouchStarted {
    self.captured.val = true
    self.events.push((code, x))
  } else if self.captured.val {
    self.events.push((code, x))
    if phase == TouchEnded || phase == TouchCancelled {
      self.captured.val = false
    }
  }
}

///|
pub fn TouchDragModel::events(self : TouchDragModel) -> Array[(Int32, Double)] {
  self.events.copy()
}
