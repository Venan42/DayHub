from datetime import UTC, date, datetime
from decimal import Decimal
from types import SimpleNamespace
from unittest.mock import AsyncMock

import pytest
from beanie import PydanticObjectId
from litestar import Litestar
from litestar.exceptions import NotFoundException
from litestar.testing import TestClient

from app.modules.auth import dependencies as auth_dependencies
from app.modules.finance import controllers as finance_controllers
from app.modules.finance.controllers import FinanceController

USER_ID = PydanticObjectId("507f1f77bcf86cd799439011")
WALLET_ID = "507f1f77bcf86cd799439012"
PIGGY_BANK_ID = "507f1f77bcf86cd799439013"
CREDIT_CARD_ID = "507f1f77bcf86cd799439014"
SUBSCRIPTION_ID = "507f1f77bcf86cd799439015"
INVOICE_ID = "507f1f77bcf86cd799439016"

CREDIT_CARD_PAYLOAD = {
    "name": "Main card",
    "bank": "Example Bank",
    "limit": "1500.00",
    "closing_day": 10,
    "due_day": 20,
    "last_four": "1234",
    "expiration_date": "2028-12-31",
}
PIGGY_BANK_PAYLOAD = {
    "name": "Travel",
    "objective": "1000.00",
    "get_until": "2027-12-31T00:00:00Z",
    "stored": "100.00",
}
SUBSCRIPTION_PAYLOAD = {
    "brand_name": "Stream",
    "billing_cycle": "monthly",
    "amount": "12.99",
    "date_assigned": "2026-01-01T00:00:00Z",
    "is_active": True,
}

