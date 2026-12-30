"""Rebouche un modèle troué : pose des panneaux peints juste derrière ses murs et retire sa dalle de sol."""

import argparse
import json

import numpy as np

from glb import append_blob, read_accessor, read_glb, write_glb

FLOAT = 5126
UNSIGNED_INT = 5125


def across_and_up(corners):
    widths = np.ptp(corners[:, [0, 2]], axis=0)
    across = corners[:, 0] if widths[0] >= widths[1] else corners[:, 2]
    return np.stack([across, corners[:, 1]], axis=1)


def painted_corners(corners, patch):
    left, top, right, bottom = patch
    flat = across_and_up(corners)
    share = (flat - flat.min(axis=0)) / np.ptp(flat, axis=0)
    return np.stack([left + share[:, 0] * (right - left), bottom - share[:, 1] * (bottom - top)], axis=1)


def turned_outwards(corners):
    normal = np.cross(corners[1] - corners[0], corners[2] - corners[0])
    outwards = corners.mean(axis=0) * (1, 0, 1)
    if normal @ outwards < 0:
        return corners[::-1], -normal / np.linalg.norm(normal)
    return corners, normal / np.linalg.norm(normal)


def lining_of(panels):
    positions, normals, paintings, triangles = [], [], [], []
    for panel in panels:
        corners, normal = turned_outwards(np.array(panel["corners"], dtype=float))
        first = len(positions)
        positions.extend(corners)
        normals.extend([normal] * len(corners))
        paintings.extend(painted_corners(corners, panel["painting"]))
        triangles.extend([first, first + i, first + i + 1] for i in range(1, len(corners) - 1))
    return positions, normals, paintings, triangles


def add_accessor(document, binary, rows, kind, component, dtype):
    rows = np.asarray(rows, dtype=dtype)
    view, binary = append_blob(document, binary, rows.tobytes())
    accessor = {"bufferView": view, "componentType": component, "count": len(rows), "type": kind}
    if kind == "VEC3":
        accessor.update(min=rows.min(axis=0).tolist(), max=rows.max(axis=0).tolist())
    document["accessors"].append(accessor)
    return len(document["accessors"]) - 1, binary


def add_lining(document, binary, panels):
    positions, normals, paintings, triangles = lining_of(panels)
    attributes = {}
    for name, rows, kind in (("POSITION", positions, "VEC3"), ("NORMAL", normals, "VEC3"), ("TEXCOORD_0", paintings, "VEC2")):
        attributes[name], binary = add_accessor(document, binary, rows, kind, FLOAT, np.float32)
    indices, binary = add_accessor(document, binary, np.ravel(triangles), "SCALAR", UNSIGNED_INT, np.uint32)
    primitives = document["meshes"][0]["primitives"]
    primitives.append({"attributes": attributes, "indices": indices, "material": primitives[0]["material"]})
    return binary


def remove_slab(document, binary, top):
    walls = document["meshes"][0]["primitives"][0]
    heights = read_accessor(document, binary, walls["attributes"]["POSITION"])[:, 1]
    triangles = read_accessor(document, binary, walls["indices"]).reshape(-1, 3)
    kept = triangles[(heights[triangles] > top).any(axis=1)]
    walls["indices"], binary = add_accessor(document, binary, np.ravel(kept), "SCALAR", UNSIGNED_INT, np.uint32)
    return binary


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("model")
    parser.add_argument("lining", help="fichier de tools/models/linings/")
    parser.add_argument("lined_model")
    options = parser.parse_args()
    with open(options.lining, encoding="utf-8") as file:
        lining = json.load(file)
    document, binary = read_glb(options.model)
    if "slab_top" in lining:
        binary = remove_slab(document, binary, lining["slab_top"])
    binary = add_lining(document, binary, lining["panels"])
    write_glb(options.lined_model, document, binary)


if __name__ == "__main__":
    main()
