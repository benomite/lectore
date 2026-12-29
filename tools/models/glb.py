"""Lire et écrire des fichiers GLB."""

import json
import struct

import numpy as np

COMPONENTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
DTYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}


def read_glb(path):
    with open(path, "rb") as file:
        raw = file.read()
    json_length = struct.unpack_from("<I", raw, 12)[0]
    return json.loads(raw[20 : 20 + json_length]), raw[28 + json_length :]


def read_accessor(document, binary, index):
    accessor = document["accessors"][index]
    view = document["bufferViews"][accessor["bufferView"]]
    dtype = np.dtype(DTYPES[accessor["componentType"]])
    width = COMPONENTS[accessor["type"]]
    start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
    stride = view.get("byteStride", dtype.itemsize * width)
    rows = [np.frombuffer(binary, dtype, width, start + i * stride) for i in range(accessor["count"])]
    return np.array(rows)


def append_blob(document, binary, blob):
    document["bufferViews"].append({"buffer": 0, "byteOffset": len(binary), "byteLength": len(blob)})
    return len(document["bufferViews"]) - 1, binary + blob + b"\0" * (-len(blob) % 4)


def write_glb(path, document, binary):
    binary += b"\0" * (-len(binary) % 4)
    document["buffers"] = [{"byteLength": len(binary)}]
    header = json.dumps(document).encode()
    header += b" " * (-len(header) % 4)
    with open(path, "wb") as file:
        file.write(struct.pack("<III", 0x46546C67, 2, 28 + len(header) + len(binary)))
        file.write(struct.pack("<II", len(header), 0x4E4F534A) + header)
        file.write(struct.pack("<II", len(binary), 0x004E4942) + binary)
