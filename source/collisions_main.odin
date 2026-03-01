package collisions

import "base:builtin"
import "base:intrinsics"

import "core:fmt"
import "core:strings"
import "core:math/rand"
import "core:container/small_array"

import rl "vendor:raylib"

WINDOW_W, WINDOW_H :: 1200, 800;
TARGET_FPS :: 60;

main :: proc() {
	rl.SetTraceLogLevel(.ERROR);
	rl.InitWindow(WINDOW_W, WINDOW_H, "Collisions");
	rl.SetTargetFPS(TARGET_FPS);
	
	label_font := rl.LoadFont("C:/Windows/Fonts/arial.ttf");
	
	scene: Scene(f64);
	scene_type: Scene_Type;
	
	init_scene(&scene, scene_type);
	
	for !rl.WindowShouldClose() {
		free_all(context.temp_allocator);
		
		rl.BeginDrawing();
		rl.ClearBackground(rl.BLACK);
		
		mouse_screen_pos := v2f64(rl.GetMousePosition());
		
		prev_scene_type := scene_type;
		{
			scene_index := cast(int)scene_type;
			if rl.IsKeyPressed(.RIGHT) {
				scene_index += 1;
				if scene_index > len(Scene_Type) - 1 { scene_index = 0; }
			}
			if rl.IsKeyPressed(.LEFT) {
				scene_index -= 1;
				if scene_index < 0 { scene_index = len(Scene_Type) - 1; }
			}
			scene_type = cast(Scene_Type)scene_index;
		}
		
		if scene_type != prev_scene_type {
			init_scene(&scene, scene_type);
		}
		
		switch scene_type {
			case .Detection_Ray2D_Rect2D: {
				if rl.IsMouseButtonPressed(.RIGHT) {
					scene.ray2d.start = mouse_screen_pos;
				}
				scene.ray2d.dir = mouse_screen_pos - scene.ray2d.start;
				resolved_ray2d := scene.ray2d;
				
				resolved_ray2d.color = rl.WHITE;
				
				if rl.IsMouseButtonPressed(.MIDDLE) {
					x := 0; _ = x;
				}
				
				rects2d := small_array.slice(&scene.rects2d);
				rays2d  := make([]Ray2D(f64), len(rects2d), context.temp_allocator);
				results := make([]Detect_Ray2D_Rect2D_Result(f64), len(rects2d), context.temp_allocator);
				for _, rect2d_index in rects2d {
					rect2d := &rects2d[rect2d_index];
					ray2d  := &rays2d[rect2d_index];
					result := &results[rect2d_index];
					
					ray2d^  = { scene.ray2d.start, scene.ray2d.dir, rl.WHITE };
					result^ = detect_ray2d_rect2d(resolved_ray2d, rects2d[rect2d_index]);
					
					rect2d_color := rl.WHITE;
					
					if !result.did_hit && rect2d_index > 0 {
						result.contact_normal_near = results[rect2d_index - 1].contact_normal_near;
					}
					
					if result.did_hit {
						resolved_ray2d.dir += abs2(resolved_ray2d.dir) * (1 - result.t_near) * result.contact_normal_near;
						
						ray2d.dir = resolved_ray2d.dir;
						ray2d.color = rect2d.color;
						rect2d_color = rect2d.color;
					}
					
					DrawRay2D(ray2d^);
					rl.DrawRectangleLinesEx(raylib_rectangle_from_rect2d(rect2d^), 1, rect2d_color);
					
					{
						p := v2f32([2]f64{rect2d.position.x + 2, rect2d.position.y + rect2d.size.y + 2});
						DrawTextEx(label_font, fmt.tprint(result.reason), p, 15, 0, rect2d_color);
					}
					
					rl.DrawCircleV(v2f32(result.contact_point_near), 3, rect2d_color);
					// DrawTextEx(label_font, "near", result.contact_point_near, 20, 0, rect2d_color);
					rl.DrawCircleV(v2f32(result.contact_point_far),  3, rect2d_color);
					// DrawTextEx(label_font, "far",  result.contact_point_far,  20, 0, rect2d_color);
					
					rl.DrawLineV(v2f32(result.contact_point_near), v2f32(result.contact_point_near + result.contact_normal_near * resolved_ray2d.dir * 0.1), rect2d_color);
					rl.DrawLineV(v2f32(result.contact_point_far),  v2f32(result.contact_point_far  + result.contact_normal_far  * resolved_ray2d.dir * 0.1), rect2d_color);
				}
				
				DrawRay2D(scene.ray2d);
				// DrawRay2D(resolved_ray2d);
				
				rl.DrawTextEx(label_font, "Right-click anywhere to set ray origin", {10, 10}, 20, 0, rl.WHITE);
			}
		}
		
		rl.EndDrawing();
	}
}

