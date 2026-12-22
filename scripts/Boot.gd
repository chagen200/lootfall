extends RefCounted
## QA only: a user://skip.txt listing autoload names suppresses them at boot, so a crash
## that survives every scene change can be pinned on one singleton without a re-export
## per guess. Absent file = nothing skipped, so shipping behaviour is untouched.

static func skipped(which: String) -> bool:
	var f := FileAccess.open("user://skip.txt", FileAccess.READ)
	if f == null:
		return false
	for line in f.get_as_text().split("\n", false):
		if line.strip_edges() == which:
			return true
	return false
