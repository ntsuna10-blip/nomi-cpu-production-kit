"""Procedural Blender FX passes (Cycles CPU, RGBA, 24 fps, 960x544) for compositing over any plate.

Run: blender -b --factory-startup --python-exit-code 1 --python particle_fx.py -- <out_dir> <element> [frames] [seed]
elements: snow_swirl | gold_vortex | glitter_burst | light_ring
All geometry/motion is procedural (native particles + force fields + Geometry-Nodes-free keyframes);
no external assets. GPU is never requested (CPU device forced) so a running GPU job is never disturbed.
"""
import bpy, sys, math, random
from mathutils import Vector

if '--' not in sys.argv:
    raise SystemExit('usage: particle_fx.py -- <out_dir> <element> [frames] [seed]')
argv = sys.argv[sys.argv.index('--') + 1:]
if not 2 <= len(argv) <= 4:
    raise SystemExit('usage: particle_fx.py -- <out_dir> <element> [frames] [seed]')
OUT, ELEM = argv[0], argv[1]
try:
    FRAMES = int(argv[2]) if len(argv) > 2 else 120
    SEED = int(argv[3]) if len(argv) > 3 else 7
except ValueError:
    raise SystemExit('particle_fx: frames and seed must be integers')
if FRAMES <= 0:
    raise SystemExit('particle_fx: frames must be positive')
random.seed(SEED)

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = 'CYCLES'
sc.cycles.device = 'CPU'
try:
    bpy.context.preferences.addons['cycles'].preferences.compute_device_type = 'NONE'
except Exception:
    pass
sc.cycles.samples = 24
sc.cycles.use_denoising = False
sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = 960, 544, 100
sc.render.fps = 24
sc.frame_start, sc.frame_end = 1, FRAMES
sc.render.film_transparent = True
sc.render.use_motion_blur = True
sc.render.motion_blur_shutter = 0.3
sc.render.image_settings.file_format = 'PNG'
sc.render.image_settings.color_mode = 'RGBA'
sc.render.image_settings.color_depth = '16'
sc.view_settings.view_transform = 'Standard'   # keep emissive colours literal for compositing
sc.render.filepath = f"{OUT}/{ELEM}_"
sc.cycles.max_bounces = 2

cam_data = bpy.data.cameras.new('cam'); cam = bpy.data.objects.new('cam', cam_data)
sc.collection.objects.link(cam); sc.camera = cam
cam.location = (0, -6.0, 0); cam.rotation_euler = (math.radians(90), 0, 0)
cam_data.lens = 40
cam_data.dof.use_dof = True; cam_data.dof.focus_distance = 6.0; cam_data.dof.aperture_fstop = 2.0

def emit_mat(name, rgb, strength):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    em = nt.nodes.new('ShaderNodeEmission'); em.inputs['Color'].default_value = (*rgb, 1); em.inputs['Strength'].default_value = strength
    out = nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(em.outputs[0], out.inputs[0])
    return m

def flake(name, size, mat, ico=True):
    if ico:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=size, location=(0, 0, -50))
    else:
        bpy.ops.mesh.primitive_plane_add(size=size, location=(0, 0, -50))
    o = bpy.context.active_object; o.name = name; o.data.materials.append(mat)
    return o

