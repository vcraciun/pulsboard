import requests

from app import worker


class FakeResponse:
    def __init__(self, status_code):
        self.status_code = status_code


class FakeSession:
    def __init__(self, response=None, error=None):
        self.response = response
        self.error = error
        self.calls = []

    def get(self, url, timeout):
        self.calls.append((url, timeout))
        if self.error:
            raise self.error
        return self.response


def test_successful_http_check():
    session = FakeSession(response=FakeResponse(204))
    result = worker.check_target(
        session, {"id": 1, "url": "https://example.com/health"}, timeout=2.5
    )
    assert result["ok"] is True
    assert result["status_code"] == 204
    assert result["error"] is None
    assert result["latency_ms"] >= 0
    assert session.calls == [("https://example.com/health", 2.5)]
    assert worker.TARGET_UP.labels(target_id="1")._value.get() == 1


def test_http_error_is_saved_as_failed_check():
    session = FakeSession(response=FakeResponse(503))
    result = worker.check_target(
        session, {"id": 2, "url": "https://example.com"}, timeout=1
    )
    assert result["ok"] is False
    assert result["status_code"] == 503
    assert result["error"] == "HTTP 503"
    assert worker.TARGET_UP.labels(target_id="2")._value.get() == 0


def test_network_error_does_not_escape_worker():
    session = FakeSession(error=requests.Timeout("timeout didactic"))
    result = worker.check_target(
        session, {"id": 3, "url": "https://example.com"}, timeout=1
    )
    assert result["ok"] is False
    assert result["status_code"] is None
    assert "timeout didactic" in result["error"]


def test_run_once_uses_database_functions_without_real_postgres(monkeypatch):
    targets = [{"id": 7, "url": "https://example.com"}]
    inserted = []
    monkeypatch.setattr(worker.db, "list_targets", lambda: targets)
    monkeypatch.setattr(worker.db, "insert_check", lambda **result: inserted.append(result))
    session = FakeSession(response=FakeResponse(200))

    assert worker.run_once(session, timeout=3) == 1
    assert len(inserted) == 1
    assert inserted[0]["target_id"] == 7
    assert inserted[0]["ok"] is True
