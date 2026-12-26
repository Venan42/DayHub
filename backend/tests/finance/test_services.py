from datetime import UTC, date, datetime, timedelta
from decimal import Decimal
from types import SimpleNamespace
from unittest.mock import AsyncMock, patch

import pytest
from beanie import PydanticObjectId

from app.modules.finance.repositories import (
    CreditCardInvoiceRepository,
    CreditCardRepository,
    IncomeRepository,
    PiggyBankRepository,
    WalletRepository,
)
from app.modules.finance.services import FinanceServices


@pytest.mark.asyncio
async def test_register_credit_card_purchase_updates_current_and_creates_next_invoice():
    user_id = PydanticObjectId()
    credit_card_id = PydanticObjectId()
    today = datetime.now(UTC).date()
    current_invoice = SimpleNamespace(
        id=PydanticObjectId(),
        credit_card_id=credit_card_id,
        period_start=date(today.year, today.month, 1),
        period_end=today + timedelta(days=1),
        due_date=today + timedelta(days=10),
        amount=Decimal(20),
        paid_at=None,
    )
    credit_card = SimpleNamespace(limit=Decimal(100))

    with (
        patch.object(
            CreditCardRepository,
            "get_credit_card",
            new_callable=AsyncMock,
            return_value=credit_card,
        ),
        patch.object(
            CreditCardInvoiceRepository,
            "get_credit_card_invoice_by_due_month",
            new_callable=AsyncMock,
            return_value=current_invoice,
        ),
        patch.object(
            CreditCardInvoiceRepository,
            "search_credit_card_invoice",
            new_callable=AsyncMock,
            return_value=[current_invoice],
        ),
        patch.object(
            CreditCardInvoiceRepository,
            "update_credit_card_invoice",
            new_callable=AsyncMock,
        ) as update_invoice,
        patch.object(
            CreditCardInvoiceRepository,
            "create_credit_card_invoice",
            new_callable=AsyncMock,
        ) as create_invoice,
    ):
        await FinanceServices.register_credit_card_purchase(
            user_id=user_id,
            credit_card_id=credit_card_id,
            qt_months=2,
            amount_per_installment=Decimal(15),
        )

    update_invoice.assert_awaited_once()
    assert update_invoice.await_args.kwargs["amount"] == Decimal(35)
    create_invoice.assert_awaited_once()
    assert create_invoice.await_args.kwargs["amount"] == Decimal(15)


@pytest.mark.asyncio
async def test_register_credit_card_purchase_rejects_exceeding_limit():
    user_id = PydanticObjectId()
    credit_card_id = PydanticObjectId()
    today = datetime.now(UTC).date()
    current_invoice = SimpleNamespace(
        id=PydanticObjectId(),
        period_start=date(today.year, today.month, 1),
        period_end=today + timedelta(days=1),
        due_date=today + timedelta(days=10),
        amount=Decimal(20),
        paid_at=None,
    )

    with (
        patch.object(
            CreditCardRepository,
            "get_credit_card",
            new_callable=AsyncMock,
            return_value=SimpleNamespace(limit=Decimal(49)),
        ),
        patch.object(
            CreditCardInvoiceRepository,
            "get_credit_card_invoice_by_due_month",
            new_callable=AsyncMock,
            return_value=current_invoice,
        ),
        patch.object(
            CreditCardInvoiceRepository,
            "search_credit_card_invoice",
            new_callable=AsyncMock,
            return_value=[current_invoice],
        ),
        patch.object(
            CreditCardInvoiceRepository,
            "update_credit_card_invoice",
            new_callable=AsyncMock,
        ) as update_invoice,
        pytest.raises(ValueError, match="Insufficient credit limit"),
    ):
        await FinanceServices.register_credit_card_purchase(
            user_id=user_id,
            credit_card_id=credit_card_id,
            qt_months=2,
            amount_per_installment=Decimal(15),
        )

    update_invoice.assert_not_awaited()


