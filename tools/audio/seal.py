#!/usr/bin/env python3
"""Prepare and encrypt the recordings that may only be played inside the app.

Reads adhan.opus and adhan-fajr.opus from a folder outside the repository,
cleans and levels them, and writes android/app/src/main/assets/sealed/*.bin,
with the key in android/private.properties. Git ignores both outputs. The plain
sound is never written inside the repository. See
docs/adhan-recording-license.md.

This keeps the sound from being picked out of the APK by unzipping it. It does
not stop someone who takes the app apart to find the key.

Usage: python3 tools/audio/seal.py [folder of the original recordings]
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
RECORDINGS = {"adhan.opus": "adhan.bin", "adhan-fajr.opus": "adhan_fajr.bin"}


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
    chain += [trim, "areverse", trim, "areverse", "volume=8dB",
              "alimiter=limit=0.80:attack=5:release=80:level=false"]
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-i", str(recording), "-af", ",".join(chain),
         "-ac", "1", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "4", str(out)],
        check=True)


def main() -> None:
    source = pathlib.Path(sys.argv[1] if len(sys.argv) > 1
                          else "~/Documents/wanas-private-audio/originals").expanduser()
    SEALED.mkdir(parents=True, exist_ok=True)
    value = key()
    with tempfile.TemporaryDirectory() as scratch:
        for name, out in RECORDINGS.items():
            ready = pathlib.Path(scratch) / "ready.ogg"
            clean(source / name, ready)
            iv = secrets.token_bytes(16)
            sealed = subprocess.run(
                ["openssl", "enc", "-aes-256-ctr", "-K", value, "-iv", iv.hex()],
                input=ready.read_bytes(), capture_output=True, check=True).stdout
            (SEALED / out).write_bytes(iv + sealed)
            print(f"{out}: {len(sealed)} bytes")


if __name__ == "__main__":
    main()
