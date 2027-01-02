"""Testes de integração do diário (precisam do MongoDB de teste)."""

import os
from contextlib import asynccontextmanager
from uuid import uuid4

import pytest
from beanie import init_beanie
from litestar import Litestar
from litestar.testing import TestClient
from pymongo import AsyncMongoClient, MongoClient

from app.modules.auth.controllers import AuthController
from app.modules.auth.models import User
from app.modules.diary.controllers import DiaryController
from app.modules.diary.models import DiaryEntry
from tests.diary.test_importer import JPEG, PNG, make_zip

TEST_MONGO_URL = os.environ.get("TEST_MONGO_URL", "mongodb://localhost:27018")


@pytest.fixture
def database_name():
    return f"dayhub_diary_test_{uuid4().hex}"


@pytest.fixture
def client(database_name):
    @asynccontextmanager
    async def lifespan(_: Litestar):
        mongo = AsyncMongoClient(TEST_MONGO_URL)
        await init_beanie(
            database=mongo[database_name], document_models=[User, DiaryEntry]
        )
        yield
        await mongo.drop_database(database_name)
        await mongo.close()

    app = Litestar(
        route_handlers=[AuthController, DiaryController], lifespan=[lifespan]
    )
    with TestClient(app) as test_client:
        yield test_client


@pytest.fixture
def stored_images(database_name):
    def count() -> int:
        with MongoClient(TEST_MONGO_URL) as mongo:
            return mongo[database_name]["diary_images.files"].count_documents({})

    return count


def login(client, email="a@example.com"):
    response = client.post(
        "/auth/register",
        json={"name": "Test", "email": email, "password": "Str0ng!Password"},
    )
    assert response.status_code == 201, response.text
    return {"Authorization": f"Bearer {response.json()['access_token']}"}


def create(client, auth, date="2026-12-25", **fields):
    response = client.post(
        "/diary/entries", json={"date": date, **fields}, headers=auth
    )
    assert response.status_code == 201, response.text
    return response.json()


def upload(client, auth, data=PNG):
    response = client.post(
        "/diary/images", files={"data": ("foto.png", data)}, headers=auth
    )
    assert response.status_code == 201, response.text
    return response.json()


def import_zips(client, auth, *archives, **params):
    response = client.post(
        "/diary/import",
        files=[("data", (name, make_zip(files))) for name, files in archives],
        params=params,
        headers=auth,
    )
    assert response.status_code == 200, response.text
    return response.json()


def dates(client, auth, **params):
    response = client.get("/diary/entries", params=params, headers=auth)
    assert response.status_code == 200, response.text
    return [entry["date"] for entry in response.json()]


def test_requires_authentication(client):
    assert client.get("/diary/entries").status_code == 401


def test_entry_lifecycle(client):
    auth = login(client)
    entry = create(client, auth, emoji="🎅", content="# Natal")
    url = f"/diary/entries/{entry['id']}"
    assert client.get(url, headers=auth).json()["content"] == "# Natal"

    response = client.put(
        url, json={"date": "2025-12-25", "content": "novo"}, headers=auth
    )
    assert response.status_code == 200, response.text
    updated = client.get(url, headers=auth).json()
    assert (updated["date"], updated["content"]) == ("2025-12-25", "novo")
    assert updated["emoji"] is None

    assert client.delete(url, headers=auth).status_code == 204
    assert client.get(url, headers=auth).status_code == 404


def test_only_one_entry_per_date(client):
    auth = login(client)
    create(client, auth)
    other = create(client, auth, date="2026-12-26")
    payload = {"date": "2026-12-25"}
    assert client.post("/diary/entries", json=payload, headers=auth).status_code == 409
    response = client.put(f"/diary/entries/{other['id']}", json=payload, headers=auth)
    assert response.status_code == 409


def test_calendar_range_and_pagination(client):
    auth = login(client)
    for day in ("2026-11-30", "2026-12-01", "2026-12-31", "2027-01-01"):
        create(client, auth, date=day)
    december = dates(client, auth, from_date="2026-12-01", to_date="2026-12-31")
    assert december == ["2026-12-31", "2026-12-01"]
    assert dates(client, auth, limit=2, offset=1) == ["2026-12-31", "2026-12-01"]
    response = client.get("/diary/entries", params={"limit": 0}, headers=auth)
    assert response.status_code == 400


