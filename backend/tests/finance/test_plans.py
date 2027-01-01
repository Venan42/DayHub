"""Testes de integração do planejamento (precisam do MongoDB de teste)."""

import os
from contextlib import asynccontextmanager
from decimal import Decimal
from uuid import uuid4

import pytest
from beanie import init_beanie
from litestar import Litestar
from litestar.testing import TestClient
from pymongo import AsyncMongoClient

from app.modules.auth.controllers import AuthController
from app.modules.auth.models import User
from app.modules.finance.allocation import split_amount
from app.modules.finance.controllers import FinanceController
from app.modules.finance.models import (
    Income,
    Outcome,
    Plan,
    PlanItem,
    Subscription,
    Wallet,
)
from app.modules.finance.repositories import OutcomeRepository

TEST_MONGO_URL = os.environ.get("TEST_MONGO_URL", "mongodb://localhost:27018")


@asynccontextmanager
async def lifespan(_: Litestar):
    client = AsyncMongoClient(TEST_MONGO_URL)
    name = f"dayhub_plan_test_{uuid4().hex}"
    await init_beanie(
        database=client[name],
        document_models=[User, Wallet, Income, Outcome, Plan, PlanItem, Subscription],
    )
    yield
    await client.drop_database(name)
    await client.close()


@pytest.fixture
def client():
    app = Litestar(
        route_handlers=[AuthController, FinanceController],
        lifespan=[lifespan],
    )
    with TestClient(app) as test_client:
        yield test_client


def login(client, email="a@example.com"):
    response = client.post(
        "/auth/register",
        json={"name": "Test", "email": email, "password": "Str0ng!Password"},
    )
    assert response.status_code == 201, response.text
    return {"Authorization": f"Bearer {response.json()['access_token']}"}


def make_wallet(client, auth, balance="100.00"):
    response = client.post(
        "/finance/create-wallet",
        json={"name": "Cash", "balance": balance, "category": "cash"},
        headers=auth,
    )
    return response.json()["id"]


def make_item(client, auth, amount="30.50"):
    plan = client.post(
        "/finance/plans",
        json={"year": 2027, "month": 1, "expected_amount": "500.00"},
        headers=auth,
    ).json()
    item = client.post(
        f"/finance/plans/{plan['id']}/items",
        json={"description": "Internet", "amount": amount, "bucket": "essential"},
        headers=auth,
    ).json()
    return plan["id"], item["id"]


def balance(client, auth):
    return client.get("/finance/wallets", headers=auth).json()[0]["balance"]


def outcomes(client, auth):
    rows = client.get("/finance/transactions", headers=auth).json()
    return [row for row in rows if row["transaction_type"] == "outcome"]


def pay(client, auth, item_id, wallet_id):
    return client.post(
        f"/finance/plan-items/{item_id}/pay",
        json={"wallet_id": wallet_id},
        headers=auth,
    )


def unpay(client, auth, item_id):
    return client.post(f"/finance/plan-items/{item_id}/unpay", headers=auth)


def test_pay_and_unpay(client):
    auth = login(client)
    wallet_id = make_wallet(client, auth)
    plan_id, item_id = make_item(client, auth)

    paid = pay(client, auth, item_id, wallet_id)
    assert paid.status_code == 200, paid.text
    assert paid.json()["paid"] is True
    assert balance(client, auth) == "69.50"
    [outcome] = outcomes(client, auth)
    assert outcome["id"] == paid.json()["outcome_id"]
    assert outcome["category"] == "Plano"
    assert outcome["counterparty"] == "Internet"
    plan = client.get(f"/finance/plans/{plan_id}", headers=auth).json()
    assert (plan["paid_total"], plan["available"]) == ("30.50", "369.50")

    assert pay(client, auth, item_id, wallet_id).status_code == 409
    assert balance(client, auth) == "69.50"

    undone = unpay(client, auth, item_id)
    assert undone.json()["paid"] is False
    assert undone.json()["outcome_id"] is None
    assert balance(client, auth) == "100.00"
    assert outcomes(client, auth) == []
    assert unpay(client, auth, item_id).status_code == 409
    assert balance(client, auth) == "100.00"


def test_insufficient_balance_changes_nothing(client):
    auth = login(client)
    wallet_id = make_wallet(client, auth, "10.00")
    plan_id, item_id = make_item(client, auth)

    assert pay(client, auth, item_id, wallet_id).status_code == 409
    assert balance(client, auth) == "10.00"
    assert outcomes(client, auth) == []
    plan = client.get(f"/finance/plans/{plan_id}", headers=auth).json()
    assert plan["items"][0]["paid"] is False


def test_failure_creating_outcome_is_rolled_back(client, monkeypatch):
    auth = login(client)
    wallet_id = make_wallet(client, auth)
    plan_id, item_id = make_item(client, auth)

    async def fail(**_):
        raise RuntimeError("database down")

    monkeypatch.setattr(OutcomeRepository, "create_outcome", fail)
    assert pay(client, auth, item_id, wallet_id).status_code == 500
    assert balance(client, auth) == "100.00"
    plan = client.get(f"/finance/plans/{plan_id}", headers=auth).json()
    assert plan["items"][0]["paid"] is False


