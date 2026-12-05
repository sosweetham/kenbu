//! Unity's AnimationClip as a player build stores it (the muscle clip: streamed, dense and constant
//! curves, bound to properties through `m_ClipBindingConstant`), decoded into plain curves for
//! Kenbu: per bound property, per component, the key times and the cubic of each segment
//! (`value = ((c0 * dt + c1) * dt + c2) * dt + c3`, `dt` from the key's time). Values stay in Unity's
//! space and units (positions, quaternions, Euler degrees); the game mirrors them as the glTF is.
//!
//! The layout follows Unity's runtime, as AssetStudio's AnimationClipConverter and AssetRipper's
//! CustomCurveResolver read it: curves are numbered streamed first, then dense, then constant, and
//! the bindings take them in order, three for a position, scale or Euler rotation, four for a
//! quaternion, one for anything else.

use serde_json::{Value, json};
use std::collections::HashMap;

const TRANSFORM: i64 = 4;
/// Transform attributes (GenericBinding.attribute when typeID is Transform).
const POSITION: i64 = 1;
const ROTATION: i64 = 2;
const SCALE: i64 = 3;
const EULER: i64 = 4;
/// BindingCustomType values Kenbu reads beyond plain properties.
const CUSTOM_MATERIAL: i64 = 22;
const CUSTOM_BLEND_SHAPE: i64 = 20;
/// Most keys a clip may carry, against a malformed bundle.
const MAX_KEYS: usize = 4 << 20;
/// Streamed frames at or past this time are the sentinels before the first and after the last key.
const SENTINEL: f32 = 1.0e30;

/// The CRC-32 Unity uses for transform paths and property names (Animator bindings, m_TOS).
pub fn hash(text: &str) -> u32 {
    crc32fast::hash(text.as_bytes())
}

/// Property names a binding's attribute hash may stand for: the engine properties the mods animate
/// and, for materials, the shader property names in the bundle (matched by their low 28 bits).
#[derive(Default)]
pub struct Names {
    plain: HashMap<u32, String>,
    material: HashMap<u32, String>,
}

/// Engine properties a Vivify clip animates on GameObjects, Behaviours, Renderers and Lights.
const PLAIN: [&str; 16] = [
    "m_IsActive",
    "m_Enabled",
    "m_Intensity",
    "m_Range",
    "m_SpotAngle",
    "m_InnerSpotAngle",
    "m_BounceIntensity",
    "m_Color.r",
    "m_Color.g",
    "m_Color.b",
    "m_Color.a",
    "m_Shadows.m_Strength",
    "m_CookieSize",
    "m_ColorTemperature",
    "m_Volume",
    "m_Pitch",
];

impl Names {
    pub fn new<'a>(material_properties: impl Iterator<Item = &'a str>, blend_shapes: impl Iterator<Item = &'a str>) -> Names {
        let mut names = Names::default();
        for n in PLAIN {
            names.plain.insert(hash(n), n.to_string());
        }
        for n in blend_shapes {
            let full = format!("blendShape.{n}");
            names.plain.insert(hash(&full), full);
        }
        for n in material_properties {
            names.material.insert(hash(n) & 0x0FFF_FFFF, n.to_string());
        }
        names
    }

    /// A Material binding's attribute: the property's CRC in the low 28 bits, the component in the
    /// next two, and bit 30 set for a colour (r, g, b, a rather than x, y, z, w).
    fn material(&self, attribute: u32) -> Option<String> {
        let name = self.material.get(&(attribute & 0x0FFF_FFFF))?;
        let component = (attribute >> 28) & 3;
        let colour = attribute & (1 << 30) != 0;
        let suffix = if colour { ["r", "g", "b", "a"] } else { ["x", "y", "z", "w"] }[component as usize];
        Some(format!("{name}.{suffix}"))
    }
}

/// One curve: key times and four cubic coefficients per key.
#[derive(Default, Clone, Debug, PartialEq)]
struct Curve {
    times: Vec<f32>,
    coeffs: Vec<f32>,
}

impl Curve {
    fn push(&mut self, time: f32, c: [f32; 4]) {
        self.times.push(time);
        self.coeffs.extend_from_slice(&c);
    }

    fn json(&self) -> Value {
        json!({"times": self.times, "coeffs": self.coeffs})
    }
}

fn floats(v: &Value) -> Vec<f32> {
    v.as_array().map(|a| a.iter().map(|x| x.as_f64().unwrap_or(0.0) as f32).collect()).unwrap_or_default()
}

