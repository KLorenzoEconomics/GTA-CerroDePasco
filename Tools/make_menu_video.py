"""Convierte assets/ui/menu/menu_bg.mp4 a menu_bg.ogv (Theora) con bucle sin corte visible.

El video original no cierra solo (el primer y el último fotograma son distintos): se toman los últimos
--loop-seconds y se mezclan (fundido) con los primeros, así al volver a empezar no hay salto.
Baja a 1280x720 y 30 fps para que una GPU integrada lo decodifique sin sufrir. Sin audio (la música va aparte).

    python Tools/make_menu_video.py [--src ...] [--dst ...] [--fps 30] [--quality 7] [--loop-seconds 1.5]

Necesita ffmpeg con libtheora (winget install Gyan.FFmpeg) y opencv-python.
"""
import argparse, glob, os, shutil, subprocess, sys
import cv2
import numpy as np


def find_ffmpeg(arg):
    for c in (arg, os.environ.get("FFMPEG"), shutil.which("ffmpeg")):
        if c and os.path.exists(c) or (c and shutil.which(c)):
            return c
    pattern = os.path.expandvars(r"%LOCALAPPDATA%\Microsoft\WinGet\Packages\Gyan.FFmpeg*\*\bin\ffmpeg.exe")
    hits = glob.glob(pattern)
    if hits:
        return hits[0]
    sys.exit("No encuentro ffmpeg (winget install Gyan.FFmpeg o --ffmpeg ruta)")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--src", default="assets/ui/menu/menu_bg.mp4")
    p.add_argument("--dst", default="assets/ui/menu/menu_bg.ogv")
    p.add_argument("--fps", type=float, default=30)
    p.add_argument("--quality", type=int, default=7)
    p.add_argument("--loop-seconds", type=float, default=1.5)
    p.add_argument("--width", type=int, default=1280)
    p.add_argument("--height", type=int, default=720)
    p.add_argument("--ffmpeg")
    a = p.parse_args()

    cap = cv2.VideoCapture(a.src)
    src_fps = cap.get(cv2.CAP_PROP_FPS)
    step = max(1, round(src_fps / a.fps))
    frames = []
    i = 0
    while True:
        ok, f = cap.read()
        if not ok:
            break
        if i % step == 0:
            frames.append(cv2.resize(f, (a.width, a.height), interpolation=cv2.INTER_AREA))
        i += 1
    out_fps = src_fps / step
    t = int(a.loop_seconds * out_fps)
    n = len(frames)
    length = n - t
    print(f"{n} fotogramas a {out_fps:g} fps -> bucle de {length} ({length / out_fps:.1f} s), fundido de {t}")

    ff = find_ffmpeg(a.ffmpeg)
    cmd = [ff, "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "bgr24", "-s", f"{a.width}x{a.height}",
           "-r", f"{out_fps:g}", "-i", "-", "-an", "-c:v", "libtheora", "-q:v", str(a.quality), "-pix_fmt", "yuv420p", a.dst]
    proc = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    for j in range(length):
        if j < t:  # arranque: viene de la cola del original y se funde hacia el principio
            w = j / t
            f = cv2.addWeighted(frames[length + j], 1.0 - w, frames[j], w, 0)
        else:
            f = frames[j]
        proc.stdin.write(np.ascontiguousarray(f).tobytes())
    proc.stdin.close()
    if proc.wait() != 0:
        sys.exit("ffmpeg falló")
    print(a.dst, os.path.getsize(a.dst) // 1024, "KB")


if __name__ == "__main__":
    main()