def emitter(name, loc, scale, count, life, inst, vel=(0, 0, 0), rnd_vel=0.0, gravity=1.0, size_rand=0.6,
            frame_start=1, frame_end=None, emit_from='VOLUME', brownian=0.0, drag=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    e = bpy.context.active_object; e.name = name; e.scale = scale
    e.show_instancer_for_render = False; e.show_instancer_for_viewport = False
    e.modifiers.new('ps', 'PARTICLE_SYSTEM'); ps = e.particle_systems[0]; ps.seed = SEED
    s = ps.settings
    s.count = count; s.frame_start = frame_start; s.frame_end = frame_end or frame_start + 1
    s.lifetime = life; s.lifetime_random = 0.3; s.emit_from = emit_from
    s.normal_factor = 0.0; s.object_align_factor = vel; s.factor_random = rnd_vel
    s.render_type = 'OBJECT'; s.instance_object = inst; s.particle_size = 1.0; s.size_random = size_rand
    s.use_rotations = True; s.rotation_factor_random = 1.0; s.angular_velocity_mode = 'RAND'; s.angular_velocity_factor = 0.6
    s.effector_weights.gravity = gravity; s.brownian_factor = brownian; s.drag_factor = drag
    if hasattr(s, "use_render_emitter"): s.use_render_emitter = False
    return e

def field(kind, loc, strength, **kw):
    bpy.ops.object.effector_add(type=kind, location=loc)
    f = bpy.context.active_object; f.field.strength = strength
    for k, v in kw.items(): setattr(f.field, k, v)
    return f

if ELEM == 'snow_swirl':
    # snow lifts from the floor, spirals around, drifts back down.
    ivory = emit_mat('snow', (0.95, 0.93, 0.9), 0.9); sparkle = emit_mat('glint', (1.0, 0.74, 0.36), 1.1)
    f1 = flake('f1', 0.025, ivory); f2 = flake('f2', 0.012, sparkle)
    emitter('floor', (0, 0, -1.9), (5.2, 2.6, 0.15), 2200, int(FRAMES * 1.6), f1, vel=(0, 0, 5.2), rnd_vel=1.8, gravity=0.16,
            frame_start=1, frame_end=int(FRAMES * 0.45), brownian=0.6, drag=0.35)
    emitter('glints', (0, 0, -1.8), (4.6, 2.4, 0.2), 260, int(FRAMES * 1.6), f2, vel=(0, 0, 4.6), rnd_vel=1.6, gravity=0.12,
            frame_start=1, frame_end=int(FRAMES * 0.5), brownian=0.8, drag=0.3)
    field('VORTEX', (0, 0, 0), 1.8, flow=0.0)
    field('TURBULENCE', (0, 0, 0), 3.0, size=1.2, noise=1.0)
elif ELEM == 'gold_vortex':
    # golden glints and snowflakes spiral toward the frame centre.
    gold = emit_mat('gold', (1.0, 0.66, 0.26), 1.2); ivory = emit_mat('snow', (0.95, 0.93, 0.88), 0.85)
    g = flake('g', 0.018, gold); s = flake('s', 0.022, ivory)
    for nm, inst, cnt in (('ringA', g, 900), ('ringB', s, 700)):
        emitter(nm, (0, 0, 0), (4.5, 1.5, 2.6), cnt, FRAMES, inst, gravity=0.0, frame_start=1,
                frame_end=int(FRAMES * 0.8), brownian=0.25, drag=0.15)
    field('VORTEX', (0, 0, 0), 9.0, flow=0.0).rotation_euler = (math.radians(90), 0, 0)
    field('FORCE', (0, 0, 0), -4.5, falloff_type='SPHERE')
elif ELEM == 'glitter_burst':
    # a puff of glitter bursts from a point, hangs, and sparkles down.
    gold = emit_mat('gold', (1.0, 0.68, 0.28), 1.15); ivory = emit_mat('snow', (0.95, 0.93, 0.9), 0.9)
    g = flake('g', 0.02, gold, ico=False); s = flake('s', 0.024, ivory)
    for nm, inst, cnt in (('burstG', g, 700), ('burstS', s, 1100)):
        emitter(nm, (0, 0, -0.9), (0.15, 0.15, 0.15), cnt, int(FRAMES * 1.8), inst, vel=(0, 0, 2.8), rnd_vel=1.3, gravity=0.12,
                frame_start=6, frame_end=10, brownian=0.3, drag=1.3)
    field('TURBULENCE', (0, 0, 0), 1.2, size=0.6, noise=0.8)
elif ELEM == 'light_ring':
    # a ring of golden light ripples outward from centre-top, fades over ~2.5 s.
    gold = emit_mat('ring', (1.0, 0.7, 0.3), 1.2)
    bpy.ops.mesh.primitive_torus_add(major_radius=1.0, minor_radius=0.025, location=(0, 0, 0.6))
    ring = bpy.context.active_object; ring.rotation_euler = (math.radians(78), 0, 0); ring.data.materials.append(gold)
    em = gold.node_tree.nodes['Emission']
    for fr, sc_, st in ((1, 0.05, 1.3), (12, 1.4, 1.1), (36, 3.4, 0.35), (60, 5.0, 0.0)):
        ring.scale = (sc_, sc_, sc_); ring.keyframe_insert('scale', frame=fr)
        em.inputs['Strength'].default_value = st; em.inputs['Strength'].keyframe_insert('default_value', frame=fr)
    sc.frame_end = min(FRAMES, 72)
else:
    raise SystemExit('unknown element ' + ELEM)

bpy.ops.render.render(animation=True)
print('FX_DONE', ELEM, sc.frame_end)
