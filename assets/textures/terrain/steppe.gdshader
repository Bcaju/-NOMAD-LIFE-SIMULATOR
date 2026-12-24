shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

varying vec3 world_pos;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    float center =
        sin(world_pos.z * 0.005) * 40.0
        + sin(world_pos.z * 0.012) * 12.0;

    float distance = abs(world_pos.x - center);
    if (world_pos.z >= -120.0 && world_pos.z <= 230.0) {
        float branch = center + 65.0 * sin((world_pos.z + 120.0) * 0.009);
        distance = min(distance, abs(world_pos.x - branch));
    }

    vec3 grass = vec3(0.34, 0.44, 0.19);
    vec3 dry_grass = vec3(0.49, 0.47, 0.26);
    vec3 dirt = vec3(0.48, 0.36, 0.23);
    vec3 track = vec3(0.36, 0.27, 0.17);

    float variation =
        sin(world_pos.x * 0.08)
        * cos(world_pos.z * 0.07);

    vec3 ground = mix(
        grass, dry_grass,
        variation * 0.5 + 0.5
    );

    float field = sin(world_pos.x * 0.025) * cos(world_pos.z * 0.025);
    if (field > 0.75) {
        ground = vec3(0.42, 0.41, 0.38);
    } else if (field < -0.75) {
        ground = vec3(0.66, 0.54, 0.34);
    } else if (sin(world_pos.x * 0.017 + world_pos.z * 0.023) > 0.93) {
        ground = vec3(0.28, 0.20, 0.14);
    }

    float road = 1.0 - smoothstep(
        2.8, 3.2, distance
    );

    float wheel_track = 1.0 - smoothstep(
        0.35, 0.65, abs(distance - 1.05)
    );

    float middle_grass = 1.0 - smoothstep(
        0.2, 0.65, distance
    );

    vec3 road_color = mix(dirt, track, wheel_track);
    road_color = mix(
        road_color, ground, middle_grass * 0.8
    );

    float detail = sin(world_pos.x * 4.7 + world_pos.z * 2.1) * cos(world_pos.z * 5.3);
    float fade = 1.0 - smoothstep(35.0, 100.0, length(VERTEX));
    ALBEDO = mix(ground, road_color, road) * (1.0 + detail * 0.08 * fade);
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
}
