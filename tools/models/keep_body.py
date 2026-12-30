"""Retire d'un modèle les morceaux qui flottent : ne garde que son plus grand volume d'un seul tenant."""

import argparse

import numpy as np

from glb import append_blob, read_accessor, read_glb, write_glb

UNSIGNED_INT = 5125
SAME_SPOT_DECIMALS = 4


def pieces_of(positions, triangles):
    _, welded = np.unique(positions.round(SAME_SPOT_DECIMALS), axis=0, return_inverse=True)
    corners = welded.ravel()[triangles]
    piece = np.arange(corners.max() + 1)
    while True:
        smallest = piece[corners].min(axis=1)
        joined = piece.copy()
        for side in range(3):
            np.minimum.at(joined, corners[:, side], smallest)
        if np.array_equal(joined, piece):
            return piece[corners[:, 0]]
        piece = joined


def largest_piece(positions, triangles):
    pieces = pieces_of(positions, triangles)
    return triangles[pieces == np.bincount(pieces).argmax()]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source")
    parser.add_argument("target")
    paths = parser.parse_args()
    document, binary = read_glb(paths.source)
    primitive = document["meshes"][0]["primitives"][0]
    positions = read_accessor(document, binary, primitive["attributes"]["POSITION"])
    triangles = read_accessor(document, binary, primitive["indices"]).reshape(-1, 3).astype(int)
    kept = largest_piece(positions, triangles)
    used, renumbered = np.unique(kept, return_inverse=True)
    for name, accessor in primitive["attributes"].items():
        binary = replace_rows(document, binary, accessor, read_accessor(document, binary, accessor)[used])
    binary = replace_rows(document, binary, primitive["indices"], renumbered.reshape(-1, 1).astype(np.uint32), UNSIGNED_INT)
    write_glb(paths.target, document, binary)


def replace_rows(document, binary, index, rows, component=None):
    view, binary = append_blob(document, binary, rows.tobytes())
    accessor = document["accessors"][index]
    accessor.update(bufferView=view, byteOffset=0, count=len(rows))
    if component is not None:
        accessor["componentType"] = component
    if "min" in accessor:
        accessor.update(min=rows.min(axis=0).tolist(), max=rows.max(axis=0).tolist())
    return binary


if __name__ == "__main__":
    main()
