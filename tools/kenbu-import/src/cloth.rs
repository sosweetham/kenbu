//! Unity's Cloth on a skinned mesh, carried over as a Dynamic Bone chain Kenbu already runs.
//!
//! Cloth simulates the mesh's vertices; a vertex whose m_Coefficients maxDistance is 0 stays where
//! skinning puts it, the others hang and swing under gravity. Kenbu has no cloth solver. Avatars
//! with a cloth tassel or sash skin its free vertices to their own bone chain (YoRHa No.2's back
//! sword: Weapon1_back_strand_2..7), so the bones that mostly carry free vertices are made a
//! DynamicBone chain: gravity pulls it down, a little elasticity keeps its shape, Cloth's damping
//! slows it and its colliders keep it off. Left alone, such a chain stays in its rest pose,
//! often straight up from where it is pinned; so the bones of an unbranched chain that point up are
//! turned to hang in the rest pose too (`hang`), where Dynamic Bone starts it and pulls it back to.

use std::collections::{HashMap, HashSet};

/// Unity's gravity, m/s^2 (Physics.gravity's default).
pub const GRAVITY: f64 = 9.81;
/// The update rate of a chain made from Cloth (DynamicBone's default m_UpdateRate).
pub const RATE: f64 = 60.0;
/// The least damping a chain from Cloth gets: an undamped chain swings without end.
pub const MIN_DAMPING: f64 = 0.1;
/// A chain is pulled back towards its rest shape (Dynamic Bone's elasticity) and kept within about
/// 47 degrees of it (stiffness 0.6: no particle further than 0.8 of its bone's length from where
/// its rest shape puts it), as Cloth's stretching and bending constraints and tethers hold a
/// garment together: free strands with neither fold onto themselves, and a sleeve's drapes were
/// thrown over the head by a fast cut.
pub const ELASTICITY: f64 = 0.2;
pub const STIFFNESS: f64 = 0.6;
/// A bone is turned to hang when it points at least this far up (the sine of 30 degrees above
/// level).
pub const MIN_UP: f64 = 0.5;

/// Each vertex's particle: its index among the mesh's distinct positions, in order of first
/// appearance (Cloth welds vertices that share a position, one m_Coefficients entry each), and
/// the number of particles.
pub fn weld(positions: &[[f32; 3]]) -> (Vec<u32>, usize) {
    let mut seen: HashMap<[u32; 3], u32> = HashMap::with_capacity(positions.len());
    let index = positions
        .iter()
        .map(|p| {
            // -0.0 and 0.0 are one position.
            let key = [(p[0] + 0.0).to_bits(), (p[1] + 0.0).to_bits(), (p[2] + 0.0).to_bits()];
            let next = seen.len() as u32;
            *seen.entry(key).or_insert(next)
        })
        .collect();
    (index, seen.len())
}

/// Per bone (an index into the renderer's m_Bones): the skin weight it carries on free vertices
/// and on all vertices.
pub fn bone_weights(
    particle: &[u32],
    free: &[bool],
    joints: &[[u16; 4]],
    weights: &[[f32; 4]],
    bones: usize,
) -> Vec<(f64, f64)> {
    let mut out = vec![(0.0, 0.0); bones];
    for ((&p, j), w) in particle.iter().zip(joints).zip(weights) {
        let is_free = free.get(p as usize).copied().unwrap_or(false);
        for k in 0..4 {
            let (b, wk) = (j[k] as usize, f64::from(w[k]));
            if b < bones && wk > 0.0 {
                out[b].1 += wk;
                if is_free {
                    out[b].0 += wk;
                }
            }
        }
    }
    out
}

/// Whether Cloth, not skinning, moves a bone's vertices: most of its weight is on free vertices.
pub fn moved(free_and_total: (f64, f64)) -> bool {
    free_and_total.1 > 0.0 && free_and_total.0 > 0.5 * free_and_total.1
}

/// One chain: its root (which stays with its parent, as a DynamicBone root does) and the
/// transforms below it that are not part of it.
#[derive(Debug, PartialEq)]
pub struct Chain {
    pub root: usize,
    pub exclusions: Vec<usize>,
}

