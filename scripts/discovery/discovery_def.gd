class_name DiscoveryDef
extends Resource
## One discoverable thing in the world (plant / terrain feature / ruin).

@export var id: StringName
@export var display_name: String
@export var category: StringName ## &"plant" / &"terrain" / &"ruin"
@export_multiline var description: String
@export var icon: Texture2D
## Where it is placed: a landmark name (giant_tree, waterfall, ruins, lookout)
## or a vegetation kind / terrain feature (glowplant, flower, tree, grass, rock, riverbank).
@export var placement: StringName
