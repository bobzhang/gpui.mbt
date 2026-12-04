///|
test "entity map tracks access scopes" {
  let map = EntityMap::new()
  let handle = map.insert(map.reserve(), 7L)
  map.clear_accessed()
  map.push_access_scope()
  ignore(map.read(handle))
  let scope = map.pop_access_scope()
  assert_eq(scope, [handle.id().value()])
  ignore(handle.release())
}

///|
test "entity map detects leaks and weak upgrades" {
  let map = EntityMap::new()
  let handle = map.insert(map.reserve(), 1L)
  let weak = handle.downgrade()
  let snapshot = map.leak_detector_snapshot()
  assert_true(!map.has_new_leaks(snapshot))
  ignore(handle.release())
  assert_true(weak.upgrade() is None)
  assert_eq(map.take_dropped().length(), 1)
}
