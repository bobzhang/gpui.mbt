///|
/// A malformed key-context expression.
#derive(Eq)
pub(all) enum KeymapContextError {
  UnexpectedCharacter
  UnexpectedEnd
  ExpectedClosingParenthesis
  ExpectedIdentifierOperand
}

///|
/// One entry of a key context: an identifier, or a key with a value.
pub(all) struct ContextEntry {
  key : String
  value : String?
}

///|
/// A stack entry used when resolving key bindings.
pub(all) struct KeyContext {
  entries : Array[ContextEntry]
}

///|
/// A predicate over key contexts.
#derive(Eq)
pub(all) enum KeyBindingContextPredicate {
  Identifier(String)
  Equal(String, String)
  NotEqual(String, String)
  Descendant(KeyBindingContextPredicate, KeyBindingContextPredicate)
  Not(KeyBindingContextPredicate)
  And(KeyBindingContextPredicate, KeyBindingContextPredicate)
  Or(KeyBindingContextPredicate, KeyBindingContextPredicate)
}

///|
fn is_identifier_char(code : Int32) -> Bool {
  (code >= 48 && code <= 57) ||
  (code >= 65 && code <= 90) ||
  (code >= 97 && code <= 122) ||
  code == 95 ||
  code == 45
}

///|
fn is_vim_operator_char(code : Int32) -> Bool {
  code == 62 || code == 60 || code == 126 || code == 34 || code == 63
}

///|
fn is_space(code : Int32) -> Bool {
  code == 32 || code == 9 || code == 10 || code == 13
}

///|
fn skip_space(source : String, start : Int32) -> Int32 {
  let mut index = start
  while index < source.length() && is_space(source.code_unit_at(index).to_int()) {
    index = index + 1
  }
  index
}

///|
fn identifier_at(source : String, start : Int32) -> Int32 {
  let mut index = start
  while index < source.length() {
    let code = source.code_unit_at(index).to_int()
    if is_identifier_char(code) || is_vim_operator_char(code) {
      index = index + 1
    } else {
      break
    }
  }
  index
}

///|
pub fn KeyContext::new() -> KeyContext {
  { entries: [], }
}

///|
pub fn KeyContext::contains(self : KeyContext, key : String) -> Bool {
  self.entries.any(fn(entry) { entry.key == key })
}

///|
pub fn KeyContext::get(self : KeyContext, key : String) -> String? {
  for entry in self.entries {
    if entry.key == key {
      return entry.value
    }
  }
  None
}

///|
pub fn KeyContext::add(self : KeyContext, identifier : String) -> Unit {
  if !self.contains(identifier) {
    self.entries.push({ key: identifier, value: None, })
  }
}

///|
pub fn KeyContext::set(self : KeyContext, key : String, value : String) -> Unit {
  if !self.contains(key) {
    self.entries.push({ key, value: Some(value), })
  }
}

///|
pub fn KeyContext::is_empty(self : KeyContext) -> Bool {
  self.entries.length() == 0
}

///|
pub fn KeyContext::extend_with(self : KeyContext, other : KeyContext) -> Unit {
  for entry in other.entries {
    if !self.contains(entry.key) {
      self.entries.push(entry)
    }
  }
}

///|
pub fn KeyContext::display(self : KeyContext) -> String {
  let mut text = ""
  for i, entry in self.entries {
    if i > 0 {
      text = text + " "
    }
    match entry.value {
      Some(value) => text = text + entry.key + "=" + value
      None => text = text + entry.key
    }
  }
  text
}

///|
fn parse_context_expr(
  source : String,
  start : Int32,
  context : KeyContext,
) -> Result[Int32, KeymapContextError] {
  let mut index = skip_space(source, start)
  if index >= source.length() {
    return Ok(index)
  }
  let end = identifier_at(source, index)
  if end == index {
    return Err(UnexpectedCharacter)
  }
  let key = source.exact_view(start=index, end~).to_owned()
  index = skip_space(source, end)
  if index < source.length() && source.code_unit_at(index) == 61 {
    index = skip_space(source, index + 1)
    let value_end = identifier_at(source, index)
    let value = source.exact_view(start=index, end=value_end).to_owned()
    context.set(key, value)
    index = skip_space(source, value_end)
  } else {
    context.add(key)
  }
  parse_context_expr(source, index, context)
}

///|
pub fn KeyContext::parse(
  source : String,
) -> Result[KeyContext, KeymapContextError] {
  let context = KeyContext::new()
  match parse_context_expr(source, 0, context) {
    Ok(_) => Ok(context)
    Err(error) => Err(error)
  }
}

