"""Render the hangar's small, palette-limited pixel sprites with Blender.

Run with Blender 5.x:
  blender --background --factory-startup --python tools/render_pixel_art.py -- assets/pixel

Sprites use an orthographic top-down camera, emission materials, integer pixel
coordinates, and a transparent background so Godot can scale them with nearest
filtering without importing a 3D runtime dependency.
"""
import bpy
import math
import os
import sys


SIZE = 128
OUT_DIR = os.path.abspath(sys.argv[sys.argv.index("--") + 1]) if "--" in sys.argv else os.path.abspath("assets/pixel")

PALETTE = {
    "outline": "#101a2a",
    "shadow": "#1b2a40",
    "steel": "#405873",
    "mid": "#718ba2",
    "light": "#b8cbd0",
    "ivory": "#e3e7d2",
    "cyan": "#65c9c6",
    "cyan_light": "#c1f1dc",
    "coral": "#e47c68",
    "gold": "#e5b568",
    "violet": "#9d90cf",
    "rose": "#c96272",
}


def srgb_to_linear(value):
    value /= 255.0
    return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4


def material(name, hex_color):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*[srgb_to_linear(int(hex_color[i:i + 2], 16)) for i in (1, 3, 5)], 1.0)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    emission = nodes.new("ShaderNodeEmission")
    emission.inputs["Color"].default_value = mat.diffuse_color
    emission.inputs["Strength"].default_value = 1.0
    output = nodes.new("ShaderNodeOutputMaterial")
    mat.node_tree.links.new(emission.outputs["Emission"], output.inputs["Surface"])
    return mat


MATS = {name: material(name, value) for name, value in PALETTE.items()}


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for datablocks in (bpy.data.meshes, bpy.data.cameras, bpy.data.curves):
        for block in list(datablocks):
            if block.users == 0:
                datablocks.remove(block)


def point(x, y, z):
    # Pixel coordinates have their origin at the top left of the image.
    return (x - SIZE / 2.0, SIZE / 2.0 - y, z)


def polygon(name, points, shade, z):
    mesh = bpy.data.meshes.new(name + "Mesh")
    mesh.from_pydata([point(x, y, z) for x, y in points], [], [list(range(len(points)))])
    mesh.materials.append(MATS[shade])
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def block(name, x, y, w, h, shade, z):
    return polygon(name, [(x, y), (x + w, y), (x + w, y + h), (x, y + h)], shade, z)


def clear_sprite():
    for obj in list(bpy.context.scene.objects):
        if obj.name != "PixelCamera":
            bpy.data.objects.remove(obj, do_unlink=True)


def render(name):
    scene = bpy.context.scene
    scene.render.filepath = os.path.join(OUT_DIR, name + ".png")
    bpy.ops.render.render(write_still=True)


def build_camera():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = SIZE
    scene.render.resolution_y = SIZE
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.image_settings.compression = 18
    scene.render.film_transparent = True
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0
    scene.view_settings.gamma = 1
    scene.render.image_settings.color_mode = "RGBA"
    camera_data = bpy.data.cameras.new("PixelCamera")
    camera = bpy.data.objects.new("PixelCamera", camera_data)
    bpy.context.collection.objects.link(camera)
    camera.location = (0, 0, 256)
    camera.rotation_euler = (0, 0, 0)
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = SIZE
    scene.camera = camera
    scene.render.image_settings.color_mode = "RGBA"
    # A single center sample keeps every boundary binary and pixel crisp.
    scene.eevee.taa_render_samples = 1


