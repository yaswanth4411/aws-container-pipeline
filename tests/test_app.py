import pytest

from app.main import create_app


@pytest.fixture
def client(monkeypatch):
    monkeypatch.setenv("APP_VERSION", "abc123def4567890")
    return create_app().test_client()


def test_health_is_ok(client):
    response = client.get("/health")
    assert response.status_code == 200
    assert response.get_json() == {"status": "ok"}


def test_version_reports_the_full_build(client):
    assert client.get("/version").get_json() == {"version": "abc123def4567890"}


def test_home_page_shows_the_short_version(client):
    response = client.get("/")
    assert response.status_code == 200
    assert b"abc123def456<" in response.data


def test_unknown_page_is_404(client):
    assert client.get("/nope").status_code == 404