///|
fn predicate_display(predicate : KeyBindingContextPredicate) -> String {
  match predicate {
    Identifier(name) => name
    Equal(left, right) => left + " == " + right
    NotEqual(left, right) => left + " != " + right
    Descendant(parent, child) =>
      predicate_display(parent) + " > " + predicate_display(child)
    Not(inner) =>
      match inner {
        Identifier(_) => "!" + predicate_display(inner)
        _ => "!(" + predicate_display(inner) + ")"
      }
    And(_, _) => join_display(predicate, " && ", 0)
    Or(_, _) => join_display(predicate, " || ", 1)
  }
}

///|
fn needs_parens(
  predicate : KeyBindingContextPredicate,
  operator : Int32,
) -> Bool {
  match predicate {
    Or(_, _) => operator == 0
    And(_, _) => operator == 1
    _ => false
  }
}

///|
fn join_display_inner(
  predicate : KeyBindingContextPredicate,
  separator : String,
  operator : Int32,
  first : Ref[Bool],
) -> String {
  let mut text = ""
  let same = if operator == 0 {
    match predicate {
      And(_, _) => true
      _ => false
    }
  } else {
    match predicate {
      Or(_, _) => true
      _ => false
    }
  }
  if same {
    match predicate {
      And(left, right) | Or(left, right) => {
        text = text + join_display_inner(left, separator, operator, first)
        text = text + join_display_inner(right, separator, operator, first)
      }
      _ => ()
    }
  } else {
    if !first.val {
      text = text + separator
    }
    first.val = false
    if needs_parens(predicate, operator) {
      text = text + "(" + predicate_display(predicate) + ")"
    } else {
      text = text + predicate_display(predicate)
    }
  }
  text
}

///|
fn join_display(
  predicate : KeyBindingContextPredicate,
  separator : String,
  operator : Int32,
) -> String {
  let first = Ref(true)
  join_display_inner(predicate, separator, operator, first)
}

///|
pub fn KeyBindingContextPredicate::display(
  self : KeyBindingContextPredicate,
) -> String {
  predicate_display(self)
}

///|
fn starts_at(source : String, index : Int32, text : String) -> Bool {
  if index + text.length() > source.length() {
    false
  } else {
    let mut same = true
    for i in 0..<text.length() {
      if source.code_unit_at(index + i) != text.code_unit_at(i) {
        same = false
      }
    }
    same
  }
}

///|
fn parse_primary(
  source : String,
  start : Int32,
) -> Result[(KeyBindingContextPredicate, Int32), KeymapContextError] {
  let index = skip_space(source, start)
  if index >= source.length() {
    return Err(UnexpectedEnd)
  }
  let code = source.code_unit_at(index).to_int()
  if code == 40 {
    let (predicate, rest) = match parse_expr(source, index + 1, 0) {
      Ok(pair) => pair
      Err(error) => return Err(error)
    }
    let close = skip_space(source, rest)
    if close >= source.length() || source.code_unit_at(close) != 41 {
      return Err(ExpectedClosingParenthesis)
    }
    return Ok((predicate, skip_space(source, close + 1)))
  }
  if code == 33 {
    let (predicate, rest) = match parse_expr(source, index + 1, 5) {
      Ok(pair) => pair
      Err(error) => return Err(error)
    }
    return Ok((Not(predicate), rest))
  }
  if is_identifier_char(code) {
    let end = identifier_at(source, index)
    let name = source.exact_view(start=index, end~).to_owned()
    return Ok((Identifier(name), skip_space(source, end)))
  }
  if is_vim_operator_char(code) {
    let name = source.exact_view(start=index, end=index + 1).to_owned()
    return Ok((Identifier(name), skip_space(source, index + 1)))
  }
  Err(UnexpectedCharacter)
}

