///|
/// Frame pacing state used to decide whether a frame should be deferred.
pub struct FramePacerModel {
  priv last_frame : Ref[Int32?]
}

///|
pub fn FramePacerModel::new() -> FramePacerModel {
  { last_frame: Ref(None), }
}

///|
/// Whether to defer a frame at `now_us` given a minimum interval in microseconds.
pub fn FramePacerModel::should_defer(
  self : FramePacerModel,
  now_us : Int32,
  interval_us : Int32?,
) -> Bool {
  match interval_us {
    Some(interval) =>
      match self.last_frame.val {
        Some(last) => {
          let deadline = last + interval
          if now_us + 1000 < deadline {
            true
          } else {
            self.last_frame.val = Some(
              if now_us >= deadline && now_us - deadline <= interval / 4 {
                deadline
              } else {
                now_us
              },
            )
            false
          }
        }
        None => {
          self.last_frame.val = Some(now_us)
          false
        }
      }
    None => {
      self.last_frame.val = Some(now_us)
      false
    }
  }
}

///|
/// Thermal states relevant to frame limiting.
#derive(Eq)
pub(all) enum ThermalState {
  ThermalNominal
  ThermalSerious
  ThermalCritical
}

///|
/// Power modes relevant to frame limiting.
#derive(Eq)
pub(all) enum PowerMode {
  PowerLowPower
  PowerUnknown
  PowerBalanced
  PowerHighPower
}

///|
/// Combine enabled frame interval limits (microseconds).
pub fn minimum_frame_interval(
  should_throttle : Bool,
  inactive_without_high_rate_input : Bool,
  inactive : Int32?,
  low_power : Int32?,
  thermal : Int32?,
  thermal_state : ThermalState,
  power_mode : PowerMode,
) -> Int32? {
  if !should_throttle {
    return None
  }
  let candidates : Array[Int32] = []
  match inactive {
    Some(value) =>
      if inactive_without_high_rate_input {
        candidates.push(value)
      }
    None => ()
  }
  match low_power {
    Some(value) => if power_mode == PowerLowPower { candidates.push(value) }
    None => ()
  }
  match thermal {
    Some(value) =>
      if thermal_state == ThermalSerious || thermal_state == ThermalCritical {
        candidates.push(value)
      }
    None => ()
  }
  let mut maximum : Int32? = None
  for candidate in candidates {
    maximum = Some(
      match maximum {
        Some(existing) => existing.max(candidate)
        None => candidate
      },
    )
  }
  maximum
}
