///|
/// A registration for global observer callbacks.
pub struct ObserverSubscription {
  priv active : Ref[Bool]
}

///|
pub fn ObserverSubscription::unsubscribe(self : ObserverSubscription) -> Unit {
  self.active.val = false
}

///|
pub fn ObserverSubscription::is_active(self : ObserverSubscription) -> Bool {
  self.active.val
}

///|
priv struct ObserverEntry {
  subscription : ObserverSubscription
  callback : () -> Unit
}

///|
/// A registry of global observers. Dispatch snapshots the observer list, so
/// observers added during a callback run on the next dispatch, and a
/// subscription dropped by an earlier callback is skipped in the current one.
pub struct GlobalObserverRegistry {
  priv observers : Array[ObserverEntry]
  priv next_id : Ref[Int32]
}

///|
pub fn GlobalObserverRegistry::new() -> GlobalObserverRegistry {
  { observers: [], next_id: Ref(0), }
}

///|
pub fn GlobalObserverRegistry::observe(
  self : GlobalObserverRegistry,
  callback : () -> Unit,
) -> ObserverSubscription {
  let subscription = { active: Ref(true), }
  self.next_id.val = self.next_id.val + 1
  self.observers.push({ subscription, callback, })
  subscription
}

///|
/// Run one dispatch of the current observers.
pub fn GlobalObserverRegistry::dispatch(self : GlobalObserverRegistry) -> Unit {
  let snapshot = self.observers.copy()
  for entry in snapshot {
    if entry.subscription.is_active() {
      (entry.callback)()
    }
  }
}

///|
pub fn GlobalObserverRegistry::active_count(
  self : GlobalObserverRegistry,
) -> Int32 {
  let count = Ref(0)
  for entry in self.observers {
    if entry.subscription.is_active() {
      count.val = count.val + 1
    }
  }
  count.val
}

///|
/// A priority for queued work.
#derive(Eq)
pub(all) enum WorkPriority {
  Low
  Medium
  High
}

///|
fn priority_rank(priority : WorkPriority) -> Int32 {
  match priority {
    High => 2
    Medium => 1
    Low => 0
  }
}

///|
/// A shared priority queue with sender-drop termination.
pub struct PriorityQueue[T] {
  priv low : Array[T]
  priv medium : Array[T]
  priv high : Array[T]
  priv closed : Ref[Bool]
}

///|
pub fn[T] PriorityQueue::new() -> PriorityQueue[T] {
  { low: [], medium: [], high: [], closed: Ref(false), }
}

///|
pub fn[T] PriorityQueue::send(
  self : PriorityQueue[T],
  priority : WorkPriority,
  value : T,
) -> Bool {
  if self.closed.val {
    return false
  }
  match priority {
    High => self.high.push(value)
    Medium => self.medium.push(value)
    Low => self.low.push(value)
  }
  true
}

///|
/// Pop the highest-priority queued value, taking earlier values first within a
/// priority.
pub fn[T] PriorityQueue::pop(self : PriorityQueue[T]) -> T? {
  for priority in [High, Medium, Low] {
    let bucket = match priority {
      High => self.high
      Medium => self.medium
      Low => self.low
    }
    if bucket.length() > 0 {
      let value = bucket[0]
      ignore(bucket.remove(0))
      return Some(value)
    }
  }
  None
}

///|
/// Drop the sender side: queued values remain drainable, but no new values can
/// be sent and waiting receivers end when the queue is drained.
pub fn[T] PriorityQueue::close(self : PriorityQueue[T]) -> Unit {
  self.closed.val = true
}

///|
pub fn[T] PriorityQueue::is_closed(self : PriorityQueue[T]) -> Bool {
  self.closed.val
}

///|
/// Drain all values in priority order.
pub fn[T] PriorityQueue::drain(self : PriorityQueue[T]) -> Array[T] {
  let values : Array[T] = []
  while true {
    match self.pop() {
      Some(value) => values.push(value)
      None => break
    }
  }
  values
}

///|
pub fn work_priority_rank(priority : WorkPriority) -> Int32 {
  priority_rank(priority)
}
