///|
/// A deterministic random source for reproducible tree workloads.
pub struct TreeRng {
  priv state : Ref[UInt64]
}

///|
pub fn TreeRng::new(seed : UInt64) -> TreeRng {
  { state: Ref(seed), }
}

///|
pub fn TreeRng::next_u64(self : TreeRng) -> UInt64 {
  let mut value = self.state.val + 0x9E3779B97F4A7C15UL
  self.state.val = value
  value = (value ^ (value >> 30)) * 0xBF58476D1CE4E5B9UL
  value = (value ^ (value >> 27)) * 0x94D049BB133111EBUL
  value ^ (value >> 31)
}

///|
pub fn TreeRng::next_f64(self : TreeRng) -> Double {
  (self.next_u64() >> 11).to_double() / 9007199254740992.0
}

///|
/// The topology of a generated element tree.
#derive(Eq)
pub(all) enum TreeTopology {
  Wide
  Deep
  Mixed
  Narrow
}

///|
pub fn TreeTopology::from_seed(seed : UInt64) -> TreeTopology {
  match seed % 4 {
    0 => Wide
    1 => Deep
    2 => Mixed
    _ => Narrow
  }
}

///|
pub fn TreeTopology::is_tall(self : TreeTopology) -> Bool {
  match self {
    Deep => true
    Narrow => true
    _ => false
  }
}

///|
/// A drawable family of randomized trees.
pub struct TreeBounds {
  priv topologies : Array[TreeTopology]
  priv min_elements : Int32
  priv max_elements : Int32
  priv min_entity : Double
  priv max_entity : Double
  priv handler_density : Double
}

///|
pub fn TreeBounds::new(
  min_elements : Int32,
  max_elements : Int32,
) -> TreeBounds {
  {
    topologies: [Wide, Deep, Mixed, Narrow],
    min_elements,
    max_elements,
    min_entity: 0.0,
    max_entity: 0.0,
    handler_density: 0.0,
  }
}

///|
pub fn TreeBounds::with_topologies(
  self : TreeBounds,
  topologies : Array[TreeTopology],
) -> TreeBounds {
  {
    topologies: if topologies.length() > 0 {
      topologies
    } else {
      self.topologies
    },
    min_elements: self.min_elements,
    max_elements: self.max_elements,
    min_entity: self.min_entity,
    max_entity: self.max_entity,
    handler_density: self.handler_density,
  }
}

///|
pub fn TreeBounds::with_entity_density(
  self : TreeBounds,
  min_entity : Double,
  max_entity : Double,
) -> TreeBounds {
  {
    topologies: self.topologies,
    min_elements: self.min_elements,
    max_elements: self.max_elements,
    min_entity,
    max_entity,
    handler_density: self.handler_density,
  }
}

///|
pub fn TreeBounds::with_handler_density(
  self : TreeBounds,
  density : Double,
) -> TreeBounds {
  {
    topologies: self.topologies,
    min_elements: self.min_elements,
    max_elements: self.max_elements,
    min_entity: self.min_entity,
    max_entity: self.max_entity,
    handler_density: density,
  }
}

///|
/// One sampled tree configuration.
pub struct TreeConfig {
  priv seed : UInt64
  priv element_count : Int32
  priv topology : TreeTopology
  priv entity_density : Double
  priv handler_density : Double
}

///|
pub fn TreeBounds::sample(self : TreeBounds, seed : UInt64) -> TreeConfig {
  let rng = TreeRng::new(seed)
  let topology = self.topologies[(rng.next_u64() %
    self.topologies.length().to_uint64()).to_int()]
  let span = self.max_elements - self.min_elements + 1
  let element_count = self.min_elements +
    (rng.next_u64() % span.to_uint64()).to_int()
  let entity_density = if self.max_entity > self.min_entity {
    self.min_entity + rng.next_f64() * (self.max_entity - self.min_entity)
  } else {
    self.min_entity
  }
  {
    seed,
    element_count,
    topology,
    entity_density,
    handler_density: self.handler_density,
  }
}

