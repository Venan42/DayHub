import os
from datetime import UTC, datetime
from decimal import Decimal
from uuid import uuid4

import pytest
import pytest_asyncio
from beanie import PydanticObjectId, init_beanie
from bson import ObjectId
from pydantic import ValidationError
from pymongo import AsyncMongoClient

from app.modules.finance.exceptions import ObjectNotFoundError
from app.modules.finance.models import (
    CreditCard,
    CreditCardInvoice,
    Income,
    Outcome,
    PiggyBank,
    Subscription,
    Wallet,
)
from app.modules.finance.repositories.credit_card_invoice_repository import (
    CreditCardInvoiceRepository,
)
from app.modules.finance.repositories.income_repository import IncomeRepository
from app.modules.finance.repositories.outcome_repository import OutcomeRepository
from app.modules.finance.repositories.piggy_bank_repository import PiggyBankRepository
from app.modules.finance.repositories.subscription_repository import (
    SubscriptionRepository,
)
from app.modules.finance.repositories.wallet_repository import WalletRepository

TEST_MONGO_URL = os.environ.get("TEST_MONGO_URL", "mongodb://localhost:27018")


@pytest_asyncio.fixture
async def finance_db():
    client = AsyncMongoClient(TEST_MONGO_URL)
    database_name = f"dayhub_finance_test_{uuid4().hex}"

    try:
        database = client[database_name]
        await init_beanie(
            database=database,
            document_models=[
                CreditCard,
                CreditCardInvoice,
                Income,
                Outcome,
                PiggyBank,
                Subscription,
                Wallet,
            ],
        )
        yield database
    finally:
        await client.drop_database(database_name)
        await client.close()


