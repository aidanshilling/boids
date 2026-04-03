package main

import "core:fmt"
import "core:math"
import "core:math/rand"
import rl "vendor:raylib"

// window constants
SCREEN_WIDTH :: 1920
SCREEN_HEIGHT :: 1200
WINDOW_NAME :: "boids"

// Sets the number of ticks per second
TICK_SPEED :: 60

Boid :: struct {
	position: rl.Vector2,
	size:     f32,
	radius:   f32,
	angle:    f32,
	speed:    f32,
	color:    rl.Color,
}

boid_draw :: proc(boid: Boid) {
	direction := rl.Vector2{math.cos(boid.angle), math.sin(boid.angle)}

	v1: rl.Vector2 = rl.Vector2{boid.size, 0}
	v1 = rotate_tri(v1, direction)

	v2: rl.Vector2 = rl.Vector2{-boid.size, -boid.size}
	v2 = rotate_tri(v2, direction)

	v3: rl.Vector2 = rl.Vector2{-boid.size, boid.size}
	v3 = rotate_tri(v3, direction)

	// Draw detection radius
	//rl.DrawCircleV(boid.position, boid.radius, rl.ColorAlpha(rl.RED, 0.1))

	rl.DrawTriangle(v1 + boid.position, v2 + boid.position, v3 + boid.position, boid.color)
}

boid_rotate :: proc(boid: ^Boid, angle: f32) {
	boid.angle += angle
}

boid_move :: proc(boid: ^Boid, dt: f32) {
	boid.position.x += math.cos(boid.angle) * boid.speed * dt
	boid.position.y += math.sin(boid.angle) * boid.speed * dt
}

rotate_tri :: proc(p: rl.Vector2, dir: rl.Vector2) -> rl.Vector2 {
	rotated_p: rl.Vector2 = rl.Vector2{0, 0}

	rotated_p.x = dir.x * p.x - dir.y * p.y
	rotated_p.y = dir.y * p.x + dir.x * p.y

	return rotated_p
}

spawnBoids :: proc(num: i32) -> [dynamic]Boid {
	colors: [9]rl.Color = {
		rl.RED,
		rl.BLUE,
		rl.ORANGE,
		rl.PINK,
		rl.PURPLE,
		rl.MAGENTA,
		rl.MAROON,
		rl.GREEN,
		rl.DARKGREEN,
	}

	boids: [dynamic]Boid = {}

	for i in 0 ..< num {
		pos := rl.Vector2 {
			rand.float32_range(0, SCREEN_WIDTH),
			rand.float32_range(0, SCREEN_HEIGHT),
		}
		size: f32 = 5.0
		angle := rand.float32_range(0, math.TAU)
		speed: f32 = 200.0
		color := colors[rand.int_range(0, len(colors))]

		b := Boid{pos, size, size * 50, angle, speed, color}
		append(&boids, b)
	}

	return boids
}

alignment :: proc(target: ^Boid, boids: [dynamic]Boid, dt: f32) {
	sum := rl.Vector2{0, 0}
	for boid in boids {
		if rl.Vector2Distance(boid.position, target.position) > target.radius {continue}
		sum.x += boid.angle != target.angle ? math.cos(boid.angle) : 0
		sum.y += boid.angle != target.angle ? math.sin(boid.angle) : 0
	}
	n := f32(len(boids)) - 1
	avg_angle := math.atan2(sum.y / n, sum.x / n)

	diff := avg_angle - target.angle
	for diff > math.PI {diff -= math.TAU}
	for diff < -math.PI {diff += math.TAU}

	TURN_SPEED :: 1.0
	target.angle += math.clamp(diff, -TURN_SPEED * dt, TURN_SPEED * dt)
}

coherence :: proc(target: ^Boid, boids: [dynamic]Boid, dt: f32) {
	sum := rl.Vector2{0, 0}
	for boid in boids {
		if rl.Vector2Distance(boid.position, target.position) > target.radius {continue}
		sum.x += boid.position != target.position ? boid.position.x : 0
		sum.y += boid.position != target.position ? boid.position.y : 0
	}
	n := f32(len(boids))
	avg_pos := rl.Vector2{sum.x / n, sum.y / n}
	direction := avg_pos - target.position
	dir_angle := math.atan2(direction.y, direction.x)

	diff := dir_angle - target.angle
	for diff > math.PI {diff -= math.TAU}
	for diff < -math.PI {diff += math.TAU}

	TURN_SPEED :: 1.0
	target.angle += math.clamp(diff, -TURN_SPEED * dt, TURN_SPEED * dt)
}

avoid :: proc(target: ^Boid, boids: [dynamic]Boid, dt: f32) {
	MIN_DISTANCE := target.size * 10
	for boid in boids {
		if rl.Vector2Distance(boid.position, target.position) > target.radius {continue}
		if rl.Vector2Distance(target.position, boid.position) < MIN_DISTANCE {
			away_vector := target.position - boid.position
			away_angle := math.atan2(away_vector.y, away_vector.x)

			diff := away_angle - target.angle
			for diff > math.PI {diff -= math.TAU}
			for diff < -math.PI {diff += math.TAU}


			TURN_SPEED :: 1.0
			target.angle += math.clamp(diff, -TURN_SPEED * dt, TURN_SPEED * dt)
		}
	}
}

boid_avoid_walls :: proc(target: ^Boid, dt: f32) {
	// if boid is within 40 pixels of a wall it should start turning
	MIN_DISTANCE := target.size * 10
	TURN_SPEED :: 5.0

	target_angle := target.angle

	if target.position.x < MIN_DISTANCE {
		// turn right
		target_angle = 0
	}
	if target.position.x > SCREEN_WIDTH - MIN_DISTANCE {
		// turn left
		target_angle = math.PI
	}
	if target.position.y < MIN_DISTANCE {
		// turn down
		target_angle = math.PI / 2
	}
	if target.position.y > SCREEN_HEIGHT - MIN_DISTANCE {
		// turn up (yooooooo)
		target_angle = -(math.PI / 2)
	}

	if target_angle != target.angle {
		diff := target_angle - target.angle
		for diff > math.PI {diff -= math.TAU}
		for diff < -math.PI {diff += math.TAU}
		target.angle += math.clamp(diff, -TURN_SPEED * dt, TURN_SPEED * dt)
	}
}


main :: proc() {
	rl.InitWindow(SCREEN_WIDTH, SCREEN_HEIGHT, WINDOW_NAME)
	rl.SetTargetFPS(TICK_SPEED)

	boids := spawnBoids(200)

	for !rl.WindowShouldClose() {
		dt := rl.GetFrameTime()

		rl.BeginDrawing()
		rl.ClearBackground(rl.RAYWHITE)

		for i in 0 ..< len(boids) {
			boid_draw(boids[i])
		}

		// boid should have a direction vector
		// boid will face that direction and move in that direction at a set speed
		// boid_move(&b, dt)
		// boid_rotate(&b, -1.0 * dt)

		rl.EndDrawing()

		for i in 0 ..< len(boids) {
			coherence(&boids[i], boids, dt)
			avoid(&boids[i], boids, dt)
			alignment(&boids[i], boids, dt)
			boid_avoid_walls(&boids[i], dt)
			boid_move(&boids[i], dt)

		}

	}
}
