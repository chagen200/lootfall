extends Node

func _ready():
    var R = preload("res://scripts/Ranks.gd")
    print("preload ok")
    print(R.ABILITIES.size())
    quit(0)
