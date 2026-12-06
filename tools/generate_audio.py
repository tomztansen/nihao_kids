import argparse
from array import array
import os
import sys
import re
import math
from pathlib import Path
import shutil
import struct
import subprocess
from tempfile import NamedTemporaryFile, TemporaryDirectory
import wave
import asyncio

try:
    sys.stdout.reconfigure(encoding='utf-8')
except Exception:
    pass

VOICE_NAME = "zh-CN-XiaoxiaoNeural"
RATE_ADJUST = "-10%"
WORD_SAMPLE_RATE = 24000
WORD_FRAME_SAMPLES = WORD_SAMPLE_RATE // 100
WORD_PADDING_SAMPLES = WORD_SAMPLE_RATE * 12 // 100
WORD_HEADROOM = 10 ** (-1 / 20)

ROOT = Path(__file__).resolve().parents[1]
OUTPUT_WORDS_DIR = ROOT / "assets/audio/words"
OUTPUT_SFX_DIR = ROOT / "assets/audio/sfx"
PREVIEW_WORDS_DIR = ROOT / "preview/audio/words"
PREVIEW_SFX_DIR = ROOT / "preview/audio/sfx"

def prepare_word_audio(path, ffmpeg):
    args = [ffmpeg, "-nostdin", "-v", "error"]
    decoded = subprocess.run(
        args + ["-i", str(path), "-f", "f32le", "-ac", "1", "-ar",
                str(WORD_SAMPLE_RATE), "pipe:1"],
        check=True, capture_output=True,
    )
    samples = array("f")
    samples.frombytes(decoded.stdout)
    if sys.byteorder != "little":
        samples.byteswap()
    frame_powers = [
        sum(sample * sample for sample in samples[start:start + WORD_FRAME_SAMPLES])
        / WORD_FRAME_SAMPLES
        for start in range(0, len(samples), WORD_FRAME_SAMPLES)
    ]
    if not frame_powers or max(frame_powers) < 10 ** (-52 / 10):
        raise ValueError(f"No speech detected in {path}")
    threshold = max(10 ** (-52 / 10), max(frame_powers) * 10 ** (-42 / 10))
    voiced = [index for index, power in enumerate(frame_powers) if power >= threshold]
    first = max(0, voiced[0] * WORD_FRAME_SAMPLES - WORD_PADDING_SAMPLES)
    last = min(len(samples), (voiced[-1] + 1) * WORD_FRAME_SAMPLES + WORD_PADDING_SAMPLES)
    peak = max(abs(sample) for sample in samples[first:last])

    # MP3 encoder delay and padding can add several tens of milliseconds.
    if len(samples) - (last - first) <= 9 * WORD_FRAME_SAMPLES and peak <= 1:
        return path.read_bytes()
    speech = samples[first:last]
    if peak > 1:
        gain = WORD_HEADROOM / peak
        speech = array("f", (sample * gain for sample in speech))
    if sys.byteorder != "little":
        speech.byteswap()
    encoded = subprocess.run(
        args + ["-f", "f32le", "-ac", "1", "-ar", str(WORD_SAMPLE_RATE),
                "-i", "pipe:0", "-c:a", "libmp3lame", "-b:a", "96k",
                "-write_xing", "0", "-f", "mp3", "pipe:1"],
        input=speech.tobytes(), check=True, capture_output=True,
    )
    return encoded.stdout


def save_word_audio(filename, data):
    for directory in (OUTPUT_WORDS_DIR, PREVIEW_WORDS_DIR):
        destination = directory / filename
        if destination.exists() and destination.read_bytes() == data:
            continue
        with NamedTemporaryFile(dir=directory, delete=False) as temp:
            prepared = Path(temp.name)
            temp.write(data)
        try:
            prepared.replace(destination)
        finally:
            prepared.unlink(missing_ok=True)