///|
fn parse_expr(
  source : String,
  start : Int32,
  min_precedence : Int32,
) -> Result[(KeyBindingContextPredicate, Int32), KeymapContextError] {
  let pair = match parse_primary(source, start) {
    Ok(pair) => pair
    Err(error) => return Err(error)
  }
  let mut predicate = pair.0
  let mut rest = pair.1
  while true {
    rest = skip_space(source, rest)
    let mut matched = false
    let operators : Array[(String, Int32)] = [
      (">", 1),
      ("&&", 3),
      ("||", 2),
      ("==", 4),
      ("!=", 4),
    ]
    for pair in operators {
      let (operator, precedence) = pair
      if starts_at(source, rest, operator) && precedence >= min_precedence {
        let (right, next) = match
          parse_expr(source, rest + operator.length(), precedence + 1) {
          Ok(pair) => pair
          Err(error) => return Err(error)
        }
        predicate = match operator {
          ">" => Descendant(predicate, right)
          "&&" => And(predicate, right)
          "||" => Or(predicate, right)
          "==" =>
            match (predicate, right) {
              (Identifier(left), Identifier(right)) => Equal(left, right)
              _ => return Err(ExpectedIdentifierOperand)
            }
          _ =>
            match (predicate, right) {
              (Identifier(left), Identifier(right)) => NotEqual(left, right)
              _ => return Err(ExpectedIdentifierOperand)
            }
        }
        rest = next
        matched = true
        break
      }
    }
    if !matched {
      break
    }
  }
  Ok((predicate, rest))
}

///|
pub fn KeyBindingContextPredicate::parse(
  source : String,
) -> Result[KeyBindingContextPredicate, KeymapContextError] {
  match parse_expr(source, 0, 0) {
    Err(error) => Err(error)
    Ok((predicate, rest)) => {
      let index = skip_space(source, rest)
      if index < source.length() {
        Err(UnexpectedCharacter)
      } else {
        Ok(predicate)
      }
    }
  }
}

///|
fn eval_inner(
  predicate : KeyBindingContextPredicate,
  contexts : Array[KeyContext],
  start : Int32,
  len : Int32,
  all : Array[KeyContext],
  all_len : Int32,
) -> Bool {
  if len == 0 {
    return false
  }
  let current = contexts[start + len - 1]
  match predicate {
    Identifier(name) => current.contains(name)
    Equal(left, right) =>
      match current.get(left) {
        Some(value) => value == right
        None => false
      }
    NotEqual(left, right) =>
      match current.get(left) {
        Some(value) => value != right
        None => true
      }
    Not(inner) => {
      for i in 0..<all_len {
        if eval_inner(inner, all, 0, i + 1, all, i + 1) {
          return false
        }
      }
      true
    }
    Descendant(parent, child) => {
      let limit = len - 1
      for i in 0..<limit {
        if eval_inner(parent, contexts, start, i + 1, all, all_len) {
          let child_contexts = contexts[start + i + 1:start + len].to_owned()
          if !eval_inner(
              child,
              child_contexts,
              0,
              child_contexts.length(),
              child_contexts,
              child_contexts.length(),
            ) {
            return false
          }
          return true
        }
      }
      false
    }
    And(left, right) =>
      eval_inner(left, contexts, start, len, all, all_len) &&
      eval_inner(right, contexts, start, len, all, all_len)
    Or(left, right) =>
      eval_inner(left, contexts, start, len, all, all_len) ||
      eval_inner(right, contexts, start, len, all, all_len)
  }
}

///|
pub fn KeyBindingContextPredicate::eval(
  self : KeyBindingContextPredicate,
  contexts : Array[KeyContext],
) -> Bool {
  eval_inner(self, contexts, 0, contexts.length(), contexts, contexts.length())
}

///|
pub fn KeyBindingContextPredicate::is_superset(
  self : KeyBindingContextPredicate,
  other : KeyBindingContextPredicate,
) -> Bool {
  if self == other {
    return true
  }
  match self {
    Or(left, right) => left.is_superset(other) || right.is_superset(other)
    _ =>
      match other {
        Descendant(_, child) => self.is_superset(child)
        And(left, right) => self.is_superset(left) || self.is_superset(right)
        _ => false
      }
  }
}

///|
pub fn KeymapContextError::message(self : KeymapContextError) -> String {
  match self {
    UnexpectedCharacter => "unexpected character"
    UnexpectedEnd => "unexpected end"
    ExpectedClosingParenthesis => "expected a ')'"
    ExpectedIdentifierOperand => "operands of == must be identifiers"
  }
}

///|
/// Find the deepest context depth at which this predicate matches.
pub fn KeyBindingContextPredicate::depth_of(
  self : KeyBindingContextPredicate,
  contexts : Array[KeyContext],
) -> Int32? {
  let mut depth = contexts.length()
  while depth >= 0 {
    if eval_inner(self, contexts, 0, depth, contexts, contexts.length()) {
      return Some(depth)
    }
    if depth == 0 {
      break
    }
    depth = depth - 1
  }
  None
}
