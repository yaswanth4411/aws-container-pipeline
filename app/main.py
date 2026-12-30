"""Small demo web app. It shows which version is live, so deployments and rollbacks are easy to see."""
import os

from flask import Flask, jsonify, render_template_string

PAGE = """<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>AWS container pipeline demo</title>
<style>
body{margin:0;min-height:100vh;display:grid;place-items:center;background:#12324a;color:#fff;
font:18px/1.5 system-ui,sans-serif}
main{padding:2rem;max-width:36rem}h1{font-size:2rem;line-height:1.2;margin:0 0 1rem}
code{display:inline-block;background:#fff;color:#12324a;padding:.3rem .7rem;border-radius:6px;
font-size:1.2rem;overflow-wrap:anywhere}
</style></head><body><main>
<h1>Deployed by GitHub Actions to Amazon ECS</h1>
<p>Live version</p><code>{{ version }}</code>
</main></body></html>"""


def create_app() -> Flask:
    app = Flask(__name__)
    version = os.environ.get("APP_VERSION", "dev")

    @app.get("/")
    def home():
        return render_template_string(PAGE, version=version[:12])

    @app.get("/health")
    def health():
        return jsonify(status="ok")

    @app.get("/version")
    def show_version():
        return jsonify(version=version)

    return app


app = create_app()
