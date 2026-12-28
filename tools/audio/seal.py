#!/usr/bin/env python3
"""Prepare and encrypt the recordings that may only be played inside the app.

Reads adhan.opus, adhan-fajr.opus, iqama.opus and tasbih.opus from a folder
outside the repository (enhance.py's output when it exists, else the originals),
cleans and levels them, and writes android/app/src/main/assets/sealed/*.bin,
with the key in android/private.properties. Git ignores both outputs. The plain
sound is never written inside the repository. See
docs/adhan-recording-license.md.

This keeps the sound from being picked out of the APK by unzipping it. It does
not stop someone who takes the app apart to find the key.

Usage: python3 tools/audio/seal.py [folder of recordings]
"""
import pathlib
import re
import secrets
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
PROPERTIES = ROOT / "android/private.properties"
SEALED = ROOT / "android/app/src/main/assets/sealed"
RECORDINGS = {"adhan.opus": "adhan.bin", "adhan-fajr.opus": "adhan_fajr.bin",
              "iqama.opus": "iqama.bin"}
PRIVATE = pathlib.Path("~/Documents/wanas-private-audio").expanduser()
# tasbih.opus says the phrases of the floating reminder with a pause between
# them. For each spoken part, in order, this is its place (from 1) in
# kPopupPhrases (lib/data/dhikr_popup.dart), or 0 to leave the part out; set by
# the owner listening to the parts.
TASBIH_ORDER: tuple[int, ...] = (1, 2, 4, 3, 6, 5)
# Each phrase is raised towards this loudness (LUFS): they are short, and heard
# on the notification volume. The limiter takes about 1 dB of it back.
TASBIH_LOUDNESS = -10.0


def key() -> str:
    """The key of this machine's builds, made on first use."""
    if PROPERTIES.exists():
        for line in PROPERTIES.read_text().splitlines():
            if line.startswith("audioKey="):
                return line.split("=", 1)[1].strip()
    value = secrets.token_hex(32)
    PROPERTIES.write_text(f"audioKey={value}\n")
    PROPERTIES.chmod(0o600)
    return value


def clean(recording: pathlib.Path, out: pathlib.Path) -> None:
    """Silence the pauses, trim the ends and raise the voice.

    The voice notes carry short ticks in every pause, which raising the level
    would make loud. Only the inside of a pause is muted, never the words.
    """
    heard = subprocess.run(
        ["ffmpeg", "-hide_banner", "-nostats", "-i", str(recording), "-af",
         "silencedetect=noise=-30dB:d=0.6", "-f", "null", "-"],
        capture_output=True, text=True, check=True).stderr
    starts = [float(v) for v in re.findall(r"silence_start: ([\d.]+)", heard)]
    ends = [float(v) for v in re.findall(r"silence_end: ([\d.]+)", heard)]
    # The margin keeps the tail of each phrase and the breath before the next.
    pauses = "+".join(f"between(t,{a + 0.25:.2f},{b - 0.15:.2f})"
                      for a, b in zip(starts, ends) if b - a > 0.6)
    trim = "silenceremove=start_periods=1:start_threshold=-40dB:start_silence=0.2"
    chain = [f"volume='if({pauses},0,1)':eval=frame"] if pauses else []
    chain += [trim, "areverse", trim, "areverse", f"volume={gain(recording):.1f}dB",
              "alimiter=limit=0.80:attack=5:release=80:level=false"]
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-i", str(recording), "-af", ",".join(chain),
         "-ac", "1", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "4", str(out)],
        check=True)


def loudness(recording: pathlib.Path, chain: str = "") -> float:
    """In LUFS, after the filters of [chain] (which ends with a comma)."""
    heard = subprocess.run(
        ["ffmpeg", "-hide_banner", "-nostats", "-i", str(recording), "-af",
         chain + "ebur128=framelog=quiet", "-f", "null", "-"],
        capture_output=True, text=True, check=True).stderr
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", heard)[-1])


def gain(recording: pathlib.Path) -> float:
    """How far below -14 LUFS the recording is; enhance.py's are already there."""
    return max(0.0, -14.0 - loudness(recording))


def spoken(recording: pathlib.Path) -> list[tuple[float, float]]:
    """The parts of [recording] that have a voice, between its pauses."""
    heard = subprocess.run(
        ["ffmpeg", "-hide_banner", "-nostats", "-i", str(recording), "-af",
         "silencedetect=noise=-30dB:d=0.35", "-f", "null", "-"],
        capture_output=True, text=True, check=True).stderr
    starts = [float(v) for v in re.findall(r"silence_end: ([\d.]+)", heard)]
    ends = [float(v) for v in re.findall(r"silence_start: ([\d.]+)", heard)]
    # A click between two pauses is not a phrase.
    return [(a, b) for a in starts
            for b in [min((e for e in ends if e > a), default=None)]
            if b is not None and b - a >= 0.5]


def cut(recording: pathlib.Path, part: tuple[float, float], out: pathlib.Path) -> None:
    """One phrase on its own, evened and raised to [TASBIH_LOUDNESS]."""
    start, end = max(part[0] - 0.1, 0), part[1] + 0.2
    chain = (f"atrim={start:.2f}:{end:.2f},asetpts=PTS-STARTPTS,"
             "afade=t=in:d=0.03,areverse,afade=t=in:d=0.08,areverse,"
             "acompressor=threshold=0.125:ratio=3:attack=5:release=120,")
    raise_by = TASBIH_LOUDNESS - loudness(recording, chain)
    chain += f"volume={raise_by:.1f}dB,alimiter=limit=0.84:attack=5:release=50:level=false"
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-i", str(recording), "-af", chain,
         "-ac", "1", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "4", str(out)],
        check=True)


def seal(sound: pathlib.Path, name: str, value: str) -> None:
    iv = secrets.token_bytes(16)
    sealed = subprocess.run(
        ["openssl", "enc", "-aes-256-ctr", "-K", value, "-iv", iv.hex()],
        input=sound.read_bytes(), capture_output=True, check=True).stdout
    (SEALED / name).write_bytes(iv + sealed)
    print(f"{name}: {len(sealed)} bytes")


def main() -> None:
    default = PRIVATE / "enhanced" if (PRIVATE / "enhanced").is_dir() else PRIVATE / "originals"
    source = pathlib.Path(sys.argv[1]).expanduser() if len(sys.argv) > 1 else default
    SEALED.mkdir(parents=True, exist_ok=True)
    value = key()
    with tempfile.TemporaryDirectory() as scratch:
        ready = pathlib.Path(scratch) / "ready.ogg"
        for name, out in RECORDINGS.items():
            clean(source / name, ready)
            seal(ready, out, value)
        for old in SEALED.glob("tasbih_*.bin"):
            old.unlink()
        if not TASBIH_ORDER:
            print("tasbih: TASBIH_ORDER is not set, left out")
            return
        tasbih = source / "tasbih.opus"
        parts = spoken(tasbih)
        if len(parts) != len(TASBIH_ORDER):
            sys.exit(f"tasbih: {len(parts)} spoken parts, {len(TASBIH_ORDER)} in TASBIH_ORDER")
        for part, place in zip(parts, TASBIH_ORDER):
            if place:
                cut(tasbih, part, ready)
                seal(ready, f"tasbih_{place}.bin", value)


if __name__ == "__main__":
    main()
