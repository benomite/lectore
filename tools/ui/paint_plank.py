from pathlib import Path

import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parents[2] / "assets/art"
ONE_PLANK = (600, 0, 680, 1024)
LENGTH_AND_HEIGHT = (1024, 128)
DARK_GRAIN = np.array([122, 74, 44])
HONEY = np.array([226, 168, 112])


def paint_plank() -> Image.Image:
    grain = Image.open(ART / "faces/wall_wood_v1.png").convert("L").crop(ONE_PLANK)
    lying = grain.rotate(90, expand=True).resize(LENGTH_AND_HEIGHT, Image.LANCZOS)
    light = np.asarray(lying, dtype=float)
    low, high = np.percentile(light, [1, 97])
    share = np.clip((light - low) / (high - low), 0, 1)[..., None]
    return Image.fromarray((DARK_GRAIN + (HONEY - DARK_GRAIN) * share).astype("uint8"))


if __name__ == "__main__":
    paint_plank().save(ART / "ui/planche_v1.png")
