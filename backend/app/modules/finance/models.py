from datetime import UTC, date, datetime
from typing import Annotated, ClassVar, Literal

from beanie import DecimalAnnotation, Document, Indexed, PydanticObjectId
from pydantic import Field, model_validator
from pymongo import ASCENDING, IndexModel

from app.modules.finance.allocation import SpendingBucket


class BaseFinanceDocument(Document):
    user_id: Annotated[PydanticObjectId, Indexed()]
    created_at: datetime = Field(default_factory=lambda: datetime.now(UTC))
    updated_at: datetime = Field(default_factory=lambda: datetime.now(UTC))


class Wallet(BaseFinanceDocument):
    name: str = Field(min_length=1, max_length=50)
    balance: DecimalAnnotation = Field(ge=0)
    category: Literal["cash", "bank"]
    bank: str | None = None

    @model_validator(mode="after")
    def validate_bank_field(self) -> "Wallet":
        if self.category == "bank" and not self.bank:
            raise ValueError("bank is required when category is 'bank'")
        if self.category == "cash":
            self.bank = None
        return self

    class Settings:
        name = "wallets"


class CreditCard(BaseFinanceDocument):
    name: str = Field(min_length=1, max_length=50)
    bank: str = Field(min_length=1, max_length=30)
    limit: DecimalAnnotation = Field(gt=0)
    closing_day: int = Field(gt=0, lt=32)
    due_day: int = Field(gt=0, lt=32)
    last_four: str = Field(pattern=r"^\d{4}$")
    expiration_date: date

    class Settings:
        name = "credit_cards"


class CreditCardInvoice(BaseFinanceDocument):
    credit_card_id: PydanticObjectId
    period_start: date
    period_end: date
    due_date: date
    amount: DecimalAnnotation = Field(ge=0)
    paid_at: datetime | None = None

    @model_validator(mode="after")
    def validate_period(self) -> "CreditCardInvoice":
        if self.period_end < self.period_start:
            raise ValueError("period_end must be on or after period_start")
        if self.due_date <= self.period_end:
            raise ValueError("due_date must be after period_end")
        return self

    class Settings:
        name = "credit_card_invoices"


class Subscription(BaseFinanceDocument):
    brand_name: str = Field(min_length=2, max_length=50)
    billing_cycle: Literal["monthly", "yearly"]
    amount: DecimalAnnotation = Field(gt=0)
    date_assigned: datetime
    is_active: bool = True

    class Settings:
        name = "subscriptions"


class Outcome(BaseFinanceDocument):
    description: str | None = None
    amount: DecimalAnnotation = Field(gt=0)
    money_to: str | None = None
    category: str | None = None
    date: datetime

    class Settings:
        name = "outcomes"


class Income(BaseFinanceDocument):
    description: str | None = None
    amount: DecimalAnnotation = Field(gt=0)
    money_from: str
    category: str | None = None
    date: datetime

    class Settings:
        name = "incomes"


class PiggyBank(BaseFinanceDocument):
    name: str
    objective: DecimalAnnotation | None = Field(default=None, gt=0)
    get_until: datetime | None = None
    stored: DecimalAnnotation = Field(ge=0)

    class Settings:
        name = "piggy_banks"


class Plan(BaseFinanceDocument):
    year: int = Field(ge=2000, le=2100)
    month: int = Field(ge=1, le=12)
    expected_amount: DecimalAnnotation = Field(ge=0)
    essential_percent: int = Field(default=50, ge=0, le=100)
    personal_percent: int = Field(default=30, ge=0, le=100)
    class Settings:
        name = "plans"
        indexes: ClassVar[list[IndexModel]] = [
            IndexModel(
                [("user_id", ASCENDING), ("year", ASCENDING), ("month", ASCENDING)],
                unique=True,
            )
        ]


class PlanItem(BaseFinanceDocument):
    plan_id: Annotated[PydanticObjectId, Indexed()]
    subscription_id: PydanticObjectId | None = None
    description: str = Field(min_length=1, max_length=100)
    bucket: SpendingBucket
    amount: DecimalAnnotation = Field(gt=0)
    paid: bool = False
    paid_without_wallet: bool = False
    paid_at: datetime | None = None
    wallet_id: PydanticObjectId | None = None
    outcome_id: PydanticObjectId | None = None

    class Settings:
        name = "plan_items"
        indexes: ClassVar[list[IndexModel]] = [
            IndexModel(
                [("plan_id", ASCENDING), ("subscription_id", ASCENDING)],
                unique=True,
                partialFilterExpression={"subscription_id": {"$type": "objectId"}},
            )
        ]