@pytest.mark.asyncio
async def test_get_current_month_credit_card_invoice_uses_current_due_month():
    user_id = PydanticObjectId()
    credit_card_id = PydanticObjectId()
    invoice = SimpleNamespace(id=PydanticObjectId())
    current_date = datetime.now(UTC).date()

    with patch.object(
        CreditCardInvoiceRepository,
        "get_credit_card_invoice_by_due_month",
        new_callable=AsyncMock,
        return_value=invoice,
    ) as get_invoice:
        result = await FinanceServices.get_current_month_credit_card_invoice(
            user_id=user_id,
            credit_card_id=credit_card_id,
        )

    assert result is invoice
    get_invoice.assert_awaited_once_with(
        user_id=user_id,
        credit_card_id=credit_card_id,
        year=current_date.year,
        month=current_date.month,
    )


@pytest.mark.asyncio
async def test_separate_incomes_allocates_full_income_once():
    user_id = PydanticObjectId()

    def create_wallet(**kwargs):
        return SimpleNamespace(id=PydanticObjectId(), **kwargs)

    essential_wallet = SimpleNamespace(
        id=PydanticObjectId(),
        name="essencial",
        balance=Decimal(0),
        category="cash",
        bank=None,
    )
    personal_wallet = SimpleNamespace(
        id=PydanticObjectId(),
        name="personal",
        balance=Decimal(0),
        category="cash",
        bank=None,
    )
    reserve_piggy_bank = SimpleNamespace(id=PydanticObjectId())

    with (
        patch.object(
            WalletRepository, "search_wallet", new_callable=AsyncMock, return_value=[]
        ),
        patch.object(
            WalletRepository,
            "create_wallet",
            new_callable=AsyncMock,
            side_effect=[essential_wallet, personal_wallet],
        ),
        patch.object(
            WalletRepository, "update_wallet", new_callable=AsyncMock
        ) as update_wallet,
        patch.object(
            PiggyBankRepository,
            "search_piggy_bank",
            new_callable=AsyncMock,
            return_value=[],
        ),
        patch.object(
            PiggyBankRepository,
            "create_piggy_bank",
            new_callable=AsyncMock,
            return_value=reserve_piggy_bank,
        ),
        patch.object(
            IncomeRepository, "create_income", new_callable=AsyncMock
        ) as create_income,
        patch.object(
            FinanceServices, "add_money_to_piggy_bank", new_callable=AsyncMock
        ) as add_to_piggy_bank,
    ):
        await FinanceServices.separate_incomes(
            user_id=user_id,
            amount=Decimal("10.01"),
            money_from="salary",
        )

    create_income.assert_awaited_once()
    assert create_income.await_args.kwargs["amount"] == Decimal("10.01")
    assert [call.kwargs["balance"] for call in update_wallet.await_args_list] == [
        Decimal("5.005"),
        Decimal("3.003"),
    ]
    add_to_piggy_bank.assert_awaited_once_with(
        piggy_bank_id=reserve_piggy_bank.id,
        user_id=user_id,
        amount=Decimal("2.002"),
    )


@pytest.mark.asyncio
async def test_add_money_to_piggy_bank_increases_stored_amount():
    user_id = PydanticObjectId()
    piggy_bank = SimpleNamespace(
        id=PydanticObjectId(),
        name="reserve",
        stored=Decimal(3),
        objective=None,
        get_until=None,
    )

    with (
        patch.object(
            PiggyBankRepository,
            "get_piggy_bank",
            new_callable=AsyncMock,
            return_value=piggy_bank,
        ),
        patch.object(
            PiggyBankRepository, "update_piggy_bank", new_callable=AsyncMock
        ) as update_piggy_bank,
    ):
        await FinanceServices.add_money_to_piggy_bank(
            piggy_bank_id=piggy_bank.id,
            user_id=user_id,
            amount=Decimal(2),
        )

    assert update_piggy_bank.await_args.kwargs["stored"] == Decimal(5)
