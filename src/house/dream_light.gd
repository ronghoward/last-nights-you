class_name DreamLight
extends RefCounted
## Fog, reflections, bounced light and exposure, shared by nights and the menu backdrop.


static func adjust(env: Environment, settings: Dictionary, cats_eyes: bool) -> void:
	var detailed: bool = settings.detailed
	if env.sky == null:
		var material := ShaderMaterial.new()
		material.shader = preload("res://src/house/ceiling_sky.gdshader")
		env.sky = Sky.new()
		env.sky.sky_material = material
		env.sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.background_mode = Environment.BG_COLOR
	# The same shade the fog fades to, so the pit has no visible end.
	var haze := Color(0.40, 0.42, 0.42)
	env.background_color = (haze.srgb_to_linear() * 0.3).linear_to_srgb()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.30, 0.36, 0.50)
	# Bounced light now comes from the lamps themselves, so the flat fill can drop.
	env.ambient_light_energy = (0.09 if detailed else 0.16) * (1.7 if cats_eyes else 1.0)
	# Only reflections use the sky: it is a ceiling of strip lights.
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.42 + 0.30 * float(settings.brightness)
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.1
	env.adjustment_saturation = 1.12
	env.fog_enabled = true
	env.fog_light_color = haze
	env.fog_light_energy = 0.12
	env.fog_density = 0.028 if detailed else 0.034
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.set_glow_level(0, 0.0)
	env.set_glow_level(2, 1.0)
	env.set_glow_level(4, 0.8)
	env.set_glow_level(6, 0.5)

	# Strip light bouncing off coloured vinyl and plastic: the room takes the
	# colour of its balls.
	env.sdfgi_enabled = detailed
	env.sdfgi_use_occlusion = true
	env.sdfgi_read_sky_light = false
	env.sdfgi_bounce_feedback = 0.6
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.12
	env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT
	env.sdfgi_energy = 0.85
	env.sdfgi_normal_bias = 1.1
	env.sdfgi_probe_bias = 1.1

	env.ssr_enabled = detailed
	# 96 steps was a showroom number: in a dim pit the reflections barely read,
	# so the march is cut to the steps that still show. The biggest single win.
	env.ssr_max_steps = 32
	env.ssr_fade_in = 0.12
	env.ssr_fade_out = 2.5
	env.ssr_depth_tolerance = 0.25

	env.ssao_enabled = detailed
	env.ssao_radius = 0.9
	env.ssao_intensity = 2.2
	env.ssao_detail = 0.6
	env.ssao_light_affect = 0.15
	# SSIL at radius 4 is invisible in these dark rooms; the cheaper radius
	# keeps the contact darkening without the wide march.
	env.ssil_enabled = detailed
	env.ssil_radius = 1.5
	env.ssil_intensity = 0.9

	# Haze that the lamps light from inside: shafts under each strip light,
	# and the flashlight's beam hanging in the air.
	env.volumetric_fog_enabled = detailed
	env.volumetric_fog_density = 0.0075
	env.volumetric_fog_albedo = Color(0.76, 0.78, 0.82)
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_detail_spread = 1.6
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_gi_inject = 0.25
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.volumetric_fog_temporal_reprojection_amount = 0.92


## The eye: it adapts slowly to dark and bright rooms, and the far pit softens.
static func eye(attributes: CameraAttributesPractical, settings: Dictionary) -> void:
	var detailed: bool = settings.detailed
	attributes.auto_exposure_enabled = detailed
	attributes.auto_exposure_scale = 0.32
	attributes.auto_exposure_speed = 0.35
	attributes.auto_exposure_min_sensitivity = 85.0
	attributes.auto_exposure_max_sensitivity = 150.0
	attributes.dof_blur_far_enabled = detailed
	attributes.dof_blur_far_distance = 22.0
	attributes.dof_blur_far_transition = 18.0
	attributes.dof_blur_near_enabled = false
	attributes.dof_blur_amount = 0.05
