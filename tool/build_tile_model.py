#  build_tile_model.py
#  Stack & Match
#
#  Created by Sooyo on 2026/12/08.
#  Copyright (c) 2026 Yi Tech Studio. All rights reserved.

"""Author one continuous beveled ceramic mesh in Blender and export its GLB."""

import math
from pathlib import Path

import bpy

WIDTH = 0.94
HEIGHT = 0.24
CORNER = 0.105
BEVEL = 0.046
CORNER_SEGMENTS = 8
BEVEL_SEGMENTS = 5


def build_tile():
    vertices = []
    normals = []
    faces = []
    half_width = WIDTH / 2
    center = half_width - CORNER
    corners = [(center, center), (-center, center), (-center, -center), (center, -center)]
    ring_size = len(corners) * (CORNER_SEGMENTS + 1)

    # The central side wall and both bevels share vertices and smooth normals.
    for z_center, start in [(BEVEL, -math.pi / 2), (HEIGHT - BEVEL, 0)]:
        for step in range(BEVEL_SEGMENTS + 1):
            angle = start + step * math.pi / (2 * BEVEL_SEGMENTS)
            outward = math.cos(angle)
            upward = math.sin(angle)
            radius = CORNER - BEVEL * (1 - outward)
            z = z_center + BEVEL * upward
            for corner, (x, y) in enumerate(corners):
                for segment in range(CORNER_SEGMENTS + 1):
                    theta = (corner + segment / CORNER_SEGMENTS) * math.pi / 2
                    nx, ny = math.cos(theta), math.sin(theta)
                    vertices.append((x + radius * nx, y + radius * ny, z))
                    normals.append((outward * nx, outward * ny, upward))

    final_ring = len(vertices) - ring_size
    for ring in range(0, final_ring, ring_size):
        for i in range(ring_size):
            j = (i + 1) % ring_size
            faces.append((ring + i, ring + j, ring + j + ring_size, ring + i + ring_size))
    faces.append(tuple(reversed(range(ring_size))))
    faces.append(tuple(range(final_ring, len(vertices))))

    mesh = bpy.data.meshes.new("Ceramic tile")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    mesh.normals_split_custom_set_from_vertices(normals)
    uv = mesh.uv_layers.new(name="Face UV")
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    for loop in mesh.loops:
        x, y, _ = vertices[loop.vertex_index]
        uv.data[loop.index].uv = (0.5 + x / WIDTH, 0.5 + y / WIDTH)

    material = bpy.data.materials.new("Ivory ceramic")
    material.diffuse_color = (0.928, 0.864, 0.760, 1.0)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = material.diffuse_color
    shader.inputs["Roughness"].default_value = 0.43
    mesh.materials.append(material)

    obj = bpy.data.objects.new("Ceramic Tile", mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)


def main():
    output = Path(__file__).resolve().parents[1] / "assets" / "models"
    output.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build_tile()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(output / "ceramic_tile.blend"))
    bpy.ops.export_scene.gltf(
        filepath=str(output / "ceramic_tile.glb"),
        export_format="GLB",
        export_yup=True,
        use_selection=True,
    )


if __name__ == "__main__":
    main()
