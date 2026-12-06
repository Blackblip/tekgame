extends Node

var tile_types = {
	"Cloud": [4, Vector2i(0, 0)],
	"Grass": [0, Vector2i(0, 0)],
	"Mountain": [2, Vector2i(0, 0)],
	"Test": [3, Vector2i(0, 0)],
	"GreenGrass": [1, Vector2i(0, 0)],
	"FailMark": [10, Vector2i(0, 0)],
	"HitMark": [11, Vector2i(0, 0)]
}


var buildable_tiles = [
	"Grass",
	"Test",
	"GreenGrass"
]


var buildings = {
	"Town": {
		"Name": "Town",
		"Path": "res://Assets/buildings/Town.tscn",
		"IconPath": "res://Assets/sprites/Big_City_Building_1.png",
		"Ruin_path": "res://Assets/buildings/town_ruin.tscn",
		"ActionBonus": 1,
		"ActionCost": "Half",
		"BuildDuration": 1,
		"CostIncrease": 0,
		"PointsOnDestroy": 1,
	},
	"AntiAir": {
		"Name": "AntiAir",
		"Path": "res://Assets/buildings/AntiAir.tscn",
		"IconPath": "res://Assets/sprites/Antiair.png",
		"ActionBonus": 0,
		"ActionCost": 10,
		"BuildDuration": 2,
		"CostIncrease": 0,
		"PointsOnDestroy": 3,
	},
	"MissileSilo": {
		"Name": "MissileSilo",
		"Path": "res://Assets/buildings/MissileSilo.tscn",
		"IconPath": "res://Assets/sprites/military_base_1.png",
		"ActionBonus": 0,
		"ActionCost": 7,
		"BuildDuration": 1,
		"CostIncrease": 0,
		"PointsOnDestroy": 2,
	},
}


var offensive_actions = {
	"Missile": {
		"Type": "Bomb",
		"Name": "Missile",
		"IconPath": "res://Assets/sprites/missile.png",
		"Path": "res://Assets/buildings/MissileSilo.tscn",
		"Instance": "res://Assets/Missiles/testtest.tscn",
		"Needed_buildings": ["MissileSilo"],
		"Source_building": "MissileSilo",
		"ActionCost": 2,
		"Travel_time": 1,
		"Size": 1,
	},
	"Big Missile": {
		"Type": "Bomb",
		"Name": "Big Missile",
		"IconPath": "res://Assets/sprites/bigmissile.png",
		"Path": "res://Assets/buildings/MissileSilo.tscn",
		"Instance": "res://Assets/Missiles/testtest.tscn",
		"Needed_buildings": ["MissileSilo"],
		"Source_building": "MissileSilo",
		"ActionCost": 14,
		"Travel_time": 1,
		"Size": 5,
	},
}


var defensive_actions = {
	"Repair": {
		"Type": "Repair",
		"Name": "Repair",
		"IconPath": "res://Assets/sprites/Animated_Hammer1.png",
		"Needed_buildings": "",
		"Source_building": "",
		"ActionCost": 4,
		"Preparation": 1,
	},

	"Protect": {
		"Type": "Protect",
		"Name": "Protect",
		"IconPath": "res://Assets/sprites/Antiair.png",
		"ShieldIconPath": "res://Assets/Icons/shield.tscn",
		"Needed_buildings": ["AntiAir"],
		"Source_building": "AntiAir",
		"ActionCost": 5,
		"Preparation": 1,
		"Duration": 2,
	}
}