def fighter():
    # Six matched hardpoints are part of the chassis; mounted module lights are
    # animated by Godot over these restrained cyan sockets.
    polygon("WingShadowTop", [(27, 49), (39, 16), (63, 21), (76, 47), (64, 54)], "outline", 1)
    polygon("WingShadowBottom", [(27, 79), (39, 112), (63, 107), (76, 81), (64, 74)], "outline", 1)
    polygon("WingTop", [(34, 48), (43, 24), (61, 27), (69, 48), (57, 53)], "steel", 2)
    polygon("WingBottom", [(34, 80), (43, 104), (61, 101), (69, 80), (57, 75)], "steel", 2)
    polygon("WingHighlightTop", [(41, 37), (46, 28), (57, 30), (62, 42)], "mid", 3)
    polygon("WingHighlightBottom", [(41, 91), (46, 100), (57, 98), (62, 86)], "mid", 3)

    polygon("TailTop", [(8, 48), (20, 42), (34, 47), (31, 54), (17, 55)], "outline", 4)
    polygon("TailBottom", [(8, 80), (20, 86), (34, 81), (31, 74), (17, 73)], "outline", 4)
    polygon("TailFillTop", [(12, 48), (21, 45), (29, 49), (20, 51)], "mid", 5)
    polygon("TailFillBottom", [(12, 80), (21, 83), (29, 79), (20, 77)], "mid", 5)

    body = [(12, 56), (21, 51), (42, 47), (73, 49), (100, 54), (117, 61), (122, 64), (117, 67), (100, 74), (73, 79), (42, 81), (21, 77), (12, 72)]
    polygon("FuselageOutline", body, "outline", 6)
    polygon("FuselagePlate", [(17, 57), (25, 54), (47, 51), (72, 53), (101, 58), (115, 63), (115, 65), (101, 70), (72, 75), (47, 77), (25, 74), (17, 71)], "light", 7)
    polygon("FuselageShadow", [(25, 66), (48, 64), (82, 63), (111, 64), (100, 70), (72, 75), (47, 77), (27, 73)], "mid", 8)
    polygon("NoseHighlight", [(100, 58), (115, 63), (119, 64), (115, 65), (100, 70), (108, 64)], "ivory", 9)
    polygon("CanopyOutline", [(63, 57), (79, 56), (93, 60), (101, 64), (93, 68), (79, 72), (63, 71), (57, 64)], "steel", 10)
    polygon("CanopyGlass", [(68, 59), (80, 59), (92, 62), (96, 64), (92, 66), (80, 69), (68, 69), (63, 64)], "cyan", 11)
    polygon("CanopyGlint", [(70, 60), (78, 60), (74, 63), (66, 63)], "cyan_light", 12)
    block("NoseSensor", 106, 63, 7, 2, "cyan_light", 12)

    # One quiet hue for all module housings prevents a rainbow-like chassis.
    for index, (x, y) in enumerate([(40, 39), (59, 36), (78, 42), (40, 89), (59, 92), (78, 86)]):
        block("HardpointOutline%02d" % index, x - 5, y - 4, 11, 9, "outline", 13)
        block("HardpointBody%02d" % index, x - 4, y - 3, 9, 7, "cyan", 14)
        block("HardpointLight%02d" % index, x - 1, y - 2, 3, 5, "cyan_light", 15)

    for x in (20, 24, 28):
        block("EngineDark%d" % x, x, 62, 5, 4, "outline", 16)
        block("EngineGlow%d" % x, x - 2, 63, 3, 2, "cyan", 17)


def scout():
    polygon("ScoutOutline", [(15, 64), (25, 54), (44, 50), (59, 55), (94, 59), (111, 64), (94, 69), (59, 73), (44, 78), (25, 74)], "outline", 1)
    polygon("ScoutBody", [(20, 64), (29, 57), (46, 54), (59, 59), (91, 61), (105, 64), (91, 67), (59, 69), (46, 74), (29, 71)], "coral", 2)
    polygon("ScoutShade", [(25, 65), (45, 64), (59, 65), (91, 66), (78, 69), (49, 70), (37, 72)], "rose", 3)
    polygon("ScoutGlass", [(46, 58), (59, 60), (70, 63), (59, 66), (46, 68), (40, 64)], "ivory", 4)
    block("ScoutEye", 28, 63, 7, 2, "cyan_light", 5)
    block("ScoutEngine", 96, 62, 9, 4, "gold", 6)


