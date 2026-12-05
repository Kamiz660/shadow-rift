@tool
class_name ProceduralTextures
extends RefCounted

## Shared procedural texture factory (no external image assets).
## Generates and caches seamless FastNoiseLite textures, radial gradients,
## and crisp particle shapes synchronously so GL Compatibility shaders and
## GPUParticles2D render on frame 1 without external PNGs.

static var _cache: Dictionary = {}


static func get_soft_disc_texture(size: int = 64) -> GradientTexture2D:
	var key := "disc_%d" % size
	if _cache.has(key):
		return _cache[key] as GradientTexture2D
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.55),
		Color(1.0, 1.0, 1.0, 0.14),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.62, 1.0])
	var tex := GradientTexture2D.new()
	tex.width = size
	tex.height = size
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.98, 0.5)
	_cache[key] = tex
	return tex


static func get_glow_ring_texture(size: int = 128) -> GradientTexture2D:
	var key := "ring_%d" % size
	if _cache.has(key):
		return _cache[key] as GradientTexture2D
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0),
		Color(1.0, 1.0, 1.0, 0.12),
		Color(1.0, 1.0, 1.0, 0.85),
		Color(1.0, 1.0, 1.0, 0.2),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.58, 0.78, 0.9, 1.0])
	var tex := GradientTexture2D.new()
	tex.width = size
	tex.height = size
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.98, 0.5)
	_cache[key] = tex
	return tex


static func get_spark_streak_texture() -> ImageTexture:
	var key := "spark_streak"
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var w := 32
	var h := 12
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var ny := absf((float(y) + 0.5) / float(h) * 2.0 - 1.0)
		for x in range(w):
			var nx := absf((float(x) + 0.5) / float(w) * 2.0 - 1.0)
			# Elongated diamond core with feathered edge
			var d := clampf(1.0 - (nx * 0.88 + ny * 0.95), 0.0, 1.0)
			var alpha := pow(d, 1.45)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_perlin_noise_texture(size: int = 256, seed_val: int = 101) -> ImageTexture:
	var key := "perlin_%d_%d" % [size, seed_val]
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.022
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	noise.fractal_gain = 0.52
	var img := noise.get_seamless_image(size, size, false, false, 0.25)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_cellular_noise_texture(size: int = 256, seed_val: int = 202) -> ImageTexture:
	var key := "cellular_%d_%d" % [size, seed_val]
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.036
	noise.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	var img := noise.get_seamless_image(size, size, false, false, 0.2)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func create_tapered_trail(
	width: float,
	col_start: Color,
	col_end: Color,
	additive: bool = true
) -> Line2D:
	var line := Line2D.new()
	line.width = width
	var wc := Curve.new()
	wc.add_point(Vector2(0.0, 1.0))
	wc.add_point(Vector2(0.4, 0.6))
	wc.add_point(Vector2(1.0, 0.05))
	line.width_curve = wc
	var grad := Gradient.new()
	grad.colors = PackedColorArray([col_start, col_end])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	line.gradient = grad
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	if additive:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		line.material = mat
	return line


static func create_burst_particles(opts: Dictionary) -> GPUParticles2D:
	var p := GPUParticles2D.new()
	p.amount = int(opts.get("amount", 18))
	p.lifetime = float(opts.get("lifetime", 0.35))
	p.one_shot = bool(opts.get("one_shot", true))
	p.explosiveness = float(opts.get("explosiveness", 0.88))
	var tex: Texture2D = get_spark_streak_texture()
	if not bool(opts.get("streak", true)):
		tex = get_soft_disc_texture(32)
	p.texture = tex

	var mat := ParticleProcessMaterial.new()
	var ring_r := float(opts.get("ring_radius", 0.0))
	if ring_r > 0.0:
		mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		mat.emission_ring_radius = ring_r
		mat.emission_ring_inner_radius = ring_r * float(opts.get("ring_inner_frac", 0.65))
		mat.emission_ring_height = 0.0
	else:
		mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT

	var raw_dir: Variant = opts.get("direction", Vector2.RIGHT)
	var dir2: Vector2 = raw_dir if raw_dir is Vector2 else (Vector2(raw_dir.x, raw_dir.y) if raw_dir is Vector3 else Vector2.RIGHT)
	dir2 = dir2.normalized() if dir2.length_squared() > 0.0001 else Vector2.RIGHT
	mat.direction = Vector3(dir2.x, dir2.y, 0.0)
	mat.spread = float(opts.get("spread", 180.0))
	mat.initial_velocity_min = float(opts.get("min_speed", 60.0))
	mat.initial_velocity_max = float(opts.get("max_speed", 180.0))
	var grav2: Vector2 = opts.get("gravity", Vector2.ZERO) as Vector2
	mat.gravity = Vector3(grav2.x, grav2.y, 0.0)
	mat.damping_min = float(opts.get("damping", 90.0))
	mat.damping_max = mat.damping_min * 1.4
	mat.scale_min = float(opts.get("min_scale", 0.32))
	mat.scale_max = float(opts.get("max_scale", 0.72))

	var orbit_v := float(opts.get("orbit_velocity", 0.0))
	if absf(orbit_v) > 0.001:
		mat.orbit_velocity_min = orbit_v * 0.85
		mat.orbit_velocity_max = orbit_v * 1.15

	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		opts.get("color_start", Color(1.0, 1.0, 1.0, 0.95)) as Color,
		opts.get("color_end", Color(1.0, 1.0, 1.0, 0.0)) as Color,
	])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	var ramp := GradientTexture1D.new()
	ramp.gradient = grad
	mat.color_ramp = ramp
	p.process_material = mat

	if bool(opts.get("additive", true)):
		var cm := CanvasItemMaterial.new()
		cm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		p.material = cm
	return p