Scene_Type :: enum {
	Detection_Ray2D_Rect2D
}

@(require_results)
get_random_color :: proc(gen := context.random_generator) -> rl.Color {
	context.random_generator = gen;
	
	normalized: [4]f32 = {3 = 1.0};
	bright_channel_count := 0;
	for &channel in normalized[:3] {
		is_bright := rand_bool(1.0 / 3.0);
		if bright_channel_count < 2 && is_bright {
			channel = min(rand.float32_range(0.5, 1.001), 1.0);
			bright_channel_count += 1;
		} else {
			channel = rand.float32_range(0.1, 0.5);
		}
	}
	
	return rl.ColorFromNormalized(normalized);
}

@(require_results)
rand_bool :: proc(likelyhood: f32, gen := context.random_generator) -> bool {
	return rand.float32() < likelyhood;
}

Scene :: struct($T: typeid) where intrinsics.type_is_float(T) {
	ray2d: Ray2D(T),
	rects2d: small_array.Small_Array(20, Rect2D(T)),
}

init_scene :: proc(scene: ^Scene($T), scene_type: Scene_Type) where intrinsics.type_is_float(T) {
	switch scene_type {
		case .Detection_Ray2D_Rect2D: {
			scene.ray2d.start = {60, 60};
			scene.ray2d.color = rl.ColorAlpha(rl.WHITE, 0.3);
			
			small_array.clear(&scene.rects2d);
			small_array.push_back(&scene.rects2d, Rect2D(T){position={300, 200}, size={100, 80}});
			small_array.push_back(&scene.rects2d, Rect2D(T){position={400, 200}, size={100, 80}});
			small_array.push_back(&scene.rects2d, Rect2D(T){position={500, 200}, size={100, 80}});
			small_array.push_back(&scene.rects2d, Rect2D(T){position={600, 200}, size={100, 80}});
			
			for &r in small_array.slice(&scene.rects2d) {
				r.color = get_random_color();
			}
		}
	}
}

DrawTextEx :: proc(font: rl.Font, text: string, position: [2]$T, fontSize: f32, spacing: f32, tint: rl.Color) {
	rl.DrawTextEx(font, strings.clone_to_cstring(text, context.temp_allocator), v2f32(position), fontSize, spacing, tint);
}

DrawRay2D :: proc(ray: Ray2D($T)) where intrinsics.type_is_float(T) {
	rl.DrawLineV(v2f32(ray.start), v2f32(ray.start) + v2f32(ray.dir), ray.color);
}

Detect_Ray2D_Rect2D_Result_Fail_Reason :: enum {
	None,
	Not_Pointing,
	Ray_Backwards,
	Ray_Too_Short
}

Detect_Ray2D_Rect2D_Result :: struct($T: typeid) where intrinsics.type_is_float(T) {
	contact_point_near: [2]T,
	contact_point_far: [2]T,
	contact_normal_near: [2]T,
	contact_normal_far: [2]T,
	t_near: T,
	t_far: T,
	did_hit: bool,
	reason: Detect_Ray2D_Rect2D_Result_Fail_Reason,
}

