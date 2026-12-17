"""Run the Flutter integration test against local Supabase."""
import json
import os
import subprocess
from pathlib import Path
from urllib.parse import urlparse

root = Path(__file__).resolve().parents[1]
status = json.loads(subprocess.check_output(
    ["supabase", "status", "-o", "json"], cwd=root, text=True))
if urlparse(status["API_URL"]).hostname not in {"localhost", "127.0.0.1"}:
    raise SystemExit("Тестэд локал Supabase шаардлагатай.")
env = os.environ.copy()
env["LOCAL_ANON_KEY"] = status.get("PUBLISHABLE_KEY") or status["ANON_KEY"]
subprocess.run(["flutter", "test", "--no-pub", "--reporter", "expanded",
                "--concurrency=1",
                "test/cloud_flow_test.dart", "test/cloud_features_test.dart"], cwd=root, env=env, check=True)
