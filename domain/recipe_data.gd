class_name RecipeData
extends Resource

@export var id: StringName
@export var output_item: ItemData
@export var required_materials: Dictionary[StringName, int] = {}