@(require_results)
detect_ray2d_rect2d :: proc(ray2d: Ray2D($T), rect2d: Rect2D(T)) -> (result: Detect_Ray2D_Rect2D_Result(T)) where intrinsics.type_is_float(T) {
	t_xy_near := ((rect2d.position)               - ray2d.start) / ray2d.dir;
	t_xy_far  := ((rect2d.position + rect2d.size) - ray2d.start) / ray2d.dir;
	
	result.did_hit = true;
	
	if t_xy_far.x < t_xy_near.x { t_xy_far.x, t_xy_near.x = t_xy_near.x, t_xy_far.x; }
	if t_xy_far.y < t_xy_near.y { t_xy_far.y, t_xy_near.y = t_xy_near.y, t_xy_far.y; }
	
	if t_xy_far.x < t_xy_near.y && result.did_hit { result.did_hit = false; result.reason = .Not_Pointing; }
	if t_xy_far.y < t_xy_near.x && result.did_hit { result.did_hit = false; result.reason = .Not_Pointing; }
	
	result.t_near = max(t_xy_near.x, t_xy_near.y);
	result.t_far  = min(t_xy_far.x,  t_xy_far.y);
	
	result.contact_point_near = ray2d.start + ray2d.dir * result.t_near;
	result.contact_point_far  = ray2d.start + ray2d.dir * result.t_far;
	
	if result.t_far  < 0 && result.did_hit { result.did_hit = false; result.reason = .Ray_Backwards; }
	if result.t_near > 1 && result.did_hit { result.did_hit = false; result.reason = .Ray_Too_Short; }
	
	if t_xy_near.x > t_xy_near.y {
		if ray2d.dir.x < 0 {
			result.contact_normal_near = {1, 0};
		} else {
			result.contact_normal_near = {-1, 0};
		}
	} else if t_xy_near.x < t_xy_near.y {
		if ray2d.dir.y < 0 {
			result.contact_normal_near = {0, 1};
		} else {
			result.contact_normal_near = {0, -1};
		}
	}
	
	if t_xy_far.x > t_xy_far.y {
		if ray2d.dir.x < 0 {
			result.contact_normal_far = {0, -1};
		} else {
			result.contact_normal_far = {0, 1};
		}
	} else if t_xy_far.x < t_xy_far.y {
		if ray2d.dir.y < 0 {
			result.contact_normal_far = {-1, 0};
		} else {
			result.contact_normal_far = {1, 0};
		}
	}
	
	return;
}

Ray2D :: struct($T: typeid) where intrinsics.type_is_float(T) {
	start: [2]T,
	dir: [2]T,
	color: rl.Color,
}

Rect2D :: struct($T: typeid) where intrinsics.type_is_float(T) {
	position: [2]T,
	size: [2]T,
	color: rl.Color,
}

@(require_results)
rect2d_from_raylib_rectangle :: proc "contextless" ($T: typeid, rect: rl.Rectangle, color := rl.WHITE) -> Rect2D(T) where intrinsics.type_is_float(T) {
	return {position = {T(rect.x), T(rect.y)}, size = {T(rect.width), T(rect.height)}, color = color};
}

@(require_results)
raylib_rectangle_from_rect2d :: proc "contextless" (rect: Rect2D($T)) -> rl.Rectangle where intrinsics.type_is_float(T) {
	return {x = f32(rect.position.x), y = f32(rect.position.y), width = f32(rect.size.x), height = f32(rect.size.y)};
}

@(require_results)
v2f32 :: proc "contextless" (v: [2]$T) -> [2]f32 where intrinsics.type_is_float(T) {
	return {f32(v.x), f32(v.y)};
}

@(require_results)
v2f64 :: proc "contextless" (v: [2]$T) -> [2]f64 where intrinsics.type_is_float(T) {
	return {f64(v.x), f64(v.y)};
}

abs2 :: proc{abs2f32, abs2f64}

abs2f32 :: proc "contextless" (v: [2]f32) -> [2]f32 {
	return {builtin.abs(v.x), builtin.abs(v.y)};
}

abs2f64 :: proc "contextless" (v: [2]f64) -> [2]f64 {
	return {builtin.abs(v.x), builtin.abs(v.y)};
}
