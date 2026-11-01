"""Worker care verifică periodic țintele și expune metrici pe portul 8001."""

from __future__ import annotations

import logging
import os
import signal
import threading
import time
from typing import Any

import psycopg
import requests
from prometheus_client import REGISTRY, Counter, Gauge, Histogram, start_http_server

from . import db

LOGGER = logging.getLogger("pulsboard.worker")
CHECKS = Counter(
    "pulsboard_worker_checks_total",
    "Verificări efectuate de worker",
    ["target_id", "result"],
    registry=REGISTRY,
)
CHECK_LATENCY = Histogram(
    "pulsboard_worker_check_duration_seconds",
    "Durata verificărilor HTTP",
    ["target_id"],
    registry=REGISTRY,
)
TARGETS_CHECKED = Gauge(
    "pulsboard_worker_targets_checked",
    "Numărul de ținte din ultima iterație",
    registry=REGISTRY,
)
TARGET_UP = Gauge(
    "pulsboard_worker_target_up",
    "Starea ultimei verificări: 1 succes, 0 eșec",
    ["target_id"],
    registry=REGISTRY,
)
LAST_SUCCESS = Gauge(
    "pulsboard_worker_last_success_timestamp_seconds",
    "Momentul ultimei iterații finalizate cu succes",
    registry=REGISTRY,
)


def check_target(
    session: requests.Session, target: dict[str, Any], timeout: float
) -> dict[str, Any]:
    """Execută o singură verificare; nu deschide conexiuni la baza de date."""
    started = time.perf_counter()
    status_code: int | None = None
    error: str | None = None
    try:
        response = session.get(target["url"], timeout=timeout)
        status_code = response.status_code
        ok = 200 <= status_code < 400
        if not ok:
            error = f"HTTP {status_code}"
    except requests.RequestException as exception:
        ok = False
        error = str(exception)[:1000]
    latency_ms = (time.perf_counter() - started) * 1000
    result = "success" if ok else "failure"
    target_id = str(target["id"])
    CHECKS.labels(target_id=target_id, result=result).inc()
    CHECK_LATENCY.labels(target_id=target_id).observe(latency_ms / 1000)
    TARGET_UP.labels(target_id=target_id).set(1 if ok else 0)
    return {
        "target_id": target["id"],
        "ok": ok,
        "status_code": status_code,
        "latency_ms": latency_ms,
        "error": error,
    }


def run_once(session: requests.Session, timeout: float) -> int:
    targets = db.list_targets()
    TARGETS_CHECKED.set(len(targets))
    for target in targets:
        result = check_target(session, target, timeout)
        try:
            db.insert_check(**result)
        except psycopg.Error:
            LOGGER.exception("Nu pot salva rezultatul pentru ținta %s", target["id"])
    LAST_SUCCESS.set_to_current_time()
    return len(targets)


def main() -> None:
    logging.basicConfig(
        level=os.environ.get("LOG_LEVEL", "INFO"),
        format="%(asctime)s %(levelname)s %(name)s %(message)s",
    )
    interval = max(1.0, float(os.environ.get("CHECK_INTERVAL_SECONDS", "30")))
    timeout = max(0.1, float(os.environ.get("CHECK_TIMEOUT_SECONDS", "5")))
    metrics_port = int(os.environ.get("WORKER_METRICS_PORT", "8001"))
    stopping = threading.Event()

    def request_stop(signum, _frame) -> None:
        LOGGER.info("Semnal %s primit; opresc workerul", signum)
        stopping.set()

    signal.signal(signal.SIGTERM, request_stop)
    signal.signal(signal.SIGINT, request_stop)
    start_http_server(metrics_port, addr="0.0.0.0", registry=REGISTRY)
    LOGGER.info("Metricile workerului sunt disponibile pe portul %s", metrics_port)

    while not stopping.is_set():
        try:
            db.init_db()
            break
        except psycopg.Error:
            LOGGER.exception("PostgreSQL nu este disponibil; reîncerc")
            stopping.wait(5)

    with requests.Session() as session:
        session.headers["User-Agent"] = "PulseBoard-Worker/1.0"
        while not stopping.is_set():
            started = time.monotonic()
            try:
                count = run_once(session, timeout)
                LOGGER.info("Iterație finalizată: %s ținte verificate", count)
            except psycopg.Error:
                LOGGER.exception("Iterația a eșuat din cauza PostgreSQL")
            remaining = max(0.0, interval - (time.monotonic() - started))
            stopping.wait(remaining)


if __name__ == "__main__":
    main()
