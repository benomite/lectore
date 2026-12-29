"""Peint un modèle nu avec les aquarelles d'origine, projetées de face, de dos ou tout autour."""

import argparse
import io

import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

from glb import append_blob, read_accessor, read_glb, write_glb

FLOAT = 5126
UNSIGNED_INT = 5125
INK_RIM = 5
OPAQUE = 128
FRONT, BACK, RIGHT, LEFT = range(4)
NEVER = 2.0
PROFILE_SLANT = 1.6
SHADOW_THICKNESS = 0.035


def read_triangles(path):
    document, binary = read_glb(path)
    corners = []
    for mesh in document["meshes"]:
        for primitive in mesh["primitives"]:
            points = read_accessor(document, binary, primitive["attributes"]["POSITION"])
            order = read_accessor(document, binary, primitive["indices"]).ravel()
            corners.append(points[order].reshape(-1, 3, 3))
    return np.concatenate(corners).astype(float)


def without_painted_shadow(corners):
    _, shared = np.unique(corners.reshape(-1, 3).round(5), axis=0, return_inverse=True)
    shared = shared.reshape(-1, 3)
    links = coo_matrix((np.ones(shared.size), (shared.ravel(), np.roll(shared, 1, 1).ravel())))
    _, piece_of_point = connected_components(links, directed=False)
    piece = piece_of_point[shared[:, 0]]
    heights = corners[..., 1]
    lowest, highest = heights.min(), heights.max()
    kept = np.ones(len(corners), bool)
    for index in np.unique(piece):
        rises_to = (heights[piece == index].max() - lowest) / (highest - lowest)
        if rises_to < SHADOW_THICKNESS:
            kept[piece == index] = False
    return corners[kept]


def facing(corners):
    return np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])


def rounded_normals(corners):
    _, shared = np.unique(corners.reshape(-1, 3).round(5), axis=0, return_inverse=True)
    shared = shared.ravel()
    sums = np.zeros((shared.max() + 1, 3))
    np.add.at(sums, shared, facing(corners).repeat(3, axis=0))
    lengths = np.linalg.norm(sums, axis=1, keepdims=True)
    return (sums / np.maximum(lengths, 1e-12))[shared].reshape(-1, 3, 3)


def spread_paint_past_its_outline(painting):
    pixels = np.array(painting.convert("RGBA"))
    inside = ndimage.binary_erosion(pixels[..., 3] >= OPAQUE, iterations=INK_RIM)
    nearest = ndimage.distance_transform_edt(~inside, return_distances=False, return_indices=True)
    return Image.fromarray(pixels[nearest[0], nearest[1], :3])


def choose_views(corners, side_from):
    normals = facing(corners)
    height = corners[..., 1].mean(1)
    lowest, highest = corners[..., 1].min(), corners[..., 1].max()
    sideways = np.abs(normals[:, 0]) > PROFILE_SLANT * np.abs(normals[:, 2])
    sideways &= (height - lowest) / (highest - lowest) >= side_from
    front_or_back = np.where(normals[:, 2] < 0, BACK, FRONT)
    return np.where(sideways, np.where(normals[:, 0] > 0, RIGHT, LEFT), front_or_back)


def project(corners, pages, side_from):
    lowest, highest = corners.reshape(-1, 3).min(0), corners.reshape(-1, 3).max(0)
    x, y, z = ((corners - lowest) / (highest - lowest)).transpose(2, 0, 1)
    side_faces_right = pages["side"] != pages["front"]
    views = {
        FRONT: (x, pages["front"]),
        BACK: (1 - x, pages["back"]),
        RIGHT: (z if side_faces_right else 1 - z, pages["side"]),
        LEFT: (z, pages["side"]),
    }
    choice = choose_views(corners, side_from)
    uv = np.zeros(corners.shape[:2] + (2,))
    uv[..., 1] = 1 - y
    page_count = max(pages.values()) + 1
    for view, (across, page) in views.items():
        shown = choice == view
        uv[shown, :, 0] = (0.001 + across[shown] * 0.998 + page) / page_count
    return uv


def turned(corners, degrees):
    angle = np.radians(degrees)
    turn = np.array([[np.cos(angle), 0, np.sin(angle)], [0, 1, 0], [-np.sin(angle), 0, np.cos(angle)]])
    return corners @ turn.T