/// The streamed clip's words as bytes, read as frames: a time, a key count, then per key the curve
/// index and the segment's four coefficients (StreamedClip.ReadData).
fn streamed(words: &Value, count: usize, curves: &mut [Curve]) -> usize {
    let bytes: Vec<u8> = words
        .as_array()
        .map(|a| a.iter().flat_map(|w| (w.as_u64().unwrap_or(0) as u32).to_le_bytes()).collect())
        .unwrap_or_default();
    let f32_at = |at: usize| f32::from_le_bytes([bytes[at], bytes[at + 1], bytes[at + 2], bytes[at + 3]]);
    let mut at = 0;
    let mut keys = 0;
    while at + 8 <= bytes.len() {
        let time = f32_at(at);
        let n = u32::from_le_bytes([bytes[at + 4], bytes[at + 5], bytes[at + 6], bytes[at + 7]]) as usize;
        at += 8;
        for _ in 0..n {
            if at + 20 > bytes.len() || keys >= MAX_KEYS {
                return keys;
            }
            let index = i32::from_le_bytes([bytes[at], bytes[at + 1], bytes[at + 2], bytes[at + 3]]);
            let c = [f32_at(at + 4), f32_at(at + 8), f32_at(at + 12), f32_at(at + 16)];
            at += 20;
            // The first and last frames are sentinels at -FLT_MAX and +FLT_MAX holding the end values,
            // which the keys at the clip's ends repeat.
            if let Ok(i) = usize::try_from(index)
                && i < count
                && time.abs() < SENTINEL
                && c.iter().all(|x| x.is_finite())
            {
                curves[i].push(time, c);
                keys += 1;
            }
        }
    }
    keys
}

/// Dense curves: one sample per curve per frame from `begin` at `rate`, linear between frames.
fn dense(dense: &Value, offset: usize, curves: &mut [Curve]) {
    let count = dense["m_CurveCount"].as_u64().unwrap_or(0) as usize;
    let rate = dense["m_SampleRate"].as_f64().unwrap_or(0.0) as f32;
    let begin = dense["m_BeginTime"].as_f64().unwrap_or(0.0) as f32;
    let samples = floats(&dense["m_SampleArray"]);
    if count == 0 || rate <= 0.0 {
        return;
    }
    let frames = samples.len() / count;
    for c in 0..count {
        let Some(curve) = curves.get_mut(offset + c) else { break };
        for f in 0..frames {
            let v = samples[f * count + c];
            let next = if f + 1 < frames { samples[(f + 1) * count + c] } else { v };
            curve.push(begin + f as f32 / rate, [0.0, 0.0, (next - v) * rate, v]);
        }
    }
}

/// The number of curves a binding takes.
fn width(binding: &Value) -> usize {
    let type_id = binding["typeID"].as_i64().unwrap_or(0);
    let attribute = binding["attribute"].as_i64().unwrap_or(0);
    let pptr = binding["isPPtrCurve"].as_i64().unwrap_or(0) != 0 || binding["isPPtrCurve"].as_bool() == Some(true);
    match (type_id, attribute) {
        _ if pptr => 1,
        (TRANSFORM, POSITION | SCALE | EULER) => 3,
        (TRANSFORM, ROTATION) => 4,
        _ => 1,
    }
}

/// A binding's property name: position, rotation, scale or euler for a Transform, else the engine
/// or material property, or null when the hash matches no name Kenbu knows.
fn property(binding: &Value, names: &Names) -> Value {
    let type_id = binding["typeID"].as_i64().unwrap_or(0);
    let attribute = binding["attribute"].as_u64().unwrap_or(0) as u32;
    let custom = binding["customType"].as_i64().unwrap_or(0);
    if type_id == TRANSFORM {
        return match i64::from(attribute) {
            POSITION => json!("position"),
            ROTATION => json!("rotation"),
            SCALE => json!("scale"),
            EULER => json!("euler"),
            _ => Value::Null,
        };
    }
    if custom == CUSTOM_MATERIAL {
        return names.material(attribute).map_or(Value::Null, |n| json!(format!("material.{n}")));
    }
    if custom == CUSTOM_BLEND_SHAPE || custom == 0 || names.plain.contains_key(&attribute) {
        return names.plain.get(&attribute).map_or(Value::Null, |n| json!(n));
    }
    Value::Null
}

