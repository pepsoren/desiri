extends RefCounted
## Counts checks and keeps the first few failure messages.

var passed := 0
var failed := 0
var group := ""


func that(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		return
	failed += 1
	if failed <= 40:
		printerr("  FAIL [%s] %s" % [group, what])


func near(a: float, b: float, tol: float, what: String) -> void:
	that(absf(a - b) <= tol, "%s: got %.3f, wanted %.3f" % [what, a, b])
