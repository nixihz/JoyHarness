import contextlib
import importlib.util
from importlib.machinery import SourceFileLoader
import io
import json
import socket
import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from unittest.mock import patch


ROOT = Path(__file__).resolve().parents[1]
SCRIPT_PATH = ROOT / "bin" / "joy-harness-send"
SPEC = importlib.util.spec_from_loader(
    "joy_harness_send", SourceFileLoader("joy_harness_send", str(SCRIPT_PATH))
)
assert SPEC is not None and SPEC.loader is not None
JOY_HARNESS_SEND = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(JOY_HARNESS_SEND)


class SocketCLITests(unittest.TestCase):
    def test_send_accepts_structured_and_legacy_success(self) -> None:
        for response in (b'{"ok":true}\n', b"ok\n"):
            with self.subTest(response=response):
                result, request, error = self.send_against_response(response)
                self.assertEqual(result, 0, error)
                self.assertTrue(request.endswith(b"\n"))
                self.assertEqual(json.loads(request), {"state": "waiting"})
                self.assertEqual(error, "")

    def test_send_reports_structured_server_error(self) -> None:
        result, _, error = self.send_against_response(
            b'{"ok":false,"error":"invalid_state"}\n'
        )

        self.assertEqual(result, 1)
        self.assertIn("invalid_state", error)

    def test_send_rejects_empty_and_invalid_responses(self) -> None:
        for response in (b"", b"not-json\n"):
            with self.subTest(response=response):
                result, _, error = self.send_against_response(response)
                self.assertEqual(result, 1)
                self.assertIn("invalid daemon response", error)

    def test_send_reports_response_timeout(self) -> None:
        stderr = io.StringIO()
        with patch.object(socket, "socket") as client, contextlib.redirect_stderr(stderr):
            connection = client.return_value.__enter__.return_value
            connection.recv.side_effect = socket.timeout("timed out")
            result = JOY_HARNESS_SEND.send({"state": "waiting"}, SCRIPT_PATH, timeout=0.5)

        connection.settimeout.assert_called_once_with(0.5)
        self.assertEqual(result, 1)
        self.assertIn("response failed", stderr.getvalue())

    def send_against_response(self, response: bytes) -> tuple[int, bytes, str]:
        with tempfile.TemporaryDirectory(dir="/tmp") as temporary_directory:
            socket_path = Path(temporary_directory) / "jh.sock"
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as listener:
                listener.settimeout(2)
                listener.bind(str(socket_path))
                listener.listen(1)

                def serve() -> bytes:
                    connection, _ = listener.accept()
                    with connection:
                        connection.settimeout(2)
                        request = bytearray()
                        while chunk := connection.recv(4096):
                            request.extend(chunk)
                        connection.sendall(response)
                        return bytes(request)

                stderr = io.StringIO()
                with ThreadPoolExecutor(max_workers=1) as pool:
                    server = pool.submit(serve)
                    with contextlib.redirect_stderr(stderr):
                        result = JOY_HARNESS_SEND.send({"state": "waiting"}, socket_path, timeout=2)
                    return result, server.result(), stderr.getvalue()


if __name__ == "__main__":
    unittest.main()