/// An AnimationClip's serialized fields, decoded: {length, start, loop, rate, bindings: [{path,
/// class, property, attribute, curves: [{times, coeffs}]}], skipped}. A binding Kenbu cannot name
/// keeps its attribute hash and a null property.
pub fn clip(fields: &Value, names: &Names) -> Value {
    let muscle = &fields["m_MuscleClip"];
    let data = &muscle["m_Clip"]["data"];
    let streamed_count = data["m_StreamedClip"]["curveCount"].as_u64().unwrap_or(0) as usize;
    let dense_count = data["m_DenseClip"]["m_CurveCount"].as_u64().unwrap_or(0) as usize;
    let constants = floats(&data["m_ConstantClip"]["data"]);
    let total = (streamed_count + dense_count + constants.len()).min(MAX_KEYS);
    let mut curves = vec![Curve::default(); total];
    streamed(&data["m_StreamedClip"]["data"], streamed_count.min(total), &mut curves);
    dense(&data["m_DenseClip"], streamed_count, &mut curves);
    let start = muscle["m_StartTime"].as_f64().unwrap_or(0.0) as f32;
    for (k, v) in constants.iter().enumerate() {
        if let Some(curve) = curves.get_mut(streamed_count + dense_count + k) {
            curve.push(start, [0.0, 0.0, 0.0, *v]);
        }
    }
    let mut bindings = Vec::new();
    let mut skipped = 0;
    let mut next = 0;
    let empty = Vec::new();
    for b in fields["m_ClipBindingConstant"]["genericBindings"].as_array().unwrap_or(&empty) {
        let n = width(b);
        let taken = next..(next + n).min(curves.len());
        next += n;
        let pptr = b["isPPtrCurve"].as_i64().unwrap_or(0) != 0 || b["isPPtrCurve"].as_bool() == Some(true);
        let name = property(b, names);
        if pptr || name.is_null() || taken.len() != n {
            skipped += 1;
        }
        if pptr || taken.len() != n {
            continue;
        }
        bindings.push(json!({
            "path": b["path"].as_u64().unwrap_or(0),
            "class": b["typeID"].as_i64().unwrap_or(0),
            "property": name,
            "attribute": b["attribute"].as_u64().unwrap_or(0),
            "curves": curves[taken].iter().map(Curve::json).collect::<Vec<_>>(),
        }));
    }
    json!({
        "length": (muscle["m_StopTime"].as_f64().unwrap_or(0.0) as f32 - start).max(0.0),
        "start": start,
        "loop": muscle["m_LoopTime"].as_bool().unwrap_or_else(|| muscle["m_LoopTime"].as_i64().unwrap_or(0) != 0),
        "rate": fields["m_SampleRate"].as_f64().unwrap_or(60.0),
        "bindings": bindings,
        "skipped": skipped,
    })
}

/// The AnimatorController's state machines as Kenbu plays them: per layer its default state,
/// weight and blending, per state its speed, loop, clips (a blend tree's leaves with their 1D
/// thresholds) and transitions, the parameters with their defaults, and m_TOS for their names.
/// `clip_asset` turns an m_AnimationClips index into the sidecar asset index.
pub fn controller(fields: &Value, clip_asset: &dyn Fn(usize) -> Option<usize>) -> Value {
    let c = &fields["m_Controller"];
    let empty = Vec::new();
    let tos: HashMap<u64, String> = fields["m_TOS"]
        .as_array()
        .unwrap_or(&empty)
        .iter()
        .filter_map(|pair| Some((pair.get(0)?.as_u64()?, pair.get(1)?.as_str()?.to_string())))
        .collect();
    let name_of = |id: &Value| id.as_u64().and_then(|i| tos.get(&i).cloned());
    let machines: Vec<Value> = c["m_StateMachineArray"].as_array().unwrap_or(&empty).iter().map(|m| state_machine(&m["data"], &clip_asset, &name_of)).collect();
    let layers: Vec<Value> = c["m_LayerArray"]
        .as_array()
        .unwrap_or(&empty)
        .iter()
        .map(|l| {
            let d = &l["data"];
            json!({
                "machine": d["m_StateMachineIndex"],
                "weight": d["m_DefaultWeight"],
                "blending": d["(int&)m_LayerBlendingMode"],
                "synced": d["m_StateMachineSynchronizedLayerIndex"],
            })
        })
        .collect();
    let values = &c["m_Values"]["data"]["m_ValueArray"];
    let defaults = &c["m_DefaultValues"]["data"];
    let parameters: Vec<Value> = values
        .as_array()
        .unwrap_or(&empty)
        .iter()
        .map(|v| {
            // m_TypeID: 1 float, 3 int, 4 bool, 9 trigger (AnimatorControllerParameterType).
            let type_id = v["m_Type"].as_i64().or(v["m_TypeID"].as_i64()).unwrap_or(0);
            let index = v["m_Index"].as_u64().unwrap_or(0) as usize;
            let default = match type_id {
                1 => defaults["m_FloatValues"].get(index).cloned().unwrap_or(json!(0.0)),
                3 => defaults["m_IntValues"].get(index).cloned().unwrap_or(json!(0)),
                _ => defaults["m_BoolValues"].get(index).cloned().unwrap_or(json!(false)),
            };
            json!({"id": v["m_ID"], "name": name_of(&v["m_ID"]), "type": type_id, "default": default})
        })
        .collect();
    json!({"layers": layers, "machines": machines, "parameters": parameters})
}