@pytest.mark.asyncio
async def test_search_repositories_scope_user_and_and_supplied_filters(finance_db):
    user_id = PydanticObjectId(str(ObjectId()))
    other_user_id = PydanticObjectId(str(ObjectId()))
    date = datetime(2026, 1, 1, tzinfo=UTC)

    matching_wallet = await WalletRepository.create_wallet(
        user_id, Decimal(20), "bank", bank="Example Bank", name="main"
    )
    await WalletRepository.create_wallet(
        user_id, Decimal(20), "bank", bank="Other Bank", name="other"
    )
    await WalletRepository.create_wallet(
        other_user_id, Decimal(20), "bank", bank="Example Bank", name="foreign"
    )

    matching_income = await IncomeRepository.create_income(
        user_id, Decimal(100), "salary", date
    )
    gift_income = await IncomeRepository.create_income(
        user_id, Decimal(100), "gift", date
    )
    income_before = await IncomeRepository.create_income(
        user_id, Decimal(10), "before", datetime(2025, 12, 31, tzinfo=UTC)
    )
    income_after = await IncomeRepository.create_income(
        user_id, Decimal(10), "after", datetime(2026, 1, 2, tzinfo=UTC)
    )
    await IncomeRepository.create_income(other_user_id, Decimal(100), "salary", date)

    matching_outcome = await OutcomeRepository.create_outcome(
        user_id, Decimal(25), "rent", date
    )
    await OutcomeRepository.create_outcome(user_id, Decimal(25), "utilities", date)
    outcome_before = await OutcomeRepository.create_outcome(
        user_id, Decimal(5), "before", datetime(2025, 12, 31, tzinfo=UTC)
    )
    outcome_after = await OutcomeRepository.create_outcome(
        user_id, Decimal(5), "after", datetime(2026, 1, 2, tzinfo=UTC)
    )
    await OutcomeRepository.create_outcome(other_user_id, Decimal(25), "rent", date)

    credit_card_id = PydanticObjectId(str(ObjectId()))
    paid_invoice = await CreditCardInvoiceRepository.create_credit_card_invoice(
        user_id,
        credit_card_id,
        datetime(2026, 1, 1, tzinfo=UTC).date(),
        datetime(2026, 1, 31, tzinfo=UTC).date(),
        datetime(2026, 2, 10, tzinfo=UTC).date(),
        Decimal(25),
        datetime(2026, 2, 10, tzinfo=UTC),
    )
    unpaid_invoice = await CreditCardInvoiceRepository.create_credit_card_invoice(
        user_id,
        credit_card_id,
        datetime(2026, 2, 1, tzinfo=UTC).date(),
        datetime(2026, 2, 28, tzinfo=UTC).date(),
        datetime(2026, 3, 10, tzinfo=UTC).date(),
        Decimal(30),
    )
    await CreditCardInvoiceRepository.create_credit_card_invoice(
        other_user_id,
        credit_card_id,
        datetime(2026, 2, 1, tzinfo=UTC).date(),
        datetime(2026, 2, 28, tzinfo=UTC).date(),
        datetime(2026, 3, 10, tzinfo=UTC).date(),
        Decimal(30),
    )

    matching_piggy_bank = await PiggyBankRepository.create_piggy_bank(
        user_id, "trip", Decimal(5)
    )
    await PiggyBankRepository.create_piggy_bank(user_id, "car", Decimal(5))
    await PiggyBankRepository.create_piggy_bank(other_user_id, "trip", Decimal(5))

    matching_subscription = await SubscriptionRepository.create_subscription(
        user_id, "Stream", Decimal(12), "monthly", date, is_active=False
    )
    await SubscriptionRepository.create_subscription(
        user_id, "Cloud", Decimal(12), "monthly", date, is_active=True
    )
    await SubscriptionRepository.create_subscription(
        other_user_id, "Stream", Decimal(12), "monthly", date, is_active=False
    )

    assert [
        item.id
        for item in await WalletRepository.search_wallet(
            user_id, category="bank", bank="Example Bank"
        )
    ] == [matching_wallet.id]
    assert [
        item.id
        for item in await IncomeRepository.search_income(
            user_id, amount=Decimal(100), money_from="salary"
        )
    ] == [matching_income.id]
    incomes_in_range = await IncomeRepository.search_income(
        user_id,
        date_from=datetime(2026, 1, 1, tzinfo=UTC),
        date_to=datetime(2026, 1, 1, 23, 59, 59, tzinfo=UTC),
    )
    income_ids_in_range = {item.id for item in incomes_in_range}
    assert income_ids_in_range == {matching_income.id, gift_income.id}
    assert income_before.id not in income_ids_in_range
    assert income_after.id not in income_ids_in_range
    assert [
        item.id
        for item in await OutcomeRepository.search_outcome(
            user_id, amount=Decimal(25), money_to="rent"
        )
    ] == [matching_outcome.id]
    matching_outcomes_in_range = await OutcomeRepository.search_outcome(
        user_id,
        date_from=datetime(2026, 1, 1, tzinfo=UTC),
        date_to=datetime(2026, 1, 1, 23, 59, 59, tzinfo=UTC),
    )
    assert matching_outcome.id in {item.id for item in matching_outcomes_in_range}
    assert outcome_before.id not in {item.id for item in matching_outcomes_in_range}
    assert outcome_after.id not in {item.id for item in matching_outcomes_in_range}
    assert [
        item.id
        for item in await CreditCardInvoiceRepository.search_credit_card_invoice(
            user_id,
            credit_card_id=credit_card_id,
            is_paid=False,
        )
    ] == [unpaid_invoice.id]
    assert [
        item.id
        for item in await CreditCardInvoiceRepository.search_credit_card_invoice(
            user_id,
            credit_card_id=credit_card_id,
            is_paid=True,
        )
    ] == [paid_invoice.id]
    assert [
        item.id
        for item in await PiggyBankRepository.search_piggy_bank(
            user_id, name="trip", stored=Decimal(5)
        )
    ] == [matching_piggy_bank.id]
    assert [
        item.id
        for item in await SubscriptionRepository.search_subscription(
            user_id, brand_name="Stream", is_active=False
        )
    ] == [matching_subscription.id]


@pytest.mark.asyncio
async def test_wallet_repository_validates_update_and_scopes_get(finance_db):
    user_id = PydanticObjectId(str(ObjectId()))
    other_user_id = PydanticObjectId(str(ObjectId()))
    wallet = await WalletRepository.create_wallet(user_id, Decimal(10), "cash")

    with pytest.raises(ValidationError):
        await WalletRepository.update_wallet(
            wallet.id, user_id, Decimal(12), "bank", None, "main"
        )

    with pytest.raises(ObjectNotFoundError):
        await WalletRepository.get_wallet(wallet.id, other_user_id)