ROUTES = (
    (
        "create wallet",
        "POST",
        "/finance/create-wallet",
        {"name": "Cash", "balance": "20.00", "category": "cash"},
        201,
        "WalletRepository.create_wallet",
    ),
    (
        "search wallets",
        "GET",
        "/finance/wallets",
        None,
        200,
        "WalletRepository.search_wallet",
    ),
    (
        "search transactions",
        "GET",
        "/finance/transactions",
        None,
        200,
        "IncomeRepository.search_income",
    ),
    (
        "search credit cards",
        "GET",
        "/finance/credit-cards",
        None,
        200,
        "CreditCardRepository.search_credit_card",
    ),
    (
        "create credit card",
        "POST",
        "/finance/credit-cards",
        CREDIT_CARD_PAYLOAD,
        201,
        "CreditCardRepository.create_credit_card",
    ),
    (
        "update credit card",
        "PUT",
        f"/finance/credit-cards/{CREDIT_CARD_ID}",
        CREDIT_CARD_PAYLOAD,
        200,
        "CreditCardRepository.update_credit_card",
    ),
    (
        "delete credit card",
        "DELETE",
        f"/finance/credit-cards/{CREDIT_CARD_ID}",
        None,
        204,
        "CreditCardRepository.remove_credit_card",
    ),
    (
        "search credit card invoices",
        "GET",
        "/finance/credit-card-invoices",
        None,
        200,
        "CreditCardInvoiceRepository.search_credit_card_invoice",
    ),
    (
        "register credit card purchase",
        "POST",
        "/finance/credit-card-purchases",
        {
            "credit_card_id": CREDIT_CARD_ID,
            "qt_months": 2,
            "amount_per_installment": "15.00",
        },
        204,
        "FinanceServices.register_credit_card_purchase",
    ),
    (
        "pay credit card invoice",
        "POST",
        f"/finance/credit-card-invoices/{INVOICE_ID}/pay",
        {"wallet_id": WALLET_ID},
        200,
        "FinanceServices.pay_credit_card_invoice",
    ),
    (
        "search piggy banks",
        "GET",
        "/finance/piggy-banks",
        None,
        200,
        "PiggyBankRepository.search_piggy_bank",
    ),
    (
        "create piggy bank",
        "POST",
        "/finance/piggy-banks",
        PIGGY_BANK_PAYLOAD,
        201,
        "PiggyBankRepository.create_piggy_bank",
    ),
    (
        "update piggy bank",
        "PUT",
        f"/finance/piggy-banks/{PIGGY_BANK_ID}",
        PIGGY_BANK_PAYLOAD,
        200,
        "PiggyBankRepository.update_piggy_bank",
    ),
    (
        "delete piggy bank",
        "DELETE",
        f"/finance/piggy-banks/{PIGGY_BANK_ID}",
        None,
        204,
        "PiggyBankRepository.remove_piggy_bank",
    ),
    (
        "search subscriptions",
        "GET",
        "/finance/subscriptions",
        None,
        200,
        "SubscriptionRepository.search_subscription",
    ),
    (
        "create subscription",
        "POST",
        "/finance/subscriptions",
        SUBSCRIPTION_PAYLOAD,
        201,
        "SubscriptionRepository.create_subscription",
    ),
    (
        "update subscription",
        "PUT",
        f"/finance/subscriptions/{SUBSCRIPTION_ID}",
        SUBSCRIPTION_PAYLOAD,
        200,
        "SubscriptionRepository.update_subscription",
    ),
    (
        "delete subscription",
        "DELETE",
        f"/finance/subscriptions/{SUBSCRIPTION_ID}",
        None,
        204,
        "SubscriptionRepository.remove_subscription",
    ),
    (
        "add money",
        "POST",
        "/finance/add-money",
        {
            "wallet_id": WALLET_ID,
            "amount": "20.00",
            "money_from": "salary",
        },
        200,
        "FinanceServices.add_money",
    ),
    (
        "subtract money",
        "POST",
        "/finance/sub-money",
        {
            "wallet_id": WALLET_ID,
            "amount": "5.00",
            "money_to": "coffee",
        },
        200,
        "FinanceServices.sub_money",
    ),
    (
        "add money to piggy bank",
        "POST",
        "/finance/add-money-to-piggy-bank",
        {
            "piggy_bank_id": PIGGY_BANK_ID,
            "wallet_id": WALLET_ID,
            "amount": "5.00",
        },
        200,
        "FinanceServices.add_money_to_piggy_bank",
    ),
    (
        "get total money",
        "GET",
        "/finance/total-money",
        None,
        200,
        "FinanceServices.get_total_money",
    ),
    (
        "get monthly subscription total",
        "GET",
        "/finance/monthly-subscriptions",
        None,
        200,
        "FinanceServices.get_total_money_spent_monthly_by_subscriptions",
    ),
    (
        "get yearly subscription total",
        "GET",
        "/finance/yearly-subscriptions",
        None,
        200,
        "FinanceServices.get_total_money_spent_yearly_by_subscriptions",
    ),
    (
        "separate incomes",
        "POST",
        "/finance/separate-incomes",
        {"amount": "20.00", "money_from": "salary"},
        200,
        "FinanceServices.separate_incomes",
    ),
)


