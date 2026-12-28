# Optional English playback

Install [VoxCPM2](https://github.com/OpenBMB/VoxCPM) in a separate Python environment on the computer running synthesis. Install the upstream PyTorch build for your GPU, then run:

```sh
python -m pip install voxcpm soundfile
python tool/vox/server.py
```

The first run downloads model weights. On Windows, set the server origin in Audio → VoxCPM2 to http://127.0.0.1:8765. For Android use a trusted HTTPS reverse proxy on a private network with access restricted to your devices. The app expects POST /v1/speech at that origin. The sample adapter listens on loopback only, serves one request at a time and has no authentication. Do not expose it directly to the internet.

Choose dictionary or online conversation playback independently. Enable TTS-only mode if dictionary recordings normally take precedence. Choose English as the TTS language. Other configured languages, mixed Persian text and offline conversations keep the existing playback path. Only English-like text up to 400 characters and the style name go to the server. Style prompts are suggestions and do not guarantee a particular speaker.

The optional word cache uses the OS temporary directory, keyed by server, style and text. It can be evicted by the OS. Changing the server or cache budget clears it. Conversations bypass this cache. Clear the cache manually after replacing the model. If the server fails or takes over 15 seconds, playback falls back to existing settings, which may include network voices.

To check the integration, play a short English word, repeat it with caching enabled and stop the server. Repeat with a new word to verify fallback. Try an online English translation and then switch to offline mode and verify that no request reaches the server.