def parse_vocabs_from_file(filepath):
    with open(filepath, "r", encoding="utf-8") as f:
        content = f.read()

    chunks = content.split("VocabItem(")[1:]
    items = []
    for c in chunks:
        end_idx = c.find("),")
        if end_idx == -1:
            end_idx = c.find(")")
        body = c[:end_idx]

        v_id = re.search(r"id:\s*'([^']+)'", body)
        v_hz = re.search(r"hanzi:\s*'([^']+)'", body)
        v_py = re.search(r"""pinyin:\s*(['"])(.*?)\1""", body)
        v_m = re.search(r"meaningId:\s*'([^']+)'", body)

        if v_id and v_hz:
            items.append({
                "id": v_id.group(1),
                "hanzi": v_hz.group(1),
                "pinyin": v_py.group(2) if v_py else "",
                "meaning": v_m.group(1) if v_m else ""
            })
    return items

def fallback_google_tts(text, target_path):
    import requests

    url = "https://translate.google.com/translate_tts"
    params = {
        "ie": "UTF-8",
        "tl": "zh-CN",
        "client": "tw-ob",
        "q": text
    }
    headers = {
        "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
    }
    resp = requests.get(url, params=params, headers=headers, timeout=10)
    if (resp.status_code == 200 and len(resp.content) > 500
            and resp.headers.get("Content-Type", "").startswith("audio/")):
        with open(target_path, "wb") as f:
            f.write(resp.content)
        return True
    return False

# The input text can include pronunciation disambiguation or punctuation.
CUSTOM_PRONUNCIATION = {
    "t45": "常",  # Select cháng for the meaning "long".
    "u66": "哪儿。",  # Keep the final er-sound clear in the isolated clip.
}
GOOGLE_VOCAB_IDS = {"p33", "u66"}

async def generate_word_audio(item, ffmpeg):
    from aiohttp import ClientError
    import edge_tts

    vocab_id = item["id"]
    hanzi = item["hanzi"]
    spoken_text = CUSTOM_PRONUNCIATION.get(vocab_id, hanzi)
    filename = f"{vocab_id}.mp3"
    target_path = OUTPUT_WORDS_DIR / filename
    if target_path.is_file() and target_path.stat().st_size > 1000:
        save_word_audio(filename, prepare_word_audio(target_path, ffmpeg))
        return True

    with TemporaryDirectory(dir=OUTPUT_WORDS_DIR) as temp:
        raw_audio = Path(temp) / filename
        if vocab_id not in GOOGLE_VOCAB_IDS:
            try:
                tts = edge_tts.Communicate(text=spoken_text, voice=VOICE_NAME, rate=RATE_ADJUST)
                await tts.save(str(raw_audio))
                save_word_audio(filename, prepare_word_audio(raw_audio, ffmpeg))
                return True
            except (ClientError, edge_tts.exceptions.NoAudioReceived, OSError, ValueError,
                    subprocess.CalledProcessError) as error:
                print(f"Edge-TTS failed for {spoken_text} ({vocab_id}): {error}")

        if not fallback_google_tts(spoken_text, raw_audio):
            return False
        save_word_audio(filename, prepare_word_audio(raw_audio, ffmpeg))
        return True

def generate_wav_sfx(filename, tones, sample_rate=22050):
    total_samples = []
    for freq, duration, vol in tones:
        num_samples = int(duration * sample_rate)
        for i in range(num_samples):
            t = float(i) / sample_rate
            fade_len = int(num_samples * 0.15)
            envelope = 1.0
            if i < fade_len:
                envelope = i / fade_len
            else:
                envelope = 1.0 - ((i - fade_len) / (num_samples - fade_len))
            val = math.sin(2.0 * math.pi * freq * t) * envelope * vol
            total_samples.append(val)

    filepath = os.path.join(OUTPUT_SFX_DIR, filename)
    with wave.open(filepath, "w") as wav_file:
        wav_file.setnchannels(1)
        wav_file.setsampwidth(2)
        wav_file.setframerate(sample_rate)
        for s in total_samples:
            clipped = max(-1.0, min(1.0, s))
            data = struct.pack("<h", int(clipped * 32767))
            wav_file.writeframesraw(data)
    
    preview_sfx = os.path.join(PREVIEW_SFX_DIR, filename)
    with open(filepath, "rb") as src, open(preview_sfx, "wb") as dst:
        dst.write(src.read())

