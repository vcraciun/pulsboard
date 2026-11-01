"""API-ul și interfața web minimală PulseBoard."""

from __future__ import annotations

import os
import time
from urllib.parse import urlsplit

from flask import Flask, g, jsonify, request, url_for
from prometheus_client import CollectorRegistry, Counter, Histogram, generate_latest
from werkzeug.exceptions import HTTPException

from . import db


def _validate_target(payload: object) -> tuple[str, str]:
    if not isinstance(payload, dict):
        raise ValueError("Corpul cererii trebuie să fie un obiect JSON")

    name = payload.get("name")
    url = payload.get("url")
    if not isinstance(name, str) or not 1 <= len(name.strip()) <= 100:
        raise ValueError("name este obligatoriu și trebuie să aibă maximum 100 caractere")
    if not isinstance(url, str) or not 1 <= len(url.strip()) <= 2048:
        raise ValueError("url este obligatoriu și trebuie să aibă maximum 2048 caractere")

    name = name.strip()
    url = url.strip()
    try:
        parsed = urlsplit(url)
        hostname = parsed.hostname
    except ValueError as error:
        raise ValueError("url nu este valid") from error
    if parsed.scheme not in {"http", "https"} or not hostname:
        raise ValueError("url trebuie să fie absolut și să folosească http sau https")
    if parsed.username or parsed.password:
        raise ValueError("url nu poate conține credențiale")
    return name, url


def create_app(config: dict | None = None, initialize_db: bool = True) -> Flask:
    app = Flask(__name__)
    app.config.update(MAX_CONTENT_LENGTH=16 * 1024)
    if config:
        app.config.update(config)

    registry = CollectorRegistry()
    request_count = Counter(
        "pulsboard_http_requests_total",
        "Cereri HTTP primite de API",
        ["method", "endpoint", "status"],
        registry=registry,
    )
    request_latency = Histogram(
        "pulsboard_http_request_duration_seconds",
        "Durata cererilor HTTP primite de API",
        ["method", "endpoint"],
        registry=registry,
    )
    targets_created = Counter(
        "pulsboard_targets_created_total",
        "Ținte create prin API",
        registry=registry,
    )

    @app.before_request
    def start_timer() -> None:
        g.request_started_at = time.perf_counter()

    @app.after_request
    def observe_request(response):
        if request.endpoint != "metrics":
            endpoint = request.endpoint or "not_found"
            elapsed = time.perf_counter() - g.get("request_started_at", time.perf_counter())
            request_count.labels(request.method, endpoint, str(response.status_code)).inc()
            request_latency.labels(request.method, endpoint).observe(elapsed)
        return response

    @app.errorhandler(HTTPException)
    def http_error(error: HTTPException):
        return jsonify(error=error.description), error.code

    @app.get("/")
    def index():
        return jsonify(
            service="PulseBoard",
            endpoints=[
                "/health",
                "/ready",
                "/metrics",
                "/api/targets",
                "/api/targets/<id>/checks",
            ],
        )

    @app.get("/health")
    def health():
        return jsonify(status="ok")

    @app.get("/ready")
    def ready():
        try:
            db.check_ready()
        except Exception:
            app.logger.exception("Verificarea PostgreSQL a eșuat")
            return jsonify(status="not_ready", database="unavailable"), 503
        return jsonify(status="ready", database="ok")

    @app.get("/metrics")
    def metrics():
        return generate_latest(registry), 200, {"Content-Type": "text/plain; version=0.0.4; charset=utf-8"}

    @app.get("/api/targets")
    def get_targets():
        return jsonify(targets=db.list_targets())

    @app.post("/api/targets")
    def post_target():
        try:
            name, url = _validate_target(request.get_json(silent=True))
        except ValueError as error:
            return jsonify(error=str(error)), 400
        try:
            target = db.create_target(name, url)
        except db.TargetAlreadyExistsError as error:
            return jsonify(error=str(error)), 409
        targets_created.inc()
        response = jsonify(target)
        response.status_code = 201
        response.headers["Location"] = url_for("get_target_checks", target_id=target["id"])
        return response

    @app.get("/api/targets/<int:target_id>/checks")
    def get_target_checks(target_id: int):
        if db.get_target(target_id) is None:
            return jsonify(error="Ținta nu există"), 404
        raw_limit = request.args.get("limit", "50")
        try:
            limit = int(raw_limit)
        except ValueError:
            return jsonify(error="limit trebuie să fie un număr întreg"), 400
        if not 1 <= limit <= 200:
            return jsonify(error="limit trebuie să fie între 1 și 200"), 400
        return jsonify(target_id=target_id, checks=db.list_checks(target_id, limit))

    init_on_start = os.environ.get("PULSBOARD_INIT_DB", "true").lower() in {"1", "true", "yes"}
    if initialize_db and init_on_start:
        db.init_db()
    return app
