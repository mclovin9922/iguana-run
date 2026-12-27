class_name Relief extends RefCounted
## The clods, hollows and craters on top of the smooth terrain. The same table
## and the same sums shape the sand on screen (patch.gdshader) and tell every
## foot, belly and body where the sand really is.
const N := 200                       # tiles every 20 m
const CELL := .1
const HALF := 16.0                   # half the width of the detailed patch
const MAXC := 10
var course: Ground
var t := PackedFloat32Array()
var tex: ImageTexture
var centre := Vector2.ZERO           # of the patch
var holes: Array[Vector4] = []       # x, z, radius, depth

func _init(c: Ground) -> void:
	course = c; t.resize(N * N); var rng := RandomNumberGenerator.new(); rng.seed = 41
	for o in [[20, .13], [44, .06], [100, .035]]:
		var n: int = o[0]; var g := PackedFloat32Array(); g.resize(n * n)
		for i in n * n: g[i] = rng.randf()
		for j in N:
			for i in N:
				var x := i * n / float(N); var y := j * n / float(N); var a := int(x); var b := int(y); var u := x - a; var v := y - b; u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v)
				var a1 := (a + 1) % n; var b1 := (b + 1) % n
				t[j * N + i] += lerpf(lerpf(g[b * n + a], g[b * n + a1], u), lerpf(g[b1 * n + a], g[b1 * n + a1], u), v) * o[1]
	for i in N * N: t[i] -= .11
	tex = ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RF, t.to_byte_array()))

func dig(p: Vector3, r: float, depth: float) -> void:
	for h in holes: if Vector2(h.x - p.x, h.y - p.z).length() < r * .8: return
	holes.append(Vector4(p.x, p.z, r, depth)); if holes.size() > MAXC: holes.pop_front()

func hole(x: float, z: float) -> float:
	var s := 0.0
	for h in holes:
		var dx := absf(x - h.x); var dz := absf(z - h.y); if dx > h.z * 2.0 or dz > h.z * 2.0: continue
		var d := sqrt(dx * dx + dz * dz) / h.z
		if d < 2.0: s += h.w * (.38 * exp(-(d - 1.05) * (d - 1.05) * 14.0) - maxf(0, 1.0 - d * d))
	return s

## Height of the sand you can see.
func floor_h(x: float, z: float) -> float:
	var h := course.height(x, z); var l := maxf(absf(x - centre.x), absf(z - centre.y)) / HALF
	if l > .98: return h
	var fx := x / CELL; var fz := z / CELL; var i := floori(fx); var j := floori(fz); var u := fx - i; var v := fz - j
	var i0 := posmod(i, N); var i1 := (i0 + 1) % N; var j0 := posmod(j, N) * N; var j1 := posmod(j + 1, N) * N
	var r := lerpf(lerpf(t[j0 + i0], t[j0 + i1], u), lerpf(t[j1 + i0], t[j1 + i1], u), v)
	if course.bare: r *= course.lumps(x, z)
	if holes: r += hole(x, z)
	if l < .72: return h + r
	var e := 1.0 - smoothstep(.72, .98, l); return h + maxf(0.0, r * e - (1.0 - e) * .10)

## How a body of this length lies: height under its middle, and which way is up.
func stand(P: Vector3, yaw: float, size: float) -> Array:
	var f := Vector3(-sin(yaw), 0, -cos(yaw)); var s := Vector3(-f.z, 0, f.x); var a := size * .20; var b := size * .13
	var fl := floor_h(P.x + f.x * a - s.x * b, P.z + f.z * a - s.z * b); var fr := floor_h(P.x + f.x * a + s.x * b, P.z + f.z * a + s.z * b)
	var bl := floor_h(P.x - f.x * a - s.x * b, P.z - f.z * a - s.z * b); var br := floor_h(P.x - f.x * a + s.x * b, P.z - f.z * a + s.z * b)
	var up := Vector3.UP * 1.0 - f * ((fl + fr - bl - br) * .5 / (2 * a)) - s * ((fr + br - fl - bl) * .5 / (2 * b)) * .7
	return [(fl + fr + bl + br) * .25, up.normalized()]