@pytest.fixture
def finance_mocks(monkeypatch):
    credit_card = SimpleNamespace(
        id=PydanticObjectId(CREDIT_CARD_ID),
        user_id=USER_ID,
        name="Main card",
        bank="Example Bank",
        limit=Decimal("1500.00"),
        closing_day=10,
        due_day=20,
        last_four="1234",
        expiration_date=date(2028, 12, 31),
    )
    piggy_bank = SimpleNamespace(
        id=PydanticObjectId(PIGGY_BANK_ID),
        user_id=USER_ID,
        name="Travel",
        objective=Decimal("1000.00"),
        get_until=datetime(2027, 12, 31, tzinfo=UTC),
        stored=Decimal("100.00"),
    )
    subscription = SimpleNamespace(
        id=PydanticObjectId(SUBSCRIPTION_ID),
        user_id=USER_ID,
        brand_name="Stream",
        billing_cycle="monthly",
        amount=Decimal("12.99"),
        date_assigned=datetime(2026, 1, 1, tzinfo=UTC),
        is_active=True,
    )
    wallet = SimpleNamespace(
        id=PydanticObjectId(WALLET_ID),
        user_id=USER_ID,
        name="Cash",
        balance=Decimal("20.00"),
        category="cash",
        bank=None,
    )
    income = SimpleNamespace(
        id=PydanticObjectId(),
        user_id=USER_ID,
        amount=Decimal("120.00"),
        money_from="salary",
        category="work",
        description="Monthly salary",
        date=datetime(2026, 1, 2, tzinfo=UTC),
    )
    outcome = SimpleNamespace(
        id=PydanticObjectId(),
        user_id=USER_ID,
        amount=Decimal("25.00"),
        money_to="groceries",
        category="food",
        description="Market",
        date=datetime(2026, 1, 3, tzinfo=UTC),
    )
    invoice = SimpleNamespace(
        id=PydanticObjectId(INVOICE_ID),
        user_id=USER_ID,
        credit_card_id=PydanticObjectId(CREDIT_CARD_ID),
        period_start=date(2026, 1, 1),
        period_end=date(2026, 1, 31),
        due_date=date(2026, 2, 10),
        amount=Decimal("75.00"),
        paid_at=datetime(2026, 2, 10, tzinfo=UTC),
    )

    calls = {}

    def install(repository, method, return_value=None):
        mock = AsyncMock(return_value=return_value)
        monkeypatch.setattr(repository, method, mock)
        calls[f"{repository.__name__}.{method}"] = mock

    install(finance_controllers.WalletRepository, "create_wallet", wallet)
    install(finance_controllers.WalletRepository, "search_wallet", [wallet])

    install(
        finance_controllers.CreditCardInvoiceRepository,
        "search_credit_card_invoice",
        [invoice],
    )
    install(
        finance_controllers.CreditCardInvoiceRepository,
        "get_credit_card_invoice",
        invoice,
    )
    install(finance_controllers.FinanceServices, "register_credit_card_purchase")
    install(finance_controllers.FinanceServices, "pay_credit_card_invoice")
    install(
        finance_controllers.CreditCardRepository,
        "search_credit_card",
        [credit_card],
    )
    install(
        finance_controllers.CreditCardRepository,
        "create_credit_card",
        credit_card,
    )
    install(finance_controllers.CreditCardRepository, "update_credit_card")
    install(
        finance_controllers.CreditCardRepository,
        "get_credit_card",
        credit_card,
    )
    install(finance_controllers.CreditCardRepository, "remove_credit_card")

    install(
        finance_controllers.PiggyBankRepository,
        "search_piggy_bank",
        [piggy_bank],
    )
    install(
        finance_controllers.PiggyBankRepository,
        "create_piggy_bank",
        piggy_bank,
    )
    install(finance_controllers.PiggyBankRepository, "update_piggy_bank")
    install(
        finance_controllers.PiggyBankRepository,
        "get_piggy_bank",
        piggy_bank,
    )
    install(finance_controllers.PiggyBankRepository, "remove_piggy_bank")

    install(
        finance_controllers.SubscriptionRepository,
        "search_subscription",
        [subscription],
    )
    install(
        finance_controllers.SubscriptionRepository,
        "create_subscription",
        subscription,
    )
    install(finance_controllers.SubscriptionRepository, "update_subscription")
    install(
        finance_controllers.SubscriptionRepository,
        "get_subscription",
        subscription,
    )
    install(finance_controllers.SubscriptionRepository, "remove_subscription")

    install(finance_controllers.IncomeRepository, "search_income", [income])
    install(finance_controllers.OutcomeRepository, "search_outcome", [outcome])
    install(finance_controllers.FinanceServices, "add_money")
    install(finance_controllers.FinanceServices, "sub_money")
    install(finance_controllers.FinanceServices, "add_money_to_piggy_bank")
    install(
        finance_controllers.FinanceServices,
        "get_total_money",
        Decimal("120.00"),
    )
    install(
        finance_controllers.FinanceServices,
        "get_total_money_spent_monthly_by_subscriptions",
        Decimal("12.99"),
    )
    install(
        finance_controllers.FinanceServices,
        "get_total_money_spent_yearly_by_subscriptions",
        Decimal("155.88"),
    )
    install(finance_controllers.FinanceServices, "separate_incomes")

    return calls


@pytest.fixture(scope="module")
def finance_app():
    return Litestar(route_handlers=[FinanceController])


@pytest.fixture
def finance_client(monkeypatch, finance_mocks, finance_app):
    monkeypatch.setattr(
        auth_dependencies,
        "decode_access_token",
        lambda _token: {"sub": str(USER_ID)},
    )
    monkeypatch.setattr(
        auth_dependencies.User,
        "get",
        AsyncMock(return_value=SimpleNamespace(id=USER_ID)),
    )

    with TestClient(app=finance_app) as test_client:
        yield test_client