def test_search_ignores_accents_case_and_markdown(client):
    auth = login(client)
    create(client, auth, content="Almoço com a **Mãe** (top)")
    create(client, auth, date="2026-12-26", content="Treino")
    for term in ("mae almoco", "MÃE", "25/12", "(top)"):
        assert dates(client, auth, search=term) == ["2026-12-25"], term
    assert dates(client, auth, search=".*") == []

    entry_id = client.get("/diary/entries", headers=auth).json()[0]["id"]
    client.put(
        f"/diary/entries/{entry_id}",
        json={"date": "2026-12-26", "content": "Corrida"},
        headers=auth,
    )
    assert dates(client, auth, search="treino") == []
    assert dates(client, auth, search="corrida") == ["2026-12-26"]


def test_users_cannot_see_each_other(client):
    owner, other = login(client), login(client, "b@example.com")
    image = upload(client, owner)
    entry = create(client, owner, cover_image_id=image["id"])
    url = f"/diary/entries/{entry['id']}"

    assert dates(client, other) == []
    assert client.get(url, headers=other).status_code == 404
    assert client.delete(url, headers=other).status_code == 404
    assert client.get(image["url"], headers=other).status_code == 404
    response = client.post(
        "/diary/entries",
        json={"date": "2026-12-25", "cover_image_id": image["id"]},
        headers=other,
    )
    assert response.status_code == 404


def test_image_upload_and_download(client):
    auth = login(client)
    response = client.get(upload(client, auth)["url"], headers=auth)
    assert response.content == PNG
    assert response.headers["content-type"] == "image/png"

    response = client.post(
        "/diary/images", files={"data": ("foto.png", b"<svg/>")}, headers=auth
    )
    assert response.status_code == 400
    assert client.get("/diary/images/invalid", headers=auth).status_code == 404


def test_accepts_photos_larger_than_the_default_limit(client):
    photo = JPEG + b"0" * (12 * 1024 * 1024)
    upload(client, login(client), photo)


def test_deleting_an_entry_keeps_images_used_elsewhere(client, stored_images):
    auth = login(client)
    shared, own, cover = (upload(client, auth) for _ in range(3))
    entry = create(
        client,
        auth,
        cover_image_id=cover["id"],
        content=f"![]({shared['url']}) ![]({own['url']})",
    )
    create(client, auth, date="2026-12-26", content=f"![]({shared['url']})")

    client.delete(f"/diary/entries/{entry['id']}", headers=auth)
    assert client.get(shared["url"], headers=auth).status_code == 200
    assert stored_images() == 1


def test_import(client, stored_images):
    auth = login(client)
    natal = (
        "nota1.zip",
        {"dia.md": "25/12\nantes\n![](img_001.jpg)\ndepois", "img_001.jpg": JPEG},
    )
    result = import_zips(
        client,
        auth,
        natal,
        ("nota2.zip", {"dia.md": "01/01/2027\nAno novo"}),
        ("nota3.zip", {"dia.md": "sem data"}),
    )
    assert (result["imported"], result["skipped"], result["failed"]) == (2, 0, 1)
    assert dates(client, auth) == ["2027-01-01", "2026-12-25"]

    entry_id = result["items"][0]["entry_id"]
    entry = client.get(f"/diary/entries/{entry_id}", headers=auth).json()
    url = f"/diary/images/{entry['cover_image_id']}"
    assert entry["content"] == f"antes\n![]({url})\ndepois"
    assert client.get(url, headers=auth).content == JPEG

    # Repetir a importação não duplica nem sobrescreve nada.
    again = import_zips(client, auth, natal)
    assert (again["imported"], again["skipped"]) == (0, 1)
    assert stored_images() == 1


def test_import_default_year_and_oversized_text(client, stored_images):
    auth = login(client)
    import_zips(client, auth, ("a.zip", {"dia.md": "25/12\nx"}), default_year=2024)
    assert dates(client, auth) == ["2024-12-25"]

    huge = {"dia.md": "26/12\n" + "x" * 500_001, "img_001.jpg": JPEG}
    assert import_zips(client, auth, ("b.zip", huge))["failed"] == 1
    assert stored_images() == 0


def test_application_schema_includes_the_diary():
    from app.main import app

    with_routes = app.openapi_schema.to_schema()["paths"]
    assert "/diary/entries" in with_routes
    assert "/diary/import" in with_routes
