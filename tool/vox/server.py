"""Loopback-only Ciyue adapter for an independently installed VoxCPM2."""
import io
import json
from http.server import BaseHTTPRequestHandler, HTTPServer

STYLES = {
    "neutral": "(Clear, natural English)",
    "female": "(An adult woman speaking clear English)",
    "male": "(An adult man speaking clear English)",
}


class Speech(BaseHTTPRequestHandler):
    def setup(self):
        super().setup()
        self.connection.settimeout(10)

    def log_message(self, *args):
        pass

    def do_POST(self):
        if self.path != "/v1/speech" or self.headers.get("Origin"):
            return self.send_error(403)
        if self.headers.get_content_type() != "application/json":
            return self.send_error(415)
        try:
            size = int(self.headers.get("Content-Length", "0"))
            if not 0 < size <= 4096:
                return self.send_error(413)
            data = json.loads(self.rfile.read(size))
            text = data["text"].strip()
            style = STYLES[data["voice"]]
            if not 0 < len(text) <= 400:
                return self.send_error(400)
        except (ValueError, KeyError, TypeError, AttributeError):
            return self.send_error(400)
        try:
            wav = self.server.render(style + text)
        except Exception:
            return self.send_error(503)
        if len(wav) > 4 * 1024 * 1024:
            return self.send_error(413)
        self.send_response(200)
        self.send_header("Content-Type", "audio/wav")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(wav)))
        self.end_headers()
        self.wfile.write(wav)


if __name__ == "__main__":
    import soundfile
    from voxcpm import VoxCPM

    model = VoxCPM.from_pretrained("openbmb/VoxCPM2", load_denoiser=False)

    def render(text):
        audio = model.generate(text=text, cfg_value=2.0, inference_timesteps=10)
        output = io.BytesIO()
        soundfile.write(output, audio, model.tts_model.sample_rate,
                        format="WAV", subtype="PCM_16")
        return output.getvalue()

    with HTTPServer(("127.0.0.1", 8765), Speech) as server:
        server.render = render
        server.serve_forever()