def project_one_side_on_both(corners, degrees):
    seen, mirrored = turned(corners, degrees), turned(corners * [-1, 1, 1], degrees)
    lowest, highest = seen.reshape(-1, 3).min(0), seen.reshape(-1, 3).max(0)
    better_seen = (facing(seen)[:, 2] >= -facing(mirrored)[:, 2])[:, None, None]
    across, up, _ = ((np.where(better_seen, seen, mirrored) - lowest) / (highest - lowest)).transpose(2, 0, 1)
    return np.stack([0.001 + across.clip(0, 1) * 0.998, 1 - up], axis=-1)


def atlas(paintings, height):
    pages = [spread_paint_past_its_outline(painting) for painting in paintings]
    width = max(round(page.width * height / page.height) for page in pages)
    sheet = Image.new("RGB", (width * len(pages), height))
    for index, page in enumerate(pages):
        sheet.paste(page.resize((width, height), Image.LANCZOS), (index * width, 0))
    return sheet


def write_painted_model(path, name, corners, normals, uv, sheet):
    vertices = np.concatenate([corners.reshape(-1, 3), normals.reshape(-1, 3), uv.reshape(-1, 2)], 1).astype(np.float32)
    vertices, order = np.unique(vertices.round(5), axis=0, return_inverse=True)
    encoded = io.BytesIO()
    sheet.save(encoded, "JPEG", quality=92)
    chunks = [vertices[:, :3], vertices[:, 3:6], vertices[:, 6:], order.ravel().astype(np.uint32)]
    blobs = [np.ascontiguousarray(chunk).tobytes() for chunk in chunks] + [encoded.getvalue()]
    count = len(vertices)
    document = {
        "asset": {"version": "2.0"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"mesh": 0, "name": name}],
        "meshes": [{"name": name, "primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "indices": 3, "material": 0}]}],
        "materials": [{"name": name, "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0}}],
        "textures": [{"source": 0}],
        "images": [{"bufferView": 4, "mimeType": "image/jpeg"}],
        "accessors": [
            {"bufferView": 0, "componentType": FLOAT, "count": count, "type": "VEC3", "min": vertices[:, :3].min(0).tolist(), "max": vertices[:, :3].max(0).tolist()},
            {"bufferView": 1, "componentType": FLOAT, "count": count, "type": "VEC3"},
            {"bufferView": 2, "componentType": FLOAT, "count": count, "type": "VEC2"},
            {"bufferView": 3, "componentType": UNSIGNED_INT, "count": len(chunks[3]), "type": "SCALAR"},
        ],
        "bufferViews": [],
    }
    binary = b""
    for blob in blobs:
        _, binary = append_blob(document, binary, blob)
    write_glb(path, document, binary)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bare_model")
    parser.add_argument("painted_model")
    parser.add_argument("name")
    parser.add_argument("front")
    parser.add_argument("--back", help="la peinture de dos ; sans elle, celle de face sert aussi derrière")
    parser.add_argument("--side", help="la peinture de profil, tournée vers la droite")
    parser.add_argument("--side-from", type=float, default=0.0, help="hauteur (0 à 1) sous laquelle le profil ne sert pas")
    parser.add_argument("--all-around", action="store_true", help="pose la peinture de face sur les quatre côtés")
    parser.add_argument("--painted-turned", type=float, default=0.0, help="de combien de degrés tourner le modèle pour qu'il se présente comme sur la peinture")
    parser.add_argument("--same-on-both-sides", action="store_true", help="un animal vu de profil : le flanc peint sert aussi à l'autre flanc")
    parser.add_argument("--texture-height", type=int, default=1024)
    options = parser.parse_args()
    paintings, pages = [options.front], {"front": 0, "back": 0, "side": 0}
    for view in ("back", "side"):
        if getattr(options, view):
            pages[view] = len(paintings)
            paintings.append(getattr(options, view))
    side_from = options.side_from if options.side or options.all_around else NEVER
    corners = without_painted_shadow(read_triangles(options.bare_model))
    if options.same_on_both_sides:
        uv = project_one_side_on_both(corners, options.painted_turned)
    else:
        uv = project(turned(corners, options.painted_turned), pages, side_from)
    sheet = atlas([Image.open(path) for path in paintings], options.texture_height)
    write_painted_model(options.painted_model, options.name, corners, rounded_normals(corners), uv, sheet)


if __name__ == "__main__":
    main()