/// The chains that run the `moved` nodes: one per parent of a moved node whose own parent is not
/// moved, unless an earlier chain already holds it. Below a root, a moved node or one with a moved
/// node under it is part of the chain, and so is a node under a moved one that carries no weight
/// (an end bone, which gives the last bone its direction); `weighted` nodes that are not moved
/// (pinned bones) and anything else under the root are excluded.
pub fn chains(
    moved: &HashSet<usize>,
    weighted: &HashSet<usize>,
    parent: &[Option<usize>],
    children: &[Vec<usize>],
) -> Vec<Chain> {
    let depth = |mut n: usize| {
        let mut d = 0;
        while let Some(p) = parent.get(n).copied().flatten() {
            n = p;
            d += 1;
            if d > parent.len() {
                break;
            }
        }
        d
    };
    let mut roots: Vec<usize> = moved
        .iter()
        .filter_map(|&m| parent.get(m).copied().flatten())
        .filter(|p| !moved.contains(p))
        .collect::<HashSet<_>>()
        .into_iter()
        .collect();
    roots.sort_by_key(|&r| (depth(r), r));

    let mut holds_moved = vec![false; children.len()];
    for &m in moved {
        let mut n = Some(m);
        let mut guard = 0;
        while let Some(i) = n {
            if i >= holds_moved.len() || holds_moved[i] || guard > parent.len() {
                break;
            }
            holds_moved[i] = true;
            n = parent.get(i).copied().flatten();
            guard += 1;
        }
    }

    let mut held = HashSet::new();
    let mut out = Vec::new();
    for root in roots {
        if held.contains(&root) {
            continue;
        }
        let mut exclusions = Vec::new();
        let mut stack = vec![root];
        while let Some(n) = stack.pop() {
            held.insert(n);
            for &c in children.get(n).into_iter().flatten() {
                let keep =
                    holds_moved.get(c).copied().unwrap_or(false) || (moved.contains(&n) && !weighted.contains(&c));
                if keep {
                    stack.push(c);
                } else {
                    exclusions.push(c);
                }
            }
        }
        exclusions.sort_unstable();
        out.push(Chain { root, exclusions });
    }
    out
}

/// Cloth's acceleration (gravity when it uses it, plus its external acceleration) as DynamicBone's
/// m_Force: a displacement per step at `RATE`, per unit of the component's lossy scale (Dynamic
/// Bone 1.3 multiplies m_Force by m_ObjectScale and adds it to each step's move).
pub fn force(use_gravity: bool, external: [f64; 3], lossy_scale: f64) -> [f64; 3] {
    let g = if use_gravity { GRAVITY } else { 0.0 };
    let per_step = 1.0 / (RATE * RATE * lossy_scale.abs().max(1e-9));
    [external[0] * per_step, (external[1] - g) * per_step, external[2] * per_step]
}

/// The rotation (x, y, z, w) that turns unit vector `a` onto unit vector `b` the short way.
pub fn arc(a: [f64; 3], b: [f64; 3]) -> [f64; 4] {
    let d = a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
    if d < -1.0 + 1e-9 {
        // Opposite: half a turn about any axis across `a`.
        let side = if a[0].abs() < 0.9 { [1.0, 0.0, 0.0] } else { [0.0, 1.0, 0.0] };
        let c = normalized(cross(a, side));
        return [c[0], c[1], c[2], 0.0];
    }
    let c = cross(a, b);
    let q = [c[0], c[1], c[2], 1.0 + d];
    let len = q.iter().map(|x| x * x).sum::<f64>().sqrt();
    q.map(|x| x / len)
}

/// `a` then `b`'s rotation as one: b * a, for quaternions (x, y, z, w).
pub fn after(b: [f64; 4], a: [f64; 4]) -> [f64; 4] {
    [
        b[3] * a[0] + b[0] * a[3] + b[1] * a[2] - b[2] * a[1],
        b[3] * a[1] - b[0] * a[2] + b[1] * a[3] + b[2] * a[0],
        b[3] * a[2] + b[0] * a[1] - b[1] * a[0] + b[2] * a[3],
        b[3] * a[3] - b[0] * a[0] - b[1] * a[1] - b[2] * a[2],
    ]
}