def armored():
    polygon("ArmorWingTop", [(35, 58), (45, 33), (81, 39), (92, 56), (73, 62)], "outline", 1)
    polygon("ArmorWingBottom", [(35, 70), (45, 95), (81, 89), (92, 72), (73, 66)], "outline", 1)
    polygon("ArmorWingInTop", [(42, 57), (51, 41), (77, 45), (83, 57), (70, 61)], "steel", 2)
    polygon("ArmorWingInBottom", [(42, 71), (51, 87), (77, 83), (83, 71), (70, 67)], "steel", 2)
    polygon("ArmorHull", [(17, 64), (29, 51), (49, 47), (81, 51), (105, 58), (116, 64), (105, 70), (81, 77), (49, 81), (29, 77)], "outline", 3)
    polygon("ArmorPlate", [(23, 64), (33, 55), (50, 52), (79, 55), (100, 60), (109, 64), (100, 68), (79, 73), (50, 76), (33, 73)], "mid", 4)
    polygon("ArmorLower", [(31, 65), (51, 64), (79, 65), (99, 67), (80, 72), (52, 75), (37, 71)], "steel", 5)
    block("ArmorShieldA", 52, 56, 9, 6, "light", 6)
    block("ArmorShieldB", 66, 56, 9, 6, "light", 6)
    block("ArmorEye", 27, 63, 10, 3, "gold", 7)
    block("ArmorReactor", 81, 62, 10, 5, "coral", 7)


def interceptor():
    polygon("InterceptorOutline", [(13, 64), (33, 57), (52, 45), (70, 54), (103, 60), (116, 64), (103, 68), (70, 74), (52, 83), (33, 71)], "outline", 1)
    polygon("InterceptorTop", [(21, 63), (38, 59), (55, 50), (67, 57), (97, 61), (108, 64), (82, 65), (52, 65), (33, 68)], "violet", 2)
    polygon("InterceptorBottom", [(21, 65), (38, 69), (55, 78), (67, 71), (97, 67), (108, 64), (82, 63), (52, 63), (33, 60)], "steel", 3)
    polygon("InterceptorCore", [(34, 62), (56, 59), (78, 62), (89, 64), (78, 66), (56, 69), (34, 66)], "light", 4)
    polygon("InterceptorGlass", [(29, 62), (44, 61), (52, 64), (44, 67), (29, 66)], "cyan", 5)
    block("InterceptorEngine", 98, 62, 8, 4, "cyan_light", 6)


def boss():
    polygon("BossWingTop", [(26, 59), (38, 26), (66, 34), (84, 52), (68, 61)], "outline", 1)
    polygon("BossWingBottom", [(26, 69), (38, 102), (66, 94), (84, 76), (68, 67)], "outline", 1)
    polygon("BossWingPlateTop", [(35, 58), (43, 35), (63, 40), (76, 54), (64, 60)], "steel", 2)
    polygon("BossWingPlateBottom", [(35, 70), (43, 93), (63, 88), (76, 74), (64, 68)], "steel", 2)
    polygon("BossHull", [(9, 64), (20, 53), (38, 49), (59, 52), (77, 57), (106, 59), (120, 64), (106, 69), (77, 71), (59, 76), (38, 79), (20, 75)], "outline", 3)
    polygon("BossArmor", [(15, 64), (25, 57), (40, 54), (59, 57), (77, 61), (106, 62), (114, 64), (106, 66), (77, 67), (59, 71), (40, 74), (25, 71)], "light", 4)
    polygon("BossShadow", [(24, 65), (42, 64), (61, 65), (97, 66), (76, 70), (55, 71), (40, 72)], "mid", 5)
    polygon("BossBridge", [(41, 59), (57, 57), (70, 60), (75, 64), (70, 68), (57, 71), (41, 69), (34, 64)], "steel", 6)
    polygon("BossCoreOutline", [(48, 60), (60, 59), (69, 62), (71, 64), (69, 66), (60, 69), (48, 68), (44, 64)], "rose", 7)
    polygon("BossCore", [(50, 62), (60, 61), (66, 63), (67, 64), (66, 65), (60, 67), (50, 66), (47, 64)], "coral", 8)
    block("BossEye", 21, 63, 8, 2, "gold", 9)
    block("BossEngineA", 103, 60, 8, 3, "cyan", 9)
    block("BossEngineB", 103, 65, 8, 3, "cyan", 9)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    clear_scene()
    build_camera()
    sprites = [("fighter", fighter), ("enemy_scout", scout), ("enemy_armored", armored), ("enemy_interceptor", interceptor), ("enemy_flagship", boss)]
    for name, build in sprites:
        clear_sprite()
        build()
        render(name)
        print("Rendered", os.path.join(OUT_DIR, name + ".png"))


main()
