from datetime import datetime, timezone
from decimal import Decimal
from typing import Literal, Optional, Annotated

from beanie import Document, PydanticObjectId, Indexed
from pydantic import Field


class BaseFinanceDocument(Document):
    user_id: Annotated[PydanticObjectId, Indexed()]
    created_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))
    updated_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))


class Subscription(BaseFinanceDocument):
    brand_name: str = Field(min_length=2, max_length=50)
    billing_cycle: Literal["monthly", "yearly"]
    amount: Decimal = Field(gt=0)
    date_assigned: datetime
    is_active: bool = True

    class Settings:
        name = "subscriptions"


class Outcome(BaseFinanceDocument):
    description: Optional[str] = None
    amount: Decimal = Field(gt=0)
    money_to: Optional[str] = None
    category: Optional[str] = None
    date: datetime

    class Settings:
        name = "outcomes"


class Income(BaseFinanceDocument):
    description: Optional[str] = None
    amount: Decimal = Field(gt=0)
    money_from: str
    category: Optional[str] = None
    date: datetime

    class Settings:
        name = "incomes"


class PiggyBank(BaseFinanceDocument):
    name: str
    objective: Optional[Decimal] = Field(default=None, gt=0)
    get_until: Optional[datetime] = None
    stored: Decimal = Field(ge=0)

    class Settings:
        name = "piggy_banks"
