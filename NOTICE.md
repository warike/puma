# Notices

Puma is under the [WTFPL](LICENSE). It is built on this work of others, which keeps its own licences.

| Part | Licence | Where from |
| --- | --- | --- |
| tinyasr and its models, by Telegram: turns speech into text | Apache-2.0 | https://github.com/dkaraush/tinyasr and https://huggingface.co/TelegramMessenger/TinyASR |
| Silero VAD, in tinyasr: hears when someone speaks | MIT | https://github.com/snakers4/silero-vad |
| FluidAudio | Apache-2.0 | https://github.com/FluidInference/FluidAudio |
| fastcluster, in FluidAudio | BSD-2-Clause | https://danifold.net/fastcluster.html |
| VBx, in FluidAudio | Apache-2.0 | https://github.com/BUTSpeechFIT/VBx |
| Models that tell speakers apart | CC-BY-4.0 | https://huggingface.co/FluidInference/speaker-diarization-coreml |
| Figtree | OFL-1.1 | https://github.com/erikdkennedy/figtree |
| EB Garamond | OFL-1.1 | https://github.com/octaviopardo/EBGaramond12 |

The models that tell speakers apart are by pyannote (Community-1), WeSpeaker and BUT Speech@FIT. Puma uses the modified Core ML conversions by Fluid Inference.

The mountain in the app's icon is the mark of Warike. `apps/macos/Icon/Puma.svg` is the drawing that `Puma.icns` was made from.

Claude is a trademark of Anthropic, and ChatGPT and Codex are trademarks of OpenAI. Puma is not affiliated with either, and names them in words only: it reaches them through their own command lines on this Mac.

The models are fetched when the app is built and are not in this repository.
The built app carries the licences: of the fonts in `Resources/fonts`, of the models for speakers beside them, and of the rest in `Resources/licences`.
