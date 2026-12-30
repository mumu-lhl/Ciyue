"""Run from the repository root with python -m unittest tool.vox.test_server."""
import unittest
from http.client import HTTPConnection
from http.server import HTTPServer
from threading import Thread
from unittest.mock import Mock

from .server import Speech


class SpeechTest(unittest.TestCase):
    body = b'{"voice":"neutral","text":" Hello "}'
    wav = b"RIFFstubWAVE"

    def setUp(self):
        server = HTTPServer(("127.0.0.1", 0), Speech)
        self.addCleanup(server.server_close)
        self.address = server.server_address
        self.render = server.render = Mock(return_value=self.wav)
        worker = Thread(target=server.serve_forever, args=(0.01,))
        worker.start()
        self.addCleanup(worker.join)
        self.addCleanup(server.shutdown)

    def post(self, body, **headers):
        client = HTTPConnection(*self.address, timeout=3)
        try:
            headers["Content-Type"] = "application/json"
            client.request("POST", "/v1/speech", body, headers)
            with client.getresponse() as response:
                return response.status, response.headers, response.read()
        finally:
            client.close()

    def test_valid_request(self):
        status, headers, audio = self.post(self.body)
        self.assertEqual(status, 200)
        self.assertEqual(headers["Content-Type"], "audio/wav")
        self.assertEqual(headers["Cache-Control"], "no-store")
        self.assertEqual(headers["Content-Length"], str(len(self.wav)))
        self.assertEqual(audio, self.wav)
        self.render.assert_called_once_with("(Clear, natural English)Hello")

    def test_reject_browser_origin(self):
        self.assertEqual(self.post(self.body, Origin="https://example.org")[0], 403)
        self.render.assert_not_called()

    def test_body_size_limits(self):
        # Trailing JSON whitespace keeps the payload valid at both boundaries.
        self.assertEqual(self.post(b"")[0], 413)
        self.assertEqual(self.post(self.body.ljust(4097))[0], 413)
        self.render.assert_not_called()
        self.assertEqual(self.post(self.body.ljust(4096))[0], 200)
        self.render.assert_called_once()

    def test_renderer_failure(self):
        self.render.side_effect = RuntimeError("model unavailable")
        self.assertEqual(self.post(self.body)[0], 503)
        self.render.assert_called_once()