/// A bone's local rotation turned so that its child hangs down: `to_child` and `down` are the
/// bone-to-child offset and world down, both in the bone's parent's frame. A bone that points less
/// than MIN_UP up keeps its rotation (a skirt's strands drape as their author laid them).
pub fn hang(local: [f64; 4], to_child: [f64; 3], down: [f64; 3]) -> [f64; 4] {
    let (dir, down) = (normalized(to_child), normalized(down));
    let up = -(dir[0] * down[0] + dir[1] * down[1] + dir[2] * down[2]);
    if up.is_nan() || up < MIN_UP {
        return local;
    }
    after(arc(dir, down), local)
}

fn cross(a: [f64; 3], b: [f64; 3]) -> [f64; 3] {
    [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
}

fn normalized(v: [f64; 3]) -> [f64; 3] {
    let len = (v[0] * v[0] + v[1] * v[1] + v[2] * v[2]).sqrt();
    if len > 0.0 { v.map(|x| x / len) } else { v }
}

/// One Dynamic Bone capsule for a Cloth sphere-collider pair on one node, whose spheres at `a` and
/// `b` (centres in the node's space) with radii `ra` and `rb` Unity sweeps into a tapered capsule:
/// (centre, radius, height, direction axis), the larger radius all along, so nothing slips through
/// between the two spheres. None when the centres part along more than one of the node's axes, which
/// a Dynamic Bone capsule cannot follow; the spheres are kept apart then.
pub fn pair_capsule(a: [f64; 3], ra: f64, b: [f64; 3], rb: f64) -> Option<([f64; 3], f64, f64, u8)> {
    let d = [b[0] - a[0], b[1] - a[1], b[2] - a[2]];
    let length = (d[0] * d[0] + d[1] * d[1] + d[2] * d[2]).sqrt();
    let radius = ra.max(rb);
    let centre = [(a[0] + b[0]) * 0.5, (a[1] + b[1]) * 0.5, (a[2] + b[2]) * 0.5];
    let axis = (0..3).max_by(|&i, &j| d[i].abs().total_cmp(&d[j].abs())).unwrap_or(1);
    let across = (0..3).filter(|&i| i != axis).map(|i| d[i] * d[i]).sum::<f64>().sqrt();
    if length > 1e-6 && across > 1e-3 * length.max(radius) {
        return None;
    }
    Some((centre, radius, length + 2.0 * radius, if length > 1e-6 { axis as u8 } else { 1 }))
}

#[cfg(test)]
mod tests {
    #[test]
    fn pair_capsule_spans_both_spheres() {
        let (centre, radius, height, axis) = pair_capsule([0.0, 0.1, 0.0], 0.02, [0.0, 0.3, 0.0], 0.03).unwrap();
        assert!((centre[1] - 0.2).abs() < 1e-9 && centre[0] == 0.0 && centre[2] == 0.0);
        assert!((radius - 0.03).abs() < 1e-9 && (height - 0.26).abs() < 1e-9 && axis == 1);
        let (_, _, height, axis) = pair_capsule([0.1, 0.0, 0.0], 0.05, [0.1, 0.0, 0.0], 0.04).unwrap();
        assert!((height - 0.1).abs() < 1e-9 && axis == 1, "one place: a sphere");
        assert!(pair_capsule([0.0, 0.0, 0.0], 0.02, [0.1, 0.1, 0.0], 0.02).is_none(), "a slanted pair stays two spheres");
    }

    use super::*;

    #[test]
    fn weld_numbers_positions_by_first_appearance() {
        let p = [[0.0, 0.0, 0.0], [1.0, 0.0, 0.0], [-0.0, 0.0, 0.0], [1.0, 0.0, 0.0], [0.0, 2.0, 0.0]];
        let (index, count) = weld(&p);
        assert_eq!(index, vec![0, 1, 0, 1, 2]);
        assert_eq!(count, 3);
    }

    #[test]
    fn bones_mostly_on_free_vertices_are_moved() {
        // Two vertices on bone 0 (pinned), one shared, two on bone 1 (free).
        let particle = [0, 1, 2, 3];
        let free = [false, false, true, true];
        let joints = [[0, 0, 0, 0], [0, 1, 0, 0], [1, 0, 0, 0], [1, 0, 0, 0]];
        let weights = [[1.0, 0.0, 0.0, 0.0], [0.5, 0.5, 0.0, 0.0], [1.0, 0.0, 0.0, 0.0], [1.0, 0.0, 0.0, 0.0]];
        let w = bone_weights(&particle, &free, &joints, &weights, 2);
        assert_eq!(w, vec![(0.0, 1.5), (2.0, 2.5)]);
        assert!(!moved(w[0]));
        assert!(moved(w[1]));
        assert!(!moved((0.0, 0.0)));
    }

    /// 0 holster, 1 sword (pinned), 2 cap collider under the sword, 3 tassel root (half pinned),
    /// 4..6 tassel, 7 its end bone; 8 a pinned bone under the tassel.
    #[test]
    fn a_tassel_becomes_one_chain_from_its_pinned_bone() {
        let parent = [None, Some(0), Some(1), Some(1), Some(3), Some(4), Some(5), Some(6), Some(5)];
        let mut children = vec![Vec::new(); parent.len()];
        for (i, p) in parent.iter().enumerate() {
            if let Some(p) = p {
                children[*p].push(i);
            }
        }
        let moved: HashSet<usize> = [4, 5, 6].into();
        let weighted: HashSet<usize> = [1, 3, 4, 5, 6, 8].into();
        let c = chains(&moved, &weighted, &parent, &children);
        assert_eq!(c, vec![Chain { root: 3, exclusions: vec![8] }]);
    }

    #[test]
    fn chains_under_one_root_are_one_component_and_siblings_are_excluded() {
        // 0 hips with 1 and 2 skirt strands (moved), 3 a leg (pinned); 4 under strand 1.
        let parent = [None, Some(0), Some(0), Some(0), Some(1)];
        let children = vec![vec![1, 2, 3], vec![4], vec![], vec![], vec![]];
        let moved: HashSet<usize> = [1, 2, 4].into();
        let weighted: HashSet<usize> = [0, 1, 2, 3, 4].into();
        let c = chains(&moved, &weighted, &parent, &children);
        assert_eq!(c, vec![Chain { root: 0, exclusions: vec![3] }]);
    }

    #[test]
    fn a_chain_below_another_is_held_by_it() {
        // 1 moved, 2 a pinned helper under it, 3 moved under the helper.
        let parent = [None, Some(0), Some(1), Some(2)];
        let children = vec![vec![1], vec![2], vec![3], vec![]];
        let moved: HashSet<usize> = [1, 3].into();
        let weighted: HashSet<usize> = [0, 1, 2, 3].into();
        let c = chains(&moved, &weighted, &parent, &children);
        assert_eq!(c, vec![Chain { root: 0, exclusions: vec![] }]);
    }

    fn turn(q: [f64; 4], v: [f64; 3]) -> [f64; 3] {
        let p = after(after(q, [v[0], v[1], v[2], 0.0]), [-q[0], -q[1], -q[2], q[3]]);
        [p[0], p[1], p[2]]
    }

    #[test]
    fn an_upright_bone_is_turned_to_hang_and_a_hanging_one_is_left() {
        let tilt = arc([0.0, 1.0, 0.0], normalized([0.3, 1.0, 0.0]));
        // The child sits along the bone's +Y; the parent's frame is the world's.
        let up = turn(tilt, [0.0, 1.0, 0.0]);
        let hung = hang(tilt, up, [0.0, -1.0, 0.0]);
        let now = turn(hung, [0.0, 1.0, 0.0]);
        assert!((now[1] + 1.0).abs() < 1e-9 && now[0].abs() < 1e-9, "{now:?}");
        let low = arc([0.0, 1.0, 0.0], normalized([1.0, -0.2, 0.0]));
        assert_eq!(hang(low, turn(low, [0.0, 1.0, 0.0]), [0.0, -1.0, 0.0]), low);
        // Straight up turns half a turn.
        let flipped = turn(hang([0.0, 0.0, 0.0, 1.0], [0.0, 1.0, 0.0], [0.0, -1.0, 0.0]), [0.0, 1.0, 0.0]);
        assert!((flipped[1] + 1.0).abs() < 1e-9, "{flipped:?}");
    }

    #[test]
    fn gravity_is_one_step_of_fall_per_unit_scale() {
        let f = force(true, [0.0, 0.0, 0.0], 73.243);
        assert!((f[1] * 73.243 * RATE * RATE + GRAVITY).abs() < 1e-9);
        assert_eq!(force(false, [1.0, 0.0, 0.0], 1.0)[1], 0.0);
    }
}
