"""Writes humanoid BoneMaps and patches .import files so the UAL animations
retarget onto the Quaternius hero rig (all bones renamed to Godot's humanoid
profile). Re-run after adding a new hero glTF, then `godot --import`."""
import glob, os, re
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FINGERS = [("Index", "index"), ("Middle", "middle"), ("Ring", "ring"), ("Little", "pinky")]

def ual():
    m = {"Root": "root", "Hips": "DEF-hips", "Spine": "DEF-spine.001", "Chest": "DEF-spine.002",
         "UpperChest": "DEF-spine.003", "Neck": "DEF-neck", "Head": "DEF-head"}
    for S, s in (("Left", "L"), ("Right", "R")):
        m.update({S+"Shoulder": f"DEF-shoulder.{s}", S+"UpperArm": f"DEF-upper_arm.{s}",
                  S+"LowerArm": f"DEF-forearm.{s}", S+"Hand": f"DEF-hand.{s}",
                  S+"UpperLeg": f"DEF-thigh.{s}", S+"LowerLeg": f"DEF-shin.{s}",
                  S+"Foot": f"DEF-foot.{s}", S+"Toes": f"DEF-toe.{s}"})
        for i, part in enumerate(("Metacarpal", "Proximal", "Distal")):
            m[f"{S}Thumb{part}"] = f"DEF-thumb.0{i+1}.{s}"
        for P, p in FINGERS:
            for i, part in enumerate(("Proximal", "Intermediate", "Distal")):
                m[f"{S}{P}{part}"] = f"DEF-f_{p}.0{i+1}.{s}"
    return m

def quat():
    m = {"Root": "root", "Hips": "pelvis", "Spine": "spine_01", "Chest": "spine_02",
         "UpperChest": "spine_03", "Neck": "neck_01", "Head": "Head"}
    for S, s in (("Left", "l"), ("Right", "r")):
        m.update({S+"Shoulder": f"clavicle_{s}", S+"UpperArm": f"upperarm_{s}",
                  S+"LowerArm": f"lowerarm_{s}", S+"Hand": f"hand_{s}",
                  S+"UpperLeg": f"thigh_{s}", S+"LowerLeg": f"calf_{s}",
                  S+"Foot": f"foot_{s}", S+"Toes": f"ball_{s}"})
        for i, part in enumerate(("Metacarpal", "Proximal", "Distal")):
            m[f"{S}Thumb{part}"] = f"thumb_0{i+1}_{s}"
        for P, p in FINGERS:
            for i, part in enumerate(("Proximal", "Intermediate", "Distal")):
                m[f"{S}{P}{part}"] = f"{p}_0{i+1}_{s}"
    return m

def write_map(name, m):
    lines = ['[gd_resource type="BoneMap" load_steps=2 format=3]', '',
             '[sub_resource type="SkeletonProfileHumanoid" id="1"]', '', '[resource]',
             'profile = SubResource("1")']
    lines += [f'bone_map/{k} = &"{v}"' for k, v in m.items()]
    open(os.path.join(ROOT, "assets/characters/retarget", name), "w", newline="\n").write("\n".join(lines) + "\n")

def patch(imp, node_path, map_res):
    s = open(imp, encoding="utf-8").read()
    sub = ('_subresources={\n"nodes": {\n"PATH:%s": {\n"retarget/bone_map": Resource("%s"),\n'
           '"retarget/bone_renamer/rename_bones": true,\n"retarget/rest_fixer/overwrite_axis": true\n}\n}\n}') % (node_path, map_res)
    s = re.sub(r"_subresources=\{.*?\n\}\n?(?=\S|$)|_subresources=\{\}", sub + "\n", s, count=1, flags=re.S)
    open(imp, "w", encoding="utf-8", newline="\n").write(s)

write_map("ual_bonemap.tres", ual())
write_map("hero_bonemap.tres", quat())
patch(os.path.join(ROOT, "assets/characters/ual/AnimationLibrary_Godot_Standard.gltf.import"),
      "Rig/Skeleton3D", "res://assets/characters/retarget/ual_bonemap.tres")
for imp in glob.glob(os.path.join(ROOT, "assets/characters/hero/*/*.gltf.import")):
    patch(imp, "Armature/Skeleton3D", "res://assets/characters/retarget/hero_bonemap.tres")
print("ok")
