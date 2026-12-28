#!/usr/bin/env python3
"""Clean and finish the private recordings before seal.py takes them.

Speech (the iqama) goes through DeepFilterNet's `deep-filter`
binary inside a bubblewrap sandbox with no network. The chanted adhan does not:
the denoiser takes long sung notes for noise and cuts them, so only its pauses
are silenced. Then EQ, gentle compression, a soft hall for the adhan, and one
loudness for all. Nothing is written inside the repository.

Usage: enhance.py DEEP_FILTER_BINARY [ORIGINALS_DIR] [OUT_DIR]
https://github.com/Rikorose/DeepFilterNet/releases (v0.5.6, x86_64 musl,
sha256 70775e251eee44c0f2451a1e833326cf8bcbbe304d3e7cd12851e6fce72ef7da)
"""
import json
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
import wave

import numpy as np

PRIVATE = pathlib.Path("~/Documents/wanas-private-audio").expanduser()
LOUDNESS = -14.0  # LUFS; seal.py raises nothing that is already here.
SPEECH = {"iqama"}
# Copied as it is: seal.py cuts it apart by its pauses, which processing fills.
AS_IS = {"tasbih"}
HALL = {"adhan": 0.16, "adhan-fajr": 0.16}


def run(*command: str) -> str:
    return subprocess.run(command, capture_output=True, text=True, check=True).stderr


def wav(source: pathlib.Path, out: pathlib.Path, *filters: str) -> None:
    chain = ["-af", ",".join(filters)] if filters else []
    run("ffmpeg", "-v", "error", "-y", "-i", str(source), *chain,
        "-ar", "48000", "-ac", "1", "-c:a", "pcm_s16le", str(out))


def denoise(binary: pathlib.Path, source: pathlib.Path, out: pathlib.Path) -> None:
    """The tool sees its input read-only, its output folder, and nothing else."""
    run("bwrap", "--unshare-all", "--die-with-parent", "--new-session", "--clearenv",
        "--ro-bind", str(binary), "/deep-filter",
        "--ro-bind", str(source.parent), "/in",
        "--bind", str(out.parent), "/out",
        "--proc", "/proc", "--dev", "/dev", "--tmpfs", "/tmp",
        "/deep-filter", "-D", "-o", "/out", f"/in/{source.name}")


def quiet_pauses(source: pathlib.Path, out: pathlib.Path) -> None:
    """Silence inside the pauses only, where the ticks of a voice note are."""
    heard = run("ffmpeg", "-hide_banner", "-nostats", "-i", str(source), "-af",
                "silencedetect=noise=-30dB:d=0.6", "-f", "null", "-")
    starts = [float(v) for v in re.findall(r"silence_start: ([\d.]+)", heard)]
    ends = [float(v) for v in re.findall(r"silence_end: ([\d.]+)", heard)]
    pauses = "+".join(f"between(t,{a + 0.25:.2f},{b - 0.15:.2f})"
                      for a, b in zip(starts, ends) if b - a > 0.6)
    wav(source, out, f"volume='if({pauses or 0},0,1)':eval=frame")


def from_the_voice(source: pathlib.Path, out: pathlib.Path) -> None:
    """Start where the voice does: a voice note opens with the phone's knock.

    The voice is the first 0.3 s that stays mostly above -30 dB; a knock is
    far shorter. 60 ms before it are kept, faded in.
    """
    with wave.open(str(source)) as file:
        rate = file.getframerate()
        samples = np.frombuffer(file.readframes(file.getnframes()), "<i2").astype(float) / 32768
    step = rate // 50
    loud = [np.sqrt(np.mean(samples[i:i + step] ** 2)) > 10 ** (-30 / 20)
            for i in range(0, len(samples) - step, step)]
    onset = next((i for i in range(len(loud) - 15) if loud[i] and sum(loud[i:i + 15]) >= 12), 0)
    start = max(0, onset * step - int(0.06 * rate))
    wav(source, out, f"atrim=start_sample={start}", "asetpts=PTS-STARTPTS", "afade=t=in:d=0.06")


