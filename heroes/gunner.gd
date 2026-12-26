extends RefCounted
## The basic gun, for whoever has no hero yet. Its numbers are in sim/tuning.gd.

const Hero := preload("res://heroes/hero.gd")
const Gun := preload("res://player/gun.gd")


static func make() -> Hero:
	var h := Hero.new()
	h.key = "gun"
	h.title = "GUN"
	h.many = true
	h.gun = Gun.Spec.new()
	return h
