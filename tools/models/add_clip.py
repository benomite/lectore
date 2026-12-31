"""Ajoute un mouvement à un personnage déjà réuni par pack_model.py."""

import argparse

from glb import read_glb, write_glb
from pack_model import carry_clip


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("packed_model")
    parser.add_argument("clip", help="nom=fichier.glb")
    options = parser.parse_args()
    packed, binary = read_glb(options.packed_model)
    name, path = options.clip.split("=", 1)
    write_glb(options.packed_model, packed, carry_clip(name, path, packed, binary))


if __name__ == "__main__":
    main()