def room(dry: pathlib.Path, wet: float, work: pathlib.Path, out: pathlib.Path) -> None:
    """A soft hall: the voice with noise that dies away after a short gap."""
    rate, seconds = 48000, 1.6
    t = np.arange(int(rate * seconds)) / rate
    tail = np.random.default_rng(7).standard_normal(len(t)) * np.exp(-t * 6.9 / seconds)
    tail = np.concatenate([np.zeros(int(rate * 0.025)), tail])
    tail /= np.sqrt(np.sum(tail ** 2))
    impulse = work / "hall.wav"
    with wave.open(str(impulse), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(rate)
        file.writeframes((np.clip(tail, -1, 1) * 32767).astype("<i2").tobytes())
    run("ffmpeg", "-v", "error", "-y", "-i", str(dry), "-i", str(impulse), "-filter_complex",
        "[0:a]apad=pad_dur=1.2,asplit[a][b];[b][1:a]afir=irnorm=-1[wet];"
        f"[a][wet]amix=inputs=2:weights=1 {wet}:normalize=0",
        "-ar", "48000", "-ac", "1", "-c:a", "pcm_s16le", str(out))


def level(source: pathlib.Path, out: pathlib.Path) -> None:
    """EBU R128 in two passes, so the voice is not pumped."""
    base = f"loudnorm=I={LOUDNESS}:TP=-1.5:LRA=11"
    heard = run("ffmpeg", "-hide_banner", "-nostats", "-i", str(source),
                "-af", base + ":print_format=json", "-f", "null", "-")
    m = json.loads(heard[heard.rindex("{"):heard.rindex("}") + 1])
    second = (f"{base}:linear=true:measured_I={m['input_i']}:measured_TP={m['input_tp']}"
              f":measured_LRA={m['input_lra']}:measured_thresh={m['input_thresh']}"
              f":offset={m['target_offset']}")
    run("ffmpeg", "-v", "error", "-y", "-i", str(source), "-af", second,
        "-ar", "48000", "-ac", "1", "-c:a", "libopus", "-b:a", "128k", str(out))


def enhance(binary: pathlib.Path, recording: pathlib.Path, out: pathlib.Path,
            work: pathlib.Path) -> None:
    name = recording.stem
    if name in AS_IS:
        shutil.copyfile(recording, out / recording.name)
        print(f"{name}: kept as it is")
        return
    raw, clean, shaped = work / f"{name}.wav", work / "clean" / f"{name}.wav", work / "shaped.wav"
    wav(recording, raw)
    if name in SPEECH:
        denoise(binary, raw, clean)
    else:
        quiet_pauses(raw, clean)
    started = work / "started.wav"
    from_the_voice(clean, started)
    wav(started, shaped,
        "highpass=f=70",
        "equalizer=f=250:t=q:w=1:g=-2",
        "equalizer=f=3200:t=q:w=1:g=2",
        "deesser=i=0.3",
        "acompressor=threshold=-20dB:ratio=2.5:attack=15:release=250:makeup=2",
        "areverse", "afade=t=in:d=0.2", "areverse")
    if name in HALL:
        room(shaped, HALL[name], work, work / "roomed.wav")
        shaped = work / "roomed.wav"
    level(shaped, out / f"{name}.opus")
    print(f"{name}: done")


def main() -> None:
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    binary = pathlib.Path(sys.argv[1]).resolve()
    source = pathlib.Path(sys.argv[2]) if len(sys.argv) > 2 else PRIVATE / "originals"
    out = pathlib.Path(sys.argv[3]) if len(sys.argv) > 3 else PRIVATE / "enhanced"
    out.mkdir(mode=0o700, parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as scratch:
        work = pathlib.Path(scratch)
        (work / "clean").mkdir()
        for recording in sorted(source.glob("*.opus")):
            enhance(binary, recording, out, work)


if __name__ == "__main__":
    main()
