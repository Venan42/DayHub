from datetime import UTC, datetime
from typing import Annotated, Literal

from beanie import DecimalAnnotation, Document, Indexed, PydanticObjectId
from pydantic import Field, model_validator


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