def test_paid_items_are_protected(client):
    auth = login(client)
    wallet_id = make_wallet(client, auth)
    plan_id, item_id = make_item(client, auth)
    pay(client, auth, item_id, wallet_id)
    url = f"/finance/plan-items/{item_id}"
    data = {"description": "Other", "amount": "1.00", "bucket": "personal"}

    assert client.put(url, json=data, headers=auth).status_code == 409
    assert client.delete(url, headers=auth).status_code == 409
    assert client.delete(f"/finance/plans/{plan_id}", headers=auth).status_code == 409

    unpay(client, auth, item_id)
    assert client.put(url, json=data, headers=auth).json()["amount"] == "1.00"
    assert client.delete(f"/finance/plans/{plan_id}", headers=auth).status_code == 204
    assert client.get("/finance/plans", headers=auth).json() == []


def test_validation_and_duplicates(client):
    auth = login(client)
    body = {"year": 2027, "month": 1, "expected_amount": "500.00"}
    assert client.post("/finance/plans", json=body, headers=auth).status_code == 201
    assert client.post("/finance/plans", json=body, headers=auth).status_code == 409
    for change in ({"month": 0}, {"month": 13}, {"expected_amount": "-1"}):
        response = client.post("/finance/plans", json=body | change, headers=auth)
        assert response.status_code == 400
    assert client.get("/finance/plans/invalid", headers=auth).status_code == 404


def test_users_cannot_access_each_others_plans(client):
    owner = login(client)
    other = login(client, "b@example.com")
    wallet_id = make_wallet(client, owner)
    other_wallet = make_wallet(client, other)
    plan_id, item_id = make_item(client, owner)

    assert client.get(f"/finance/plans/{plan_id}", headers=other).status_code == 404
    assert pay(client, other, item_id, other_wallet).status_code == 404
    assert pay(client, owner, item_id, other_wallet).status_code == 404
    assert pay(client, owner, item_id, wallet_id).status_code == 200
    assert unpay(client, other, item_id).status_code == 404


def test_plan_follows_income_split(client):
    auth = login(client)
    plan_id, item_id = make_item(client, auth)

    plan = client.get(f"/finance/plans/{plan_id}", headers=auth).json()
    assert plan["essential"] == {
        "limit": "250.00",
        "planned": "30.50",
        "paid": "0",
        "available": "219.50",
    }
    assert plan["personal"]["limit"] == "150.00"
    assert plan["reserve_amount"] == "100.00"

    # Sem a carteira do grupo, o plano não cria nada.
    url = f"/finance/plan-items/{item_id}/pay"
    assert client.post(url, json={}, headers=auth).status_code == 409
    assert client.get("/finance/wallets", headers=auth).json() == []

    wallet = client.post(
        "/finance/create-wallet",
        json={"name": "essencial", "balance": "50.00", "category": "cash"},
        headers=auth,
    ).json()
    paid = client.post(url, json={}, headers=auth)
    assert paid.json()["wallet_id"] == wallet["id"]
    assert balance(client, auth) == "19.50"


def test_monthly_subscriptions_are_individual_plan_items(client):
    auth = login(client)
    for brand, amount in (("Netflix", "19.99"), ("YouTube", "24.99")):
        response = client.post(
            "/finance/subscriptions",
            json={
                "brand_name": brand,
                "billing_cycle": "monthly",
                "amount": amount,
                "date_assigned": "2027-01-01T00:00:00Z",
            },
            headers=auth,
        )
        assert response.status_code == 201, response.text

    plan = client.post(
        "/finance/plans",
        json={"year": 2027, "month": 1, "expected_amount": "1000.00"},
        headers=auth,
    ).json()
    subscriptions = [
        item for item in plan["items"] if item["subscription_id"] is not None
    ]
    assert {(item["description"], item["amount"]) for item in subscriptions} == {
        ("Netflix", "19.99"),
        ("YouTube", "24.99"),
    }
    assert {item["bucket"] for item in subscriptions} == {"personal"}

    reloaded = client.get(f"/finance/plans/{plan['id']}", headers=auth).json()
    reloaded_subscriptions = [
        item for item in reloaded["items"] if item["subscription_id"] is not None
    ]
    assert len(reloaded_subscriptions) == 2
    assert {item["bucket"] for item in reloaded_subscriptions} == {"personal"}


def test_marking_item_already_paid_does_not_debit_a_wallet(client):
    auth = login(client)
    plan_id, item_id = make_item(client, auth)

    paid = client.post(
        f"/finance/plan-items/{item_id}/pay",
        json={"already_paid": True},
        headers=auth,
    )
    assert paid.status_code == 200, paid.text
    assert paid.json()["paid"] is True
    assert paid.json()["paid_without_wallet"] is True
    assert paid.json()["wallet_id"] is None
    assert paid.json()["outcome_id"] is None
    assert client.get("/finance/wallets", headers=auth).json() == []
    assert outcomes(client, auth) == []
    assert (
        client.get(f"/finance/plans/{plan_id}", headers=auth).json()["paid_total"]
        == "30.50"
    )

    assert unpay(client, auth, item_id).json()["paid_without_wallet"] is False
    assert client.get("/finance/wallets", headers=auth).json() == []


@pytest.mark.parametrize("amount", ["100.00", "0.01", "999.99"])
def test_split_amount_keeps_every_cent(amount):
    assert sum(split_amount(Decimal(amount))) == Decimal(amount)
