#!/usr/bin/env python3
import importlib.util
import json
import os
import re
import shutil
import subprocess
import tempfile
import threading
import time
import unittest
import urllib.error
import urllib.request
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("lun_cdn_optimizer", ROOT / "lun_cdn_optimizer.py")
MOD = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MOD)


class FakeResponse:
    def __init__(self, payload): self.payload = payload
    def __enter__(self): return self
    def __exit__(self, *_): return False
    def read(self, _limit): return self.payload


class OptimizerTests(unittest.TestCase):
    def test_domain_url_keeps_actual_server_ip_in_vps_metadata(self):
        args = MOD.build_parser().parse_args([
            'serve', '--port', '8080', '--public-host', 'ddns.example.com',
            '--server-ip', '8.8.8.8', '--result-file', 'unused.json', '--token', 'fixture',
        ])
        server = mock.Mock()
        server.server_address = ('0.0.0.0', 8080)
        server.vps_job = None
        with mock.patch.object(MOD, 'load_candidates', return_value=([], {})), \
                mock.patch.object(MOD, 'OptimizerServer', return_value=server), \
                mock.patch.object(MOD.threading, 'Timer'), \
                mock.patch('builtins.print'):
            MOD.serve(args)
        self.assertEqual(server.vps_meta['ip'], '8.8.8.8')

    def test_browser_body_deadline_cancellation_port_labels_and_concurrency(self):
        node = shutil.which("node")
        if not node:
            self.skipTest("node is not installed")
        result = subprocess.run([node, str(ROOT / "tests" / "test_browser_deadlines.js")],
                                capture_output=True, text=True, timeout=10)
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_vps_body_has_total_deadline_and_cancellation(self):
        for cancel in (False, True):
            with self.subTest(cancel=cancel):
                interrupted, stop_reading = threading.Event(), threading.Event()
                raw, tls, response = mock.Mock(), mock.Mock(), mock.Mock()
                tls.shutdown.side_effect = lambda *_: stop_reading.set()
                response.status, response.length = 200, 1024
                response.read1.side_effect = lambda _size: (stop_reading.wait(1) and b"")
                timer = threading.Timer(.03, interrupted.set) if cancel else None
                if timer:
                    timer.start()
                started = time.monotonic()
                with mock.patch.object(MOD.socket, "create_connection", return_value=raw), \
                     mock.patch.object(MOD.ssl, "create_default_context") as context, \
                     mock.patch.object(MOD.http.client, "HTTPResponse", return_value=response):
                    context.return_value.wrap_socket.return_value = tls
                    with self.assertRaises(InterruptedError if cancel else TimeoutError):
                        MOD._tls_request("1.1.1.1", 443, "/__down", .08, 1024, cancel_event=interrupted)
                if timer:
                    timer.join()
                self.assertLess(time.monotonic() - started, .4)
                tls.close.assert_called_once()

    def test_http_fallback_metadata_does_not_claim_https_or_bandwidth(self):
        candidates = [{"ip": "1.1.1.1", "ip_type": "IPv4", "source": "fixture"}]
        row = {"ip": "1.1.1.1", "port": 80, "requested_port": 8443,
               "latency_ms": 10, "speed_mbps": 0, "direct_only": True}
        accepted = MOD._validate_measurements([row], candidates, "client")
        self.assertEqual(accepted[0]["probe_protocol"], "http")
        self.assertEqual(accepted[0]["requested_port"], 8443)
        self.assertTrue(accepted[0]["direct_only"])
        self.assertEqual(MOD._validate_measurements([{**row, "speed_mbps": 10}], candidates, "client"), [])

    def test_version_and_page_expose_two_independent_boards(self):
        self.assertRegex(MOD.VERSION, r"^\d+\.\d+\.\d+$")
        for marker in ('id="clientRows"', 'id="vpsRows"', 'id="preview"', 'id="manual"', '一键双向优选'):
            self.assertIn(marker, MOD.PAGE)
        self.assertIn("不做隐藏加权", MOD.PAGE)
        self.assertIn("state.client.filter", MOD.PAGE)
        self.assertIn('class="keep-ip"', MOD.PAGE)
        self.assertIn('class="remove-ip"', MOD.PAGE)
        self.assertIn("state.selected.delete", MOD.PAGE)
        self.assertIn("页面连接 IP", MOD.PAGE)
        self.assertIn("client_ip:state.clientIp", MOD.PAGE)
        self.assertIn("directProbeUrl", MOD.PAGE)
        self.assertIn("测速辅助域名被网络或浏览器拦截", MOD.PAGE)
        self.assertIn("切换 IP 库或重新测试不会丢失已勾选项", MOD.PAGE)
        self.assertIn("pool(finalists,s.clientConcurrency", MOD.PAGE)
        self.assertNotIn("state.selected.clear();state.retained.clear();state.clientIp", MOD.PAGE)
        self.assertNotIn("speed.cloudflare.com/meta", MOD.PAGE)
        self.assertNotIn("无法识别客户端网络", MOD.PAGE)

    def test_embedded_javascript_syntax(self):
        node = shutil.which("node")
        if not node:
            self.skipTest("node is not installed")
        script = re.search(r"<script>(.*)</script>", MOD.PAGE, re.S).group(1)
        with tempfile.NamedTemporaryFile("w", suffix=".js", encoding="utf-8", delete=False) as handle:
            handle.write(script)
            path = handle.name
        try:
            result = subprocess.run([node, "--check", path], capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
        finally:
            Path(path).unlink(missing_ok=True)

    def test_bestcf_endpoint_ipv6_cidr_and_range_parsing(self):
        text = """1.1.1.1:2083#CMCC-IPv4_CMLiu
[2606:4700:4700::1111]:443#CF-IPv6_IPDB
8.8.8.0/30#CIDR
9.9.9.1-9.9.9.3#Range
10.0.0.1#private
broken
"""
        values = MOD._parse_candidate_lines(text, limit=8, seed=7)
        by_ip = {item["ip"]: item for item in values}
        self.assertEqual(by_ip["1.1.1.1"]["port"], 2083)
        self.assertEqual(by_ip["1.1.1.1"]["source"], "CMCC-IPv4_CMLiu")
        self.assertEqual(by_ip["2606:4700:4700::1111"]["ip_type"], "IPv6")
        self.assertNotIn("10.0.0.1", by_ip)

    def test_large_cidr_is_sampled_and_deduplicated(self):
        values = MOD._parse_candidate_lines("108.162.198.0/24\n162.159.38.0/24\n", 64, seed=9)
        self.assertEqual(len(values), 64)
        self.assertEqual(len({item["ip"] for item in values}), 64)

    def test_manual_candidates_accept_lun_space_and_comma_separators(self):
        values = MOD._parse_candidate_lines(
            "172.64.229.200 172.64.229.201，172.64.229.202;172.64.229.203\n172.64.229.204"
        )
        self.assertEqual(
            {item["ip"] for item in values},
            {"172.64.229.200", "172.64.229.201", "172.64.229.202", "172.64.229.203", "172.64.229.204"},
        )

    def test_source_allowlist_latest_good_cache_and_size_limit(self):
        with tempfile.TemporaryDirectory() as tmp:
            payload = b"1.1.1.1#first\n8.8.8.8#second\n"
            with mock.patch.object(MOD.urllib.request, "urlopen", return_value=FakeResponse(payload)):
                text, meta = MOD._fetch_source("bestcf-general", tmp)
            self.assertFalse(meta["cached"])
            with mock.patch.object(MOD.urllib.request, "urlopen", side_effect=urllib.error.URLError("offline")):
                cached, stale = MOD._fetch_source("bestcf-general", tmp)
            self.assertTrue(stale["cached"])
            self.assertEqual(cached, text)
            with self.assertRaises(ValueError): MOD._fetch_source("https://attacker.invalid/list", tmp)
        with tempfile.TemporaryDirectory() as tmp:
            oversized = b"1" * (MOD.MAX_SOURCE_BYTES + 1)
            with mock.patch.object(MOD.urllib.request, "urlopen", return_value=FakeResponse(oversized)):
                with self.assertRaises(ValueError): MOD._fetch_source("bestcf-general", tmp)

    def test_measurements_are_candidate_bound_and_sorted_transparently(self):
        candidates = [
            {"ip": "1.1.1.1", "ip_type": "IPv4", "source": "A", "port": 0},
            {"ip": "8.8.8.8", "ip_type": "IPv4", "source": "B", "port": 0},
        ]
        result = MOD._validate_measurements([
            {"ip": "1.1.1.1", "latency_ms": 20, "speed_mbps": 80},
            {"ip": "8.8.8.8", "latency_ms": 90, "speed_mbps": 160},
            {"ip": "9.9.9.9", "latency_ms": 1, "speed_mbps": 9999},
        ], candidates, "client")
        self.assertEqual([item["ip"] for item in result], ["8.8.8.8", "1.1.1.1"])

    def test_partial_loss_uses_all_attempts_and_successful_median(self):
        item = {"ip": "1.1.1.1", "ip_type": "IPv4", "source": "fixture"}
        settings = {"port": 443, "concurrency": 1, "timeout_ms": 800, "latency_max": 150,
                    "speed_limit": 1, "download_bytes": 100000, "speed_timeout": 8}
        job = MOD.VpsTestJob([item], settings)
        samples = [(.02, b"", {}), TimeoutError("late"), (.04, b"", {"cf-ray": "x-TYO"})]
        with mock.patch.object(MOD, "_tls_request", side_effect=samples) as probe, \
             mock.patch.object(MOD, "_vps_probe_speed", return_value=(100, "")):
            job.run()
        self.assertEqual(probe.call_count, 3)
        result = job.snapshot()["results"][0]
        self.assertEqual((result["latency_ms"], result["loss_pct"], result["colo"]), (30, 33.3, "TYO"))
        with mock.patch.object(MOD, "_tls_request", side_effect=TimeoutError("late")) as probe:
            job = MOD.VpsTestJob([item], settings)
            job.run()
            self.assertEqual(probe.call_count, 3)
            self.assertEqual(job.snapshot()["rows"][0]["loss_pct"], 100)
        with mock.patch.object(MOD, "_tls_request", side_effect=InterruptedError()) as probe:
            with self.assertRaises(InterruptedError):
                MOD._vps_probe_latency(item, 443, 1, 3, threading.Event())
            self.assertEqual(probe.call_count, 1)

    def test_vps_job_has_separate_results(self):
        candidates = [
            {"ip": "1.1.1.1", "ip_type": "IPv4", "source": "A", "port": 0},
            {"ip": "8.8.8.8", "ip_type": "IPv4", "source": "B", "port": 0},
        ]
        settings = {"port": 443, "concurrency": 2, "timeout_ms": 800, "latency_max": 150,
                    "speed_limit": 2, "download_bytes": 100000, "speed_timeout": 8}
        job = MOD.VpsTestJob(candidates, settings)
        with mock.patch.object(MOD, "_vps_probe_latency", side_effect=[(20, "SJC", 0), (40, "LAX", 0)]), \
             mock.patch.object(MOD, "_vps_probe_speed", side_effect=[(100, "SJC"), (200, "LAX")]):
            job.run()
        snap = job.snapshot()
        self.assertEqual(snap["state"], "complete")
        self.assertEqual(len(snap["results"]), 2)
        self.assertEqual(snap["results"][0]["speed_mbps"], 200)

    def _server(self, target):
        server = MOD.OptimizerServer(("127.0.0.1", 0), MOD.OptimizerHandler)
        server.session_token = "test-token"
        server.candidates = [
            {"ip": "1.1.1.1", "ip_type": "IPv4", "source": "A", "port": 0},
            {"ip": "8.8.8.8", "ip_type": "IPv4", "source": "B", "port": 0},
        ]
        server.source_meta = {"key": "test", "name": "test", "cached": False, "fetched_at": 1}
        server.current_ips = ["1.1.1.1"]
        server.latency_max, server.speed_min, server.top_count, server.test_port = 150, 80, 1, 443
        server.candidate_limit, server.cache_dir, server.result_file, server.seed = 512, str(Path(target).parent), str(target), 1
        server.cancelled = server.applied = server.verbose = False
        server.client_results, server.vps_retry_results, server.vps_job = [], [], None
        server.client_result_history, server.vps_result_history = {}, {}
        server.client_test_ip = None
        server.vps_meta = {"ip": "127.0.0.1", "region": "测试"}
        server.preview_secret, server.preview, server.lock = b"x" * 32, None, threading.RLock()
        server.candidate_history = {item["ip"]: item for item in server.candidates}
        return server

    @staticmethod
    def _post(base, route, payload):
        request = urllib.request.Request(f"{base}/{route}", data=json.dumps(payload).encode(),
            headers={"Content-Type": "application/json"}, method="POST")
        with urllib.request.urlopen(request, timeout=3) as response: return json.load(response)

    def test_http_preview_digest_then_atomic_apply(self):
        with tempfile.TemporaryDirectory() as tmp:
            target = Path(tmp) / "result.json"
            server = self._server(target)
            thread = threading.Thread(target=server.serve_forever, daemon=True); thread.start()
            base = f"http://127.0.0.1:{server.server_address[1]}/test-token"
            with urllib.request.urlopen(f"{base}/config", timeout=3) as response:
                self.assertEqual(len(json.load(response)["candidates"]), 2)
            self._post(base, "client-results", {"client_ip": "8.8.4.4", "measurements": [
                {"ip": "8.8.8.8", "latency_ms": 30, "speed_mbps": 120, "loss_pct": 0}]})
            preview = self._post(base, "preview", {"selected": ["8.8.8.8"]})
            self.assertEqual(preview["added"], ["8.8.8.8"])
            self.assertEqual(preview["removed"], ["1.1.1.1"])
            applied = self._post(base, "apply", {"selected": ["8.8.8.8"], "digest": preview["digest"]})
            self.assertTrue(applied["ok"])
            thread.join(timeout=3); server.server_close()
            result = json.loads(target.read_text(encoding="utf-8"))
            self.assertEqual(result["selected"][0]["ip"], "8.8.8.8")
            self.assertEqual(result["client_test_ip"], "8.8.4.4")

    def test_http_acknowledges_actual_vps_success_or_failure_before_closing(self):
        for outcome in ("success", "failure"):
            with self.subTest(outcome=outcome), tempfile.TemporaryDirectory() as tmp:
                server = self._server(Path(tmp) / "result.json")
                server.status_file = Path(tmp) / "status.json"
                thread = threading.Thread(target=server.serve_forever, kwargs={"poll_interval": .025}, daemon=True)
                thread.start()
                origin = f"http://127.0.0.1:{server.server_address[1]}"
                base = f"{origin}/test-token"

                def state():
                    with urllib.request.urlopen(f"{base}/apply-status", timeout=2) as response:
                        return json.load(response)["state"]

                try:
                    with mock.patch.object(MOD, "RESULT_GRACE", .45):
                        self.assertEqual(state(), "idle")
                        self._post(base, "client-results", {"client_ip": "8.8.4.4", "measurements": [
                            {"ip": "8.8.8.8", "latency_ms": 30, "speed_mbps": 100, "loss_pct": 0}]})
                        preview = self._post(base, "preview", {"selected": ["8.8.8.8"]})
                        selection = {"selected": ["8.8.8.8"], "digest": preview["digest"]}
                        self.assertEqual(self._post(base, "apply", selection)["state"], "applying")
                        self.assertEqual(state(), "applying")
                        for route in ("apply", "cancel"):
                            with self.assertRaises(urllib.error.HTTPError) as response:
                                self._post(base, route, selection)
                            self.assertEqual(response.exception.code, 409)
                            response.exception.close()
                        with self.assertRaises(urllib.error.HTTPError) as unauthorized:
                            urllib.request.urlopen(f"{origin}/wrong-token/apply-status", timeout=2)
                        self.assertEqual(unauthorized.exception.code, 404)
                        unauthorized.exception.close()
                        MOD._atomic_json(server.status_file, {"state": outcome})
                        deadline = time.monotonic() + 2
                        while state() == "applying" and time.monotonic() < deadline:
                            time.sleep(.025)
                        self.assertEqual(state(), outcome)
                        thread.join(timeout=2)
                        self.assertFalse(thread.is_alive(), "feedback listener did not expire")
                finally:
                    server.shutdown()
                    thread.join(timeout=2)
                    server.server_close()

    def test_preview_can_retain_current_ip_and_reject_foreign_retention(self):
        with tempfile.TemporaryDirectory() as tmp:
            target = Path(tmp) / "result.json"
            server = self._server(target)
            server.current_ips = ["9.9.9.9"]
            thread = threading.Thread(target=server.serve_forever, daemon=True); thread.start()
            base = f"http://127.0.0.1:{server.server_address[1]}/test-token"
            self._post(base, "client-results", {"client_ip": "8.8.4.4", "measurements": [
                {"ip": "8.8.8.8", "latency_ms": 30, "speed_mbps": 120, "loss_pct": 0}]})
            preview = self._post(base, "preview", {"selected": ["8.8.8.8"], "retained": ["9.9.9.9"]})
            self.assertEqual(preview["kept"], ["9.9.9.9"])
            self.assertEqual(preview["removed"], [])
            applied = self._post(base, "apply", {
                "selected": ["8.8.8.8"], "retained": ["9.9.9.9"], "digest": preview["digest"]})
            self.assertEqual([item["ip"] for item in applied["selected"]], ["8.8.8.8", "9.9.9.9"])
            thread.join(timeout=3); server.server_close()
            result = json.loads(target.read_text(encoding="utf-8"))
            self.assertEqual(result["selected"][1]["source"], "原优选池")

        with tempfile.TemporaryDirectory() as tmp:
            server = self._server(Path(tmp) / "result.json")
            thread = threading.Thread(target=server.serve_forever, daemon=True); thread.start()
            base = f"http://127.0.0.1:{server.server_address[1]}/test-token"
            request = urllib.request.Request(f"{base}/preview", data=b'{"selected":[],"retained":["8.8.8.8"]}',
                headers={"Content-Type": "application/json"}, method="POST")
            with self.assertRaises(urllib.error.HTTPError) as error: urllib.request.urlopen(request, timeout=3)
            self.assertEqual(error.exception.code, 400)
            server.shutdown(); thread.join(timeout=3); server.server_close()

    def test_client_results_require_actual_public_test_ip(self):
        with tempfile.TemporaryDirectory() as tmp:
            server = self._server(Path(tmp) / "result.json")
            thread = threading.Thread(target=server.serve_forever, daemon=True); thread.start()
            base = f"http://127.0.0.1:{server.server_address[1]}/test-token"
            request = urllib.request.Request(f"{base}/client-results", data=b'{"measurements":[]}',
                headers={"Content-Type": "application/json"}, method="POST")
            with self.assertRaises(urllib.error.HTTPError) as error: urllib.request.urlopen(request, timeout=3)
            self.assertEqual(error.exception.code, 400)
            server.shutdown(); thread.join(timeout=3); server.server_close()

    def test_client_latency_only_result_can_be_selected(self):
        with tempfile.TemporaryDirectory() as tmp:
            server = self._server(Path(tmp) / "result.json")
            thread = threading.Thread(target=server.serve_forever, daemon=True); thread.start()
            base = f"http://127.0.0.1:{server.server_address[1]}/test-token"
            self._post(base, "client-results", {"client_ip": "8.8.4.4", "measurements": [
                {"ip": "8.8.8.8", "latency_ms": 30, "speed_mbps": 0, "loss_pct": 0}]})
            preview = self._post(base, "preview", {"selected": ["8.8.8.8"]})
            self.assertEqual(preview["selected"], ["8.8.8.8"])
            server.shutdown(); thread.join(timeout=3); server.server_close()

    def test_tested_selection_survives_candidate_library_change(self):
        with tempfile.TemporaryDirectory() as tmp:
            server = self._server(Path(tmp) / "result.json")
            thread = threading.Thread(target=server.serve_forever, daemon=True); thread.start()
            base = f"http://127.0.0.1:{server.server_address[1]}/test-token"
            self._post(base, "client-results", {"client_ip": "8.8.4.4", "measurements": [
                {"ip": "8.8.8.8", "latency_ms": 30, "speed_mbps": 120, "loss_pct": 0}]})
            imported = self._post(base, "import", {"manual": "9.9.9.9", "limit": 10})
            self.assertEqual(imported["candidates"][0]["ip"], "9.9.9.9")
            preview = self._post(base, "preview", {"selected": ["8.8.8.8"]})
            self.assertEqual(preview["selected"], ["8.8.8.8"])
            server.shutdown(); thread.join(timeout=3); server.server_close()

    def test_preview_rejects_untested_candidate(self):
        with tempfile.TemporaryDirectory() as tmp:
            server = self._server(Path(tmp) / "result.json")
            thread = threading.Thread(target=server.serve_forever, daemon=True); thread.start()
            base = f"http://127.0.0.1:{server.server_address[1]}/test-token"
            request = urllib.request.Request(f"{base}/preview", data=b'{"selected":["1.1.1.1"]}',
                headers={"Content-Type": "application/json"}, method="POST")
            with self.assertRaises(urllib.error.HTTPError) as error: urllib.request.urlopen(request, timeout=3)
            self.assertEqual(error.exception.code, 400)
            server.shutdown(); thread.join(timeout=3); server.server_close()

    def test_result_file_permissions(self):
        with tempfile.TemporaryDirectory() as tmp:
            target = Path(tmp) / "result.json"
            MOD._atomic_json(target, {"selected": [{"ip": "1.1.1.1"}]})
            if os.name != "nt": self.assertEqual(target.stat().st_mode & 0o777, 0o600)


if __name__ == "__main__": unittest.main()