fn conditions(list: &Value) -> Vec<Value> {
    list.as_array()
        .map(|a| {
            a.iter()
                .map(|c| {
                    let d = &c["data"];
                    json!({"mode": d["m_ConditionMode"], "parameter": d["m_EventID"], "threshold": d["m_EventThreshold"], "exit": d["m_ExitTime"]})
                })
                .collect()
        })
        .unwrap_or_default()
}

fn transitions(list: &Value) -> Vec<Value> {
    list.as_array()
        .map(|a| {
            a.iter()
                .map(|t| {
                    let d = &t["data"];
                    json!({
                        "to": d["m_DestinationState"],
                        "duration": d["m_TransitionDuration"],
                        "offset": d["m_TransitionOffset"],
                        "exit_time": d["m_ExitTime"],
                        "has_exit_time": d["m_HasExitTime"],
                        "fixed": d["m_HasFixedDuration"],
                        "to_self": d["m_CanTransitionToSelf"],
                        "conditions": conditions(&d["m_ConditionConstantArray"]),
                    })
                })
                .collect()
        })
        .unwrap_or_default()
}

fn state_machine(m: &Value, clip_asset: &dyn Fn(usize) -> Option<usize>, name_of: &dyn Fn(&Value) -> Option<String>) -> Value {
    let empty = Vec::new();
    let states: Vec<Value> = m["m_StateConstantArray"]
        .as_array()
        .unwrap_or(&empty)
        .iter()
        .map(|s| {
            let d = &s["data"];
            // The state's motion: its first blend tree, whose leaves are clips. A 1D tree blends them
            // by a parameter at the leaves' thresholds; any other tree plays its first leaf.
            let tree = &d["m_BlendTreeConstantArray"][0]["data"]["m_NodeArray"];
            let nodes = tree.as_array().unwrap_or(&empty);
            let root = nodes.first().map(|n| &n["data"]);
            let mut clips = Vec::new();
            let mut thresholds = Vec::new();
            let mut blend = Value::Null;
            if let Some(root) = root {
                let children = root["m_ChildIndices"].as_array().cloned().unwrap_or_default();
                if children.is_empty() {
                    clips.push(root["m_ClipID"].as_u64().and_then(|i| clip_asset(i as usize)));
                } else {
                    if root["m_BlendType"].as_i64() == Some(0) {
                        blend = root["m_BlendEventID"].clone();
                        thresholds = floats(&root["m_Blend1dData"]["data"]["m_ChildThresholdArray"]);
                    }
                    for child in children {
                        let leaf = child.as_u64().and_then(|i| nodes.get(i as usize)).map(|n| &n["data"]);
                        clips.push(leaf.and_then(|l| l["m_ClipID"].as_u64()).and_then(|i| clip_asset(i as usize)));
                        if blend.is_null() {
                            break;
                        }
                    }
                }
            }
            json!({
                "name": name_of(&d["m_NameID"]),
                "speed": d["m_Speed"],
                "speed_parameter": d["m_SpeedParamID"],
                "cycle_offset": d["m_CycleOffset"],
                "loop": d["m_Loop"],
                "write_defaults": d["m_WriteDefaultValues"],
                "clips": clips,
                "blend": blend,
                "thresholds": thresholds,
                "transitions": transitions(&d["m_TransitionConstantArray"]),
            })
        })
        .collect();
    let selectors: Vec<Value> = m["m_SelectorStateConstantArray"]
        .as_array()
        .unwrap_or(&empty)
        .iter()
        .map(|s| {
            let d = &s["data"];
            let options: Vec<Value> = d["m_TransitionConstantArray"]
                .as_array()
                .unwrap_or(&empty)
                .iter()
                .map(|t| json!({"to": t["data"]["m_Destination"], "conditions": conditions(&t["data"]["m_ConditionConstantArray"])}))
                .collect();
            json!({"entry": d["m_IsEntry"], "path": d["m_FullPathID"], "options": options})
        })
        .collect();
    json!({
        "default": m["m_DefaultState"],
        "states": states,
        "any": transitions(&m["m_AnyStateTransitionConstantArray"]),
        "selectors": selectors,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn words(bytes: &[u8]) -> Value {
        json!(bytes.chunks(4).map(|c| u32::from_le_bytes([c[0], c[1], c[2], c[3]])).collect::<Vec<_>>())
    }

    fn frame(out: &mut Vec<u8>, time: f32, keys: &[(i32, [f32; 4])]) {
        out.extend(time.to_le_bytes());
        out.extend((keys.len() as u32).to_le_bytes());
        for (i, c) in keys {
            out.extend(i.to_le_bytes());
            for x in c {
                out.extend(x.to_le_bytes());
            }
        }
    }

    #[test]
    fn hashes_are_crc32() {
        assert_eq!(hash("m_IsActive"), 2086281974);
        assert_eq!(hash("m_Intensity"), 898800009);
    }

    #[test]
    fn streamed_frames_become_keys_without_the_sentinels() {
        let mut bytes = Vec::new();
        frame(&mut bytes, -f32::MAX, &[(0, [0.0, 0.0, 0.0, 1.0])]);
        frame(&mut bytes, 0.0, &[(0, [0.0, 0.0, 2.0, 1.0]), (1, [0.0, 0.0, 0.0, 5.0])]);
        frame(&mut bytes, 1.0, &[(0, [0.0, 0.0, 0.0, 3.0])]);
        frame(&mut bytes, f32::MAX, &[(0, [0.0, 0.0, 0.0, 3.0])]);
        let mut curves = vec![Curve::default(); 2];
        assert_eq!(streamed(&words(&bytes), 2, &mut curves), 3);
        assert_eq!(curves[0].times, vec![0.0, 1.0]);
        assert_eq!(curves[0].coeffs, vec![0.0, 0.0, 2.0, 1.0, 0.0, 0.0, 0.0, 3.0]);
        assert_eq!(curves[1].times, vec![0.0]);
    }

    #[test]
    fn bindings_take_curves_streamed_then_dense_then_constant() {
        let mut bytes = Vec::new();
        frame(&mut bytes, 0.0, &[(0, [0.0, 0.0, 0.0, 1.0]), (1, [0.0, 0.0, 0.0, 2.0]), (2, [0.0, 0.0, 0.0, 3.0])]);
        let fields = json!({
            "m_SampleRate": 60.0,
            "m_MuscleClip": {"m_StartTime": 0.0, "m_StopTime": 2.0, "m_LoopTime": true, "m_Clip": {"data": {
                "m_StreamedClip": {"curveCount": 3, "data": words(&bytes)},
                "m_DenseClip": {"m_CurveCount": 1, "m_SampleRate": 2.0, "m_BeginTime": 0.0, "m_SampleArray": [0.0, 1.0]},
                "m_ConstantClip": {"data": [7.0]},
            }}},
            "m_ClipBindingConstant": {"genericBindings": [
                {"path": 11, "attribute": 1, "typeID": 4, "customType": 0, "isPPtrCurve": 0},
                {"path": 12, "attribute": hash("m_IsActive"), "typeID": 1, "customType": 0, "isPPtrCurve": 0},
                {"path": 13, "attribute": hash("m_Intensity"), "typeID": 108, "customType": 25, "isPPtrCurve": 0},
            ]},
        });
        let out = clip(&fields, &Names::new(std::iter::empty(), std::iter::empty()));
        let b = out["bindings"].as_array().unwrap();
        assert_eq!(b.len(), 3);
        assert_eq!(b[0]["property"], "position");
        assert_eq!(b[0]["curves"].as_array().unwrap().len(), 3);
        assert_eq!(b[1]["property"], "m_IsActive");
        assert_eq!(b[1]["curves"][0]["times"], json!([0.0, 0.5]));
        assert_eq!(b[1]["curves"][0]["coeffs"][2], json!(2.0));
        assert_eq!(b[2]["property"], "m_Intensity");
        assert_eq!(b[2]["curves"][0]["coeffs"][3], json!(7.0));
        assert_eq!(out["length"], json!(2.0));
        assert_eq!(out["skipped"], json!(0));
    }

    #[test]
    fn material_attributes_carry_component_and_colour() {
        let names = Names::new(["_Color", "_Offset"].into_iter(), std::iter::empty());
        let colour_g = (hash("_Color") & 0x0FFF_FFFF) | (1 << 28) | (1 << 30);
        assert_eq!(names.material(colour_g).as_deref(), Some("_Color.g"));
        let offset_w = (hash("_Offset") & 0x0FFF_FFFF) | (3 << 28);
        assert_eq!(names.material(offset_w).as_deref(), Some("_Offset.w"));
    }
}