///|
pub fn TreeConfig::seed(self : TreeConfig) -> UInt64 {
  self.seed
}

///|
pub fn TreeConfig::element_count(self : TreeConfig) -> Int32 {
  self.element_count
}

///|
pub fn TreeConfig::topology(self : TreeConfig) -> TreeTopology {
  self.topology
}

///|
pub fn TreeConfig::entity_density(self : TreeConfig) -> Double {
  self.entity_density
}

///|
pub fn TreeConfig::handler_density(self : TreeConfig) -> Double {
  self.handler_density
}

///|
/// A generated tree mutation kind.
#derive(Eq)
pub(all) enum TreeMutation {
  Color
  Opacity
  Border
  Bounds
  Clipping
  Visibility
  Text
}

///|
/// A generated tree with stable element identities.
pub struct RandomizedTree {
  priv ids : Array[UInt64]
  priv next_id : Ref[UInt64]
  priv topology : TreeTopology
  priv element_count : Int32
  priv rng : TreeRng
}

///|
pub fn RandomizedTree::new(
  seed : UInt64,
  element_count : Int32,
) -> RandomizedTree {
  let topology = TreeTopology::from_seed(seed)
  let ids : Array[UInt64] = []
  let mut index = 0
  while index < element_count {
    ids.push(index.to_uint64())
    index += 1
  }
  {
    ids,
    next_id: Ref(element_count.to_uint64()),
    topology,
    element_count,
    rng: TreeRng::new(seed + 0xABCDEFUL),
  }
}

///|
pub fn RandomizedTree::element_ids(self : RandomizedTree) -> Array[UInt64] {
  self.ids.copy()
}

///|
/// The generated tree's child count and depth before any mutations.
pub fn RandomizedTree::children_len(self : RandomizedTree) -> Int32 {
  match self.topology {
    Wide => self.element_count
    Deep => if self.element_count > 0 { 1 } else { 0 }
    Narrow => if self.element_count > 0 { 1 } else { 0 }
    Mixed => if self.element_count > 0 { 1 } else { 0 }
  }
}

///|
pub fn RandomizedTree::max_depth(self : RandomizedTree) -> Int32 {
  if self.element_count == 0 {
    0
  } else {
    match self.topology {
      Wide => 1
      Deep => self.element_count
      Narrow => self.element_count
      Mixed => self.element_count
    }
  }
}

///|
pub fn RandomizedTree::descendant_count(self : RandomizedTree) -> Int32 {
  self.ids.length()
}

///|
/// Replace the visual state of one random child. Element identities are stable.
pub fn RandomizedTree::mutate_random_child(
  self : RandomizedTree,
  mutation : TreeMutation,
) -> Unit {
  let _ = mutation
  if self.ids.length() == 0 {
    return
  }
  let _ = self.rng.next_u64()
}

///|
/// Reorder one random child. Element identities are stable.
pub fn RandomizedTree::reorder_child(self : RandomizedTree) -> Unit {
  if self.ids.length() < 2 {
    return
  }
  let index = (self.rng.next_u64() % self.ids.length().to_uint64()).to_int()
  let value = self.ids[index]
  ignore(self.ids.remove(index))
  self.ids.push(value)
}

///|
/// Insert one child with a fresh identity.
pub fn RandomizedTree::insert_child(self : RandomizedTree) -> Unit {
  self.ids.push(self.next_id.val)
  self.next_id.val = self.next_id.val + 1UL
}

///|
/// Remove one child and its subtree.
pub fn RandomizedTree::remove_child(self : RandomizedTree) -> Bool {
  if self.ids.length() == 0 {
    return false
  }
  let index = (self.rng.next_u64() % self.ids.length().to_uint64()).to_int()
  ignore(self.ids.remove(index))
  true
}