def send_request(client, method, path, payload):
    request_options = {"headers": {"Authorization": "Bearer test-token"}}
    if payload is not None:
        request_options["json"] = payload
    return client.request(method, path, **request_options)


@pytest.mark.parametrize(
    "route_name,method,path,payload,expected_status,failing_call",
    ROUTES,
    ids=[route[0] for route in ROUTES],
)
def test_finance_routes_succeed(
    finance_client,
    finance_mocks,
    route_name,
    method,
    path,
    payload,
    expected_status,
    failing_call,
):
    response = send_request(finance_client, method, path, payload)

    assert response.status_code == expected_status, response.text
    finance_mocks[failing_call].assert_awaited_once()


@pytest.mark.parametrize(
    "route_name,method,path,payload,expected_status,failing_call",
    ROUTES,
    ids=[route[0] for route in ROUTES],
)
def test_finance_routes_return_error_when_operation_fails(
    finance_client,
    finance_mocks,
    route_name,
    method,
    path,
    payload,
    expected_status,
    failing_call,
):
    finance_mocks[failing_call].side_effect = NotFoundException(
        detail="Finance record not found"
    )

    response = send_request(finance_client, method, path, payload)

    assert response.status_code == 404, response.text
    finance_mocks[failing_call].assert_awaited_once()


def test_search_wallets_serializes_results(finance_client):
    response = send_request(finance_client, "GET", "/finance/wallets", None)

    assert response.status_code == 200
    assert response.json() == [
        {
            "id": WALLET_ID,
            "user_id": str(USER_ID),
            "name": "Cash",
            "balance": "20.00",
            "category": "cash",
            "bank": None,
        }
    ]


def test_transactions_are_merged_sorted_and_date_filtered(
    finance_client,
    finance_mocks,
):
    response = send_request(
        finance_client,
        "GET",
        "/finance/transactions"
        "?from_date=2026-01-01T00:00:00Z"
        "&to_date=2026-01-04T00:00:00Z",
        None,
    )

    assert response.status_code == 200, response.text
    transactions = response.json()
    assert [item["transaction_type"] for item in transactions] == [
        "outcome",
        "income",
    ]
    assert transactions[0]["counterparty"] == "groceries"
    assert transactions[1]["counterparty"] == "salary"
    finance_mocks["IncomeRepository.search_income"].assert_awaited_once_with(
        user_id=USER_ID,
        date_from=datetime(2026, 1, 1, tzinfo=UTC),
        date_to=datetime(2026, 1, 4, tzinfo=UTC),
    )
    finance_mocks["OutcomeRepository.search_outcome"].assert_awaited_once_with(
        user_id=USER_ID,
        date_from=datetime(2026, 1, 1, tzinfo=UTC),
        date_to=datetime(2026, 1, 4, tzinfo=UTC),
    )


def test_transactions_reject_reversed_date_range(finance_client, finance_mocks):
    response = send_request(
        finance_client,
        "GET",
        "/finance/transactions"
        "?from_date=2026-01-04T00:00:00Z"
        "&to_date=2026-01-01T00:00:00Z",
        None,
    )

    assert response.status_code == 400
    finance_mocks["IncomeRepository.search_income"].assert_not_awaited()
    finance_mocks["OutcomeRepository.search_outcome"].assert_not_awaited()


def test_search_credit_card_invoices_filters_and_serializes(
    finance_client,
    finance_mocks,
):
    response = send_request(
        finance_client,
        "GET",
        f"/finance/credit-card-invoices?credit_card_id={CREDIT_CARD_ID}&is_paid=true",
        None,
    )

    assert response.status_code == 200, response.text
    invoice = response.json()[0]
    assert invoice["id"] == INVOICE_ID
    assert invoice["credit_card_id"] == CREDIT_CARD_ID
    assert invoice["amount"] == "75.00"
    finance_mocks[
        "CreditCardInvoiceRepository.search_credit_card_invoice"
    ].assert_awaited_once_with(
        user_id=USER_ID,
        credit_card_id=PydanticObjectId(CREDIT_CARD_ID),
        is_paid=True,
    )
