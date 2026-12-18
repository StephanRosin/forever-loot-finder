"""Convert a matching first/last-frame MiniMax clip to a 4 s portrait sheet.

Requires FFmpeg and NumPy. See Layouts.lua for the texture coordinates.
"""

import argparse
from pathlib import Path
import subprocess

import numpy as np


FRAMES = 60
FPS = 15
WIDTH, HEIGHT = 480, 720
TILE_WIDTH, TILE_HEIGHT = 200, 300
COLUMNS, ROWS = 10, 6


def ffmpeg(*args, data=None):
    return subprocess.check_output(
        ["ffmpeg", "-v", "error", "-y", "-threads", "2", *args], input=data
    )


def read_clip(path):
    # Center-crop to the portrait ratio before scaling. A 480x704 clip
    # loses only six pixels on either side and one row at each end.
    crop = "crop=4*floor(min(iw/4\\,ih/6)):6*floor(min(iw/4\\,ih/6))"
    video = ffmpeg(
        "-i", path, "-vf", f"{crop},scale={WIDTH}:{HEIGHT}:flags=lanczos",
        "-pix_fmt", "rgb24", "-f", "rawvideo", "-",
    )
    return np.frombuffer(video, np.uint8).reshape(-1, HEIGHT, WIDTH, 3)


def loop(video, end):
    # Trim the held pose and resample the moving part. Ease the last few
    # frames back to the original lighting without duplicating frame zero.
    if not 1 < end < len(video):
        raise ValueError(f"Invalid end frame {end} for {len(video)} frames")
    result = np.empty((FRAMES, HEIGHT, WIDTH, 3), np.uint8)
    for i in range(FRAMES):
        position = i * end / FRAMES
        left = int(position)
        fraction = position - left
        frame = video[left] * (1 - fraction) + video[left + 1] * fraction
        if i >= FRAMES - 10:
            t = 1 - (FRAMES - i) / 10
            weight = t * t * (3 - 2 * t)
            frame = frame * (1 - weight) + video[0] * weight
        result[i] = np.rint(frame)
    return result.tobytes()


def pack(path, sheet, preview, end):
    frames = loop(read_clip(path), end)
    source = ["-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{WIDTH}x{HEIGHT}",
              "-r", str(FPS), "-i", "pipe:0"]
    filters = (f"scale={TILE_WIDTH}:{TILE_HEIGHT}:flags=lanczos,"
               f"tile={COLUMNS}x{ROWS}:padding=4:margin=2,pad=2048:2048:0:0:black")
    ffmpeg(*source, "-vf", filters, "-frames:v", "1", "-pix_fmt", "rgb24", sheet, data=frames)
    if preview:
        ffmpeg(*source, "-an", "-c:v", "libx264", "-threads", "3", "-crf", "15",
               "-pix_fmt", "yuv420p", "-movflags", "+faststart", preview, data=frames)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("video", type=Path)
    parser.add_argument("sheet", type=Path)
    parser.add_argument("--preview", type=Path)
    parser.add_argument("--end", type=int, default=84, help="end of the moving portion in source frames")
    options = parser.parse_args()
    pack(options.video, options.sheet, options.preview, options.end)
