# Translation

Ciyue's translation page translates text between languages. Unlike a traditional single-engine translator, it can ask **many sources at once** — free web services, official APIs, and AI providers — and shows each answer as its own card, so you can compare how Google, DeepL, and an LLM each render the same sentence and pick the best one.

## Using translation

1. Open the translation page and type or paste the text.
2. Pick the source and target languages (the source defaults to auto-detect), or tap the swap button to exchange them.
3. Tap **Translate**. Every enabled source is queried in parallel; cards fill in as answers arrive, fastest first. On desktop, press `Ctrl+Enter` to translate.
4. Each card offers **read aloud** and **copy** actions. Some sources (such as DeepL Free) also return alternative translations, shown as chips under the main result — tap one to copy it.

On Android, **Recognize text from image** runs OCR on a photo or screenshot and inserts the recognized text into the input (append or replace). See [Text Recognition (OCR)](./ocr).

A failed source only marks its own card; the other results are unaffected.

## Managing sources

Open the translation settings from the translation page to find the source list:

- **Toggle** each source on or off. At least one source must stay enabled.
- **Drag** a source by its handle to reorder it; result cards follow the same order.
- Sources that need configuration show **Configured** / **Not configured**. Expand one to fill in the required fields.
- Enabled sources that are not configured are skipped during translation, with a hint shown under the results.

By default only the provider you used before is enabled, so upgrading does not change your existing behavior.

## Free sources (no API key)

| Source | Notes |
| --- | --- |
| Google | Public web endpoint of Google Translate |
| Microsoft | Microsoft Edge translate endpoint |
| DeepL (Free) | DeepL web endpoint; may return alternative translations |
| Baidu | Baidu Translate web endpoint |
| Tencent | Tencent TransMart web endpoint |
| Volcengine | Volcengine web endpoint |
| Yandex (Free) | Yandex Translate free endpoint |

## Official API sources (your own API key)

| Source | What you need | Where to get it |
| --- | --- | --- |
| DeepL | API key (free keys end with `:fx` and automatically use the free endpoint) | [DeepL API](https://www.deepl.com/pro-api) |
| Google Cloud | Cloud Translation API key | [Google Cloud Console](https://console.cloud.google.com/apis/api/translate.googleapis.com) |
| Azure | Translator key **and** the resource's region | [Azure Portal](https://portal.azure.com/#create/Microsoft.CognitiveServicesTextTranslation) |
| Yandex Cloud | API key **and** folder ID | [Yandex Cloud Console](https://console.cloud.yandex.com/) |
| DeepLX | URL of your own DeepLX instance | [DeepLX](https://github.com/OwO-Network/DeepLX) |

## AI providers as translation sources

Every AI provider configured in **Settings → AI** (OpenAI, Gemini, DeepSeek, Anthropic, OpenRouter, AI/ML API, SiliconFlow, Zhipu, xAI, MartLLM, Ollama, and others) is also a translation source. A provider counts as configured when it has a model and an API key in AI Settings (local providers such as Ollama do not need a key). You can enable several AI providers alongside the machine-translation sources and compare their output. AI results are rendered as markdown, which works well with the rich output mode in the translation settings.

## Using a local model

A model running on your own machine can be a translation source too, with no API key and no remote account. Ciyue reaches it through the OpenAI-compatible `/v1` interface, so any server that exposes one works — Ollama, `llama-server` from llama.cpp, LM Studio, vLLM, and similar.

In **Settings → AI**, select **Ollama** as the provider and fill in:

| Field | Example | Notes |
| --- | --- | --- |
| API URL | `http://127.0.0.1:8080` | Host and port only; do not append `/v1/chat/completions` |
| Model | `hymt3` | The name the server reports, or the alias it was started with |
| API key | leave empty | Local providers do not need one |

For a runtime not listed among the providers, select **OpenAI Compatible** instead and give the `/v1` base URL as the API URL.

Then enable the provider in the translation source list: it shows up as its own card, exactly like a hosted AI source.

### Notes on local setups

- **Fetching the model list may fail.** The sync button queries the Ollama-specific `/api/tags` endpoint, which other runtimes do not implement. Type the model name in by hand instead.
- **Reach a server running elsewhere** by its LAN address, such as `http://192.168.1.20:8080`; on an Android emulator use `http://10.0.2.2:8080`.
- **The first request is slower** while the model loads into memory; later requests reuse it. For a single short sentence, the load time can dominate the result.
- **One provider holds one model.** To compare two local models side by side, serve them on different ports and configure one under **Ollama**, the other under **OpenAI Compatible** — each provider stores its own URL and model.
- **These settings are shared.** The provider selected in AI Settings also drives AI word explanation, chat, and quizzes, so the local model answers those as well.
- **Check the address first.** If a request fails, open the API URL in a browser on the same device; no response there means the server is not running or not reachable, and the problem is outside Ciyue.

## Offline entry translation (Android)

Entry translation (the translate action inside a dictionary entry) can also run fully offline on Android, without any network. Two interchangeable engines provide it:

- **Bergamot (built-in)** — models are downloaded from the Resource Store (`bergamot-runtime` plus one package per language pair). No extra app is required, and default entry translation runs through it.
- **Offline Translator companion app** — if you have [Offline Translator](https://f-droid.org/packages/dev.davidv.translator/) installed, Ciyue reuses its language packs through a private interface. Its translation quality is generally better and faster once its app is set up.

Both engines ship small CPU-optimized models designed for privacy and availability, not for peak quality. Keep these expectations in mind:

- **Treat offline engines as a fallback.** When you are online, switching the default entry translation source to an online or AI source gives noticeably better results.
- **Every model pair involves English.** A combination between two non-English languages (say Japanese → Chinese) pivots through English (ja → en → zh), so quality degrades a little on each hop. That is inherent to the model layout, not a bug — for high-quality direct translation between such languages, use an online or AI source.
- **The first translation with a pair is slow** (several seconds) while the model loads into memory. The companion app keeps its models loaded, so it gets faster after the first use.

## Disclaimer

::: warning Please read
The sources labelled **free** call the public web or client endpoints of the respective services. They are **not** official open APIs. A provider may change, restrict, or shut down such an endpoint at any time, and using it may not comply with the provider's terms of service. These sources are provided as options only; whether to enable them is your decision, and you use them at your own risk.

Sources that require an API key use credentials you obtain yourself. Any fees, quotas, and compliance obligations are between you and the provider.

The text you translate is sent directly to the servers of **every source you enable**. Do not translate content you are not comfortable sharing with those third parties. Ciyue itself does not collect or upload your translation content.

A local model runs on your own machine, so text handled by it does not leave your device. As soon as any remote source is enabled alongside it, the paragraph above applies again.
:::

If a free source suddenly stops working, it most likely means the provider changed or blocked the endpoint — not a bug in Ciyue. Disable that source and rely on the others, or switch to an official API source.
