shader_type spatial;
render_mode cull_disabled, depth_draw_never, diffuse_burley, specular_schlick_ggx;

uniform vec4 wave_a = vec4(0.10, 1.0, 0.085, 5.5);
uniform vec4 wave_b = vec4(-0.28, 1.0, 0.065, 3.2);
uniform vec4 wave_c = vec4(0.36, 1.0, 0.050, 1.8);
uniform vec4 wave_d = vec4(-0.13, 1.0, 0.030, 0.95);
uniform float wave_time = 0.0;
uniform vec4 shallow_color : source_color = vec4(0.08, 0.35, 0.43, 1.0);
uniform vec4 deep_color : source_color = vec4(0.015, 0.10, 0.24, 1.0);
uniform float depth_distance = 3.0;
uniform float roughness_value = 0.14;
uniform float refraction_strength = 0.018;
uniform sampler2D normal_map_a : hint_normal, repeat_enable;
uniform sampler2D normal_map_b : hint_normal, repeat_enable;
uniform sampler2D foam_noise : repeat_enable;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

varying vec2 water_world;
varying float shore;

vec3 gerstner(vec4 wave, vec2 p, float t) {
    vec2 d = normalize(wave.xy);
    float k = 6.2831853 / max(wave.w, 0.01);
    float c = sqrt(9.8 / k);
    float f = k * (dot(d, p) - c * t);
    float a = wave.z / k;
    return vec3(d.x * a * cos(f), a * sin(f), d.y * a * cos(f));
}

void vertex() {
    vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
    water_world = p;
    shore = abs(UV.x * 2.0 - 1.0);
    float edge_fade = 1.0 - smoothstep(0.68, 0.98, shore);
    vec3 movement = gerstner(wave_a, p, wave_time) + gerstner(wave_b, p, wave_time)
                  + gerstner(wave_c, p, wave_time) + gerstner(wave_d, p, wave_time);
    VERTEX += movement * edge_fade;
}

void fragment() {
    vec2 p = water_world;
    vec3 na = texture(normal_map_a, p * 0.22 + vec2(0.015, -0.065) * wave_time).rgb;
    vec3 nb = texture(normal_map_b, p * 0.48 + vec2(-0.025, -0.11) * wave_time).rgb;
    vec3 normal_detail = normalize(vec3((na.xy + nb.xy - 1.0) * 0.55, 1.0));
    NORMAL_MAP = normal_detail * 0.5 + 0.5;
    NORMAL_MAP_DEPTH = 0.32;

    float raw_depth = texture(depth_texture, SCREEN_UV).r;
    vec4 scene_view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
    scene_view.xyz /= max(scene_view.w, 0.0001);
    float water_depth = max(0.0, -scene_view.z + VERTEX.z);
    float depth_mix = max(smoothstep(0.05, max(depth_distance, 0.1), water_depth),
                          1.0 - smoothstep(0.25, 0.90, shore));
    vec3 water_color = mix(shallow_color.rgb, deep_color.rgb, depth_mix);
    water_color = mix(water_color, shallow_color.rgb, smoothstep(0.48, 0.92, shore) * 0.58);

    float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 4.0);
    vec2 refracted_uv = SCREEN_UV + (normal_detail.xy - 0.5) * refraction_strength * (1.0 - shore * 0.55);
    vec3 behind = texture(screen_texture, clamp(refracted_uv, vec2(0.001), vec2(0.999))).rgb;
    water_color = mix(water_color, behind, (1.0 - fresnel) * (1.0 - depth_mix) * 0.15);
    water_color = mix(water_color, vec3(0.52, 0.72, 0.82), fresnel * 0.34);

    float foam_pattern = texture(foam_noise, p * 0.8 + vec2(0.0, -wave_time * 0.18)).r;
    float shoreline_foam = smoothstep(0.78, 0.97, shore) * smoothstep(0.48, 0.71, foam_pattern);
    float ripple_foam = (1.0 - depth_mix) * smoothstep(0.76, 0.87, foam_pattern) * 0.18;
    float foam = clamp(shoreline_foam * 0.70 + ripple_foam, 0.0, 1.0);
    ALBEDO = mix(water_color, vec3(0.84, 0.95, 0.96), foam);
    float flow_glint = smoothstep(0.69, 0.83, texture(foam_noise, p * vec2(0.55, 1.25) + vec2(0.0, -wave_time * 0.34)).r);
    ALBEDO += vec3(0.09, 0.15, 0.19) * flow_glint * (1.0 - shore);
    ROUGHNESS = mix(roughness_value, 0.35, foam);
    SPECULAR = 0.55;
    ALPHA = mix(0.88, 0.98, depth_mix);
}
