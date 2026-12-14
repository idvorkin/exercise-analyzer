import json
import os
from pathlib import Path
import subprocess
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from threading import Thread
from urllib.parse import urlsplit


ROOT = Path(__file__).resolve().parent
EXPECTED_PATH = "/builds/index.json?bundle=com.idvorkin.exerciseanalyzer"
SANDBOX = '''(version 1) (allow default)
(deny mach-lookup (global-name "com.apple.cfprefsd.agent") (global-name "com.apple.cfprefsd.daemon"))
(deny file-write*) (allow file-write* (subpath (param "LOCAL")))'''


def build(name, number, sha, uploaded, channel=None, changes=()):
    result = {
        "name": name,
        "build": str(number),
        "sha": sha,
        "built_at": f"2026-12-{uploaded:02d}T12:00:00Z",
        "bundle_id": "com.idvorkin.exerciseanalyzer",
        "version": "1.0",
        "install": f"itms-services://?action=download-manifest&url=https://cockpit.invalid/{name}.plist",
    }
    if channel is not None:
        result["channel"] = channel
    if changes:
        result["changes"] = {"generated": "2026-12-14", "days": [{"day": "2026-12-14", "items": changes}]}
    return result


change_111 = {"story": 960, "sha": "cafe0111", "text": "Synthetic story from 111"}
change_112 = {"story": 961, "sha": "cafe0112", "text": "Synthetic story from 112"}
installed = build("ea-aaaa0110", 110, "aaaa0110", 9, "main")
earlier_install = build("ea-aaaa0109", 109, "aaaa0109", 8, "main")
legacy_branch = build("ea-bbbb0190-branch", 190, "bbbb0190", 13)
explicit_branch = build("ea-bbbb0180", 180, "bbbb0180", 12, "branch")
main_111 = build("ea-aaaa0111", 111, "aaaa0111", 14, "main", [change_111])
main_112 = build("ea-aaaa0112", 112, "aaaa0112", 10, changes=[change_112, change_111])
branch_only = [legacy_branch, explicit_branch, installed, earlier_install]
indexes = {"mixed": [main_111, legacy_branch, installed, main_112, explicit_branch], "branch-only": branch_only,
           "seed": branch_only, "upgrade": branch_only}


class Cockpit(BaseHTTPRequestHandler):
    def do_GET(self):
        url = urlsplit(self.path)
        scenario, _, path = url.path.strip("/").partition("/")
        received = f"/{path}?{url.query}"
        self.server.requests.append((scenario, received))
        if received != EXPECTED_PATH or scenario not in indexes:
            self.send_error(404)
            return
        data = json.dumps({"builds": indexes[scenario]}).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *_):
        pass


def drive():
    current = ROOT / ".build/debug/UpdateValidation"
    previous = ROOT / "previous-build/debug/UpdateValidation"
    cache = ROOT / "carried-over.plist"
    home = str(ROOT / "preferences-home")
    server = ThreadingHTTPServer(("127.0.0.1", 0), Cockpit)
    server.requests = []
    worker = Thread(target=server.serve_forever)
    worker.start()
    results = {}
    try:
        endpoint = f"http://127.0.0.1:{server.server_port}"
        print("Local validation with the real BugKit SDK and a synthetic Cockpit HTTP index.")
        print("Exercise Analyzer bundle ID com.idvorkin.exerciseanalyzer")
        for scenario in indexes:
            binary = previous if scenario == "seed" else current
            sdk = "0.4.14 (9331b78)" if scenario == "seed" else "0.4.15 (ab603f8)"
            print(f"\n{scenario} | BugKit {sdk}")
            start = len(server.requests)
            proc = subprocess.run(
                ["/usr/bin/sandbox-exec", "-D", f"LOCAL={ROOT}", "-p", SANDBOX,
                 str(binary), scenario, f"{endpoint}/{scenario}", str(cache)],
                env={"HOME": home, "CFFIXED_USER_HOME": home, "PATH": os.defpath, "OS_ACTIVITY_MODE": "disable"},
                text=True, capture_output=True, timeout=30, check=False,
            )
            requests = server.requests[start:]
            for requested_scenario, path in requests:
                print(f"HTTP GET /{requested_scenario}{path} -> 200")
            if requests:
                for entry in indexes[scenario]:
                    print(f"  Served {entry['name']}, build {entry['build']}, {entry['built_at']}, "
                          f"channel={entry.get('channel', 'absent')}")
            else:
                print("No HTTP request sent")
            print(proc.stdout, end="")
            if proc.stderr:
                print(proc.stderr, end="")
            print(f"Driver exit code {proc.returncode}")
            expected_requests = {"mixed": 2, "branch-only": 2, "seed": 1, "upgrade": 0}[scenario]
            results[scenario] = (proc.returncode if requests == [(scenario, EXPECTED_PATH)] * expected_requests else 2)
            if scenario == "seed" and results[scenario] != 0:
                break
        print(f"\nScenario results (0 satisfied, 1 behavior mismatch, 2 setup failure) {results}")
        return 2 if any(code not in (0, 1) for code in results.values()) else max(results.values())
    finally:
        server.shutdown()
        worker.join()
        server.server_close()


if __name__ == "__main__":
    sys.exit(drive())
