class_name Prof
## Tiny opt-in profiler: Prof.add("label", usec) accumulates; the bot prints it.
static var on := "--bot" in OS.get_cmdline_user_args()
static var acc := {}

static func add(label: String, us: int) -> void:
	acc[label] = acc.get(label, 0) + us

static func report(frames: int) -> String:
	var keys := acc.keys()
	keys.sort_custom(func(a, b): return acc[a] > acc[b])
	var out := []
	for k in keys:
		out.append("%s %.2f" % [k, acc[k] / 1000.0 / maxf(frames, 1)])
	acc.clear()
	return "  ".join(out)
