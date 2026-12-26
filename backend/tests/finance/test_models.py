from datetime import date
from decimal import Decimal

import pytest
from beanie import PydanticObjectId
from pydantic import ValidationError

from app.modules.finance.models import CreditCard, CreditCardInvoice


def test_credit_card_rejects_malformed_last_four_digits():
    assert "number" not in CreditCard.model_fields
    assert "code" not in CreditCard.model_fields

    with pytest.raises(ValidationError):
        CreditCard(
            user_id=PydanticObjectId(),
            name="Personal",
            bank="Example Bank",
            limit=Decimal(1000),
            closing_day=20,
            due_day=5,
            last_four="123",
            expiration_date=date(2028, 12, 1),
        )


@pytest.mark.parametrize(
    ("period_start", "period_end", "due_date"),
    [
        (date(2026, 2, 1), date(2026, 1, 31), date(2026, 2, 5)),
        (date(2026, 1, 1), date(2026, 1, 31), date(2026, 1, 31)),
    ],
)
def test_credit_card_invoice_rejects_invalid_dates(
    period_start: date,
    period_end: date,
    due_date: date,
):
    with pytest.raises(ValidationError):
        CreditCardInvoice(
            user_id=PydanticObjectId(),
            credit_card_id=PydanticObjectId(),
            period_start=period_start,
            period_end=period_end,
            due_date=due_date,
            amount=Decimal(50),
        )
