///|
test "key context parsing keeps the first entry and formats stably" {
  let cases = [
    ("baz foo=bar", "baz foo=bar"),
    ("baz foo = bar", "baz foo=bar"),
    ("  baz foo   =   bar baz", "baz foo=bar"),
    (" baz foo = bar", "baz foo=bar"),
  ]
  for pair in cases {
    match KeyContext::parse(pair.0) {
      Ok(context) => assert_eq(context.display(), pair.1)
      Err(_) => abort("valid context rejected: \{pair.0}")
    }
  }
}

///|
test "key context predicates parse with precedence and format canonically" {
  let cases = [
    ("abc12", "abc12"),
    ("_1a", "_1a"),
    ("!abc", "!abc"),
    (" ! ! abc", "!(!abc)"),
    ("a == b", "a == b"),
    ("c!=d", "c != d"),
    ("a || b", "a || b"),
    ("a || !b && c", "a || (!b && c)"),
    ("a && b || c&&d", "(a && b) || (c && d)"),
    ("a == b && c || d == e && f", "(a == b && c) || (d == e && f)"),
    ("a && b && c && d", "a && b && c && d"),
    ("a && (b == c || d != e)", "a && (b == c || d != e)"),
    (" ( a || b ) ", "a || b"),
    ("a && b", "a && b"),
    ("a && b && c", "a && b && c"),
    ("a || (b && c)", "a || (b && c)"),
    ("!(a && b)", "!(a && b)"),
    ("a && !(d > e) && f == g", "a && !(d > e) && f == g"),
  ]
  for pair in cases {
    match KeyBindingContextPredicate::parse(pair.0) {
      Ok(predicate) => assert_eq(predicate.display(), pair.1)
      Err(_) => abort("valid predicate rejected: \{pair.0}")
    }
  }
  assert_true(KeyBindingContextPredicate::parse("c == !d") is Err(_))
}

///|
test "key context predicates evaluate context stacks" {
  let editor = KeyContext::parse("editor").unwrap()
  let workspace = KeyContext::parse("workspace").unwrap()
  let parent = KeyContext::parse("parent").unwrap()
  let child = KeyContext::parse("child").unwrap()
  let parse = fn(text) {
    match KeyBindingContextPredicate::parse(text) {
      Ok(predicate) => predicate
      Err(_) => abort("invalid predicate: \{text}")
    }
  }
  assert_true(parse("parent > child").eval([parent, child]))
  assert_false(parse("parent > child").eval([child]))
  assert_false(parse("parent > child").eval([parent]))
  assert_true(parse("child > child").eval([child, child]))
  assert_false(parse("child > child").eval([child]))
  assert_true(parse("!editor").eval([workspace]))
  assert_false(parse("!editor").eval([editor]))
  assert_true(parse("!editor && workspace").eval([workspace]))
  assert_false(parse("!editor && workspace").eval([editor, workspace]))
  let full = KeyContext::parse("mode = full").unwrap()
  assert_false(parse("!(mode == full)").eval([full]))
}

///|
test "key context predicate superset follows the upstream cases" {
  let parse = fn(text) {
    match KeyBindingContextPredicate::parse(text) {
      Ok(predicate) => predicate
      Err(_) => abort("invalid predicate: \{text}")
    }
  }
  let cases = [
    ("editor", "editor", true),
    ("editor", "workspace", false),
    ("editor", "editor && vim_mode", true),
    ("editor", "mode == full && editor", true),
    ("editor && mode == full", "editor", false),
    ("editor", "something > editor", true),
    ("editor", "editor > menu", false),
    ("foo || bar || baz", "bar", true),
    ("foo || bar || baz", "quux", false),
  ]
  for triple in cases {
    let (a, b, result) = triple
    assert_eq(parse(a).is_superset(parse(b)), result)
  }
}

///|
test "descendant negation uses the child context slice" {
  let p = KeyContext::parse("Pane").unwrap()
  let w = KeyContext::parse("Workspace").unwrap()
  let predicate = KeyBindingContextPredicate::parse("Pane > !Workspace").unwrap()
  assert_false(predicate.eval([p, w]))
  let parent = KeyContext::parse("parent").unwrap()
  let child = KeyContext::parse("child").unwrap()
  let nested = KeyBindingContextPredicate::parse("parent > !child").unwrap()
  assert_false(nested.eval([parent, child]))
}
