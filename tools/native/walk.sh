#!/bin/bash
# Walks through the real app, unseen, with voices that macOS speaks as the microphone and the call.
# Pictures of each step go to build/walk/. Takes about four minutes.
set -euo pipefail
cd "$(dirname "$0")/../.."
out=build/walk
clips="$out/clips"
mkdir -p "$clips"

speak() { say -v "$1" -o "$clips/$2.wav" --data-format=LEI16@22050 "$3"; }
speak Samantha room "Move the design review to Thursday at three, and send Anna the new pricing page before lunch. I also want to check why the login test fails on Safari, because two people wrote to me about it this morning."
speak Xander first "Ik heb de nieuwe tekeningen van de keuken bekeken. De tafel past nu goed bij het raam, maar de lamp hangt nog te laag. Zullen we dat morgen samen meten?"
speak Daniel second "I agree with that. The new numbers look good to me, but we should talk to the customer first, before we change anything on the website. Shall we do that on Monday morning?"

# The others answer after twelve seconds: one voice in call.wav, two in two.wav.
python3 -I - "$clips" <<'PY'
import sys, wave
folder = sys.argv[1]
def read(name):
    with wave.open(f"{folder}/{name}.wav") as clip: return clip.readframes(clip.getnframes())
def write(name, sound):
    with wave.open(f"{folder}/{name}.wav", "wb") as clip:
        clip.setnchannels(1); clip.setsampwidth(2); clip.setframerate(22050); clip.writeframes(sound)
def silence(seconds): return bytes(int(2 * 22050 * seconds))
write("call", silence(12) + read("first"))
write("two", silence(12) + read("first") + silence(0.5) + read("second"))
PY
exec build/check/PumaCheck.app/Contents/MacOS/PumaCheck walk "$clips/room.wav" "$clips/call.wav" "$clips/two.wav" "$out"
