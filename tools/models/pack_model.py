"""Allège la peinture d'un modèle et réunit ses mouvements dans un seul fichier."""

import argparse
import copy
import io

import numpy as np
from PIL import Image

from glb import append_blob, read_accessor, read_glb, write_glb

VERTICES_AND_INDICES = ("POSITION", "NORMAL", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0")


def painting_of(document, binary):
    view = document["bufferViews"][document["images"][0]["bufferView"]]
    start = view.get("byteOffset", 0)
    return Image.open(io.BytesIO(binary[start : start + view["byteLength"]])).convert("RGB")


def carry_accessor(source, source_binary, index, packed, binary):
    accessor = copy.deepcopy(source["accessors"][index])
    rows = np.ascontiguousarray(read_accessor(source, source_binary, index))
    accessor["bufferView"], binary = append_blob(packed, binary, rows.tobytes())
    accessor.pop("byteOffset", None)
    packed["accessors"].append(accessor)
    return len(packed["accessors"]) - 1, binary


def carry_mesh(source, source_binary, packed, binary):
    for mesh in packed["meshes"]:
        for primitive in mesh["primitives"]:
            kept = {}
            for name in VERTICES_AND_INDICES:
                if name in primitive["attributes"]:
                    kept[name], binary = carry_accessor(source, source_binary, primitive["attributes"][name], packed, binary)
            primitive["attributes"] = kept
            primitive["indices"], binary = carry_accessor(source, source_binary, primitive["indices"], packed, binary)
    for skin in packed.get("skins", []):
        skin["inverseBindMatrices"], binary = carry_accessor(source, source_binary, skin["inverseBindMatrices"], packed, binary)
    return binary


def carry_clip(name, path, packed, binary):
    source, source_binary = read_glb(path)
    nodes = {node["name"]: index for index, node in enumerate(packed["nodes"])}
    clip = copy.deepcopy(source["animations"][0])
    clip["name"] = f"{name}-loop"
    carried = {}
    for sampler in clip["samplers"]:
        for end in ("input", "output"):
            if sampler[end] not in carried:
                carried[sampler[end]], binary = carry_accessor(source, source_binary, sampler[end], packed, binary)
            sampler[end] = carried[sampler[end]]
    for channel in clip["channels"]:
        channel["target"]["node"] = nodes[source["nodes"][channel["target"]["node"]]["name"]]
    packed["animations"].append(clip)
    return binary


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("model")
    parser.add_argument("packed_model")
    parser.add_argument("clips", nargs="*", help="nom=fichier.glb, un par mouvement")
    parser.add_argument("--texture-size", type=int, default=1024)
    options = parser.parse_args()
    source, source_binary = read_glb(options.model)
    packed = copy.deepcopy(source)
    packed.update(accessors=[], bufferViews=[], animations=[])
    binary = carry_mesh(source, source_binary, packed, b"")
    painting = io.BytesIO()
    painting_of(source, source_binary).resize((options.texture_size,) * 2, Image.LANCZOS).save(painting, "JPEG", quality=92)
    view, binary = append_blob(packed, binary, painting.getvalue())
    packed["images"] = [{"bufferView": view, "mimeType": "image/jpeg"}]
    for clip in options.clips:
        name, path = clip.split("=", 1)
        binary = carry_clip(name, path, packed, binary)
    if not packed["animations"]:
        del packed["animations"]
    write_glb(options.packed_model, packed, binary)


if __name__ == "__main__":
    main()