def generate_all_sfx():
    print("Generating UI Sound Effects (SFX)...")
    generate_wav_sfx("click.wav", [(880, 0.04, 0.7), (1320, 0.06, 0.5)])
    generate_wav_sfx("success.wav", [
        (523.25, 0.09, 0.6),
        (659.25, 0.09, 0.7),
        (783.99, 0.11, 0.8),
        (1046.50, 0.28, 0.9)
    ])
    generate_wav_sfx("fanfare.wav", [
        (523.25, 0.12, 0.7),
        (523.25, 0.08, 0.7),
        (523.25, 0.08, 0.7),
        (659.25, 0.25, 0.8),
        (783.99, 0.20, 0.8),
        (1046.50, 0.50, 1.0)
    ])
    generate_wav_sfx("wrong.wav", [
        (350, 0.12, 0.5),
        (260, 0.22, 0.4)
    ])
    print("UI SFX successfully generated!")

async def main():
    parser = argparse.ArgumentParser(description="Prepare NiHao Mandarin pronunciation audio.")
    parser.add_argument("--trim-existing", action="store_true",
                        help="Trim and sync the existing word clips without contacting a TTS service.")
    parser.add_argument("--ffmpeg", default=shutil.which("ffmpeg"),
                        help="Path to the FFmpeg executable (defaults to ffmpeg on PATH).")
    args = parser.parse_args()
    if not args.ffmpeg:
        parser.error("FFmpeg is required. Install it or pass --ffmpeg.")

    files = [
        ROOT / "lib/data/curriculum_xingxing.dart",
        ROOT / "lib/data/curriculum_meihua_lower.dart",
        ROOT / "lib/data/curriculum_meihua_upper.dart",
    ]

    all_vocabs = []
    seen_ids = set()
    for f in files:
        items = parse_vocabs_from_file(f)
        for it in items:
            if it["id"] not in seen_ids:
                seen_ids.add(it["id"])
                all_vocabs.append(it)

    for directory in (OUTPUT_WORDS_DIR, OUTPUT_SFX_DIR, PREVIEW_WORDS_DIR, PREVIEW_SFX_DIR):
        directory.mkdir(parents=True, exist_ok=True)

    if args.trim_existing:
        filenames = [f"{item['id']}.mp3" for item in all_vocabs]
        prepared = {name: prepare_word_audio(OUTPUT_WORDS_DIR / name, args.ffmpeg)
                    for name in filenames}
        for name, data in prepared.items():
            save_word_audio(name, data)
        print(f"Prepared and synced {len(prepared)} vocabulary clips.")
        return

    print(f"Total vocabulary words to generate: {len(all_vocabs)}")
    generate_all_sfx()

    success_count = 0
    fail_count = 0

    for i, vocab in enumerate(all_vocabs, start=1):
        ok = await generate_word_audio(vocab, args.ffmpeg)
        if ok:
            success_count += 1
            if i % 20 == 0 or i == len(all_vocabs):
                try:
                    print(f"Progress: [{i}/{len(all_vocabs)}] Generated: {vocab['id']} ({vocab['pinyin']} - {vocab['meaning']})")
                except Exception:
                    print(f"Progress: [{i}/{len(all_vocabs)}] Generated: {vocab['id']}")
        else:
            fail_count += 1
            print(f"Failed: {vocab['id']}")
        await asyncio.sleep(0.05)

    print(f"\nCOMPLETED! Generated {success_count}/{len(all_vocabs)} words (Failed: {fail_count})")
    if fail_count:
        sys.exit(1)

if __name__ == "__main__":
    asyncio.run(main())
