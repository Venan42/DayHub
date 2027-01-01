from datetime import date, datetime
from decimal import Decimal
from typing import Literal

from pydantic import BaseModel, Field, model_validator

from app.modules.finance.allocation import SpendingBucket


class CreateCreditCard(BaseModel):
    name: str = Field(min_length=1, max_length=50)
    bank: str = Field(min_length=1, max_length=30)
    limit: str
    closing_day: int = Field(gt=0, lt=32)
    due_day: int = Field(gt=0, lt=32)
    last_four: str = Field(pattern=r"^\d{4}$")
    expiration_date: date


class CreditCardResponse(BaseModel):
    id: str
    user_id: str
    name: str
    bank: str
    limit: str
    closing_day: int
    due_day: int
    last_four: str
    expiration_date: date


class CreateWallet(BaseModel):
    name: str = Field(min_length=1, max_length=50)
    balance: str
    category: Literal["cash", "bank"]
    bank: str | None = None


class WalletResponse(BaseModel):
    id: str
    user_id: str
    name: str
    balance: str
    category: Literal["cash", "bank"]
    bank: str | None = None


class FinanceTransactionResponse(BaseModel):
    id: str
    transaction_type: Literal["income", "outcome"]
    amount: str
    counterparty: str | None
    category: str | None
    description: str | None
    date: datetime


class CreateCreditCardInvoice(BaseModel):
    credit_card_id: str
    period_start: date
    period_end: date
    due_date: date
    amount: str
    paid_at: datetime | None = None


class CreditCardInvoiceResponse(BaseModel):
    id: str
    user_id: str
    credit_card_id: str
    period_start: date
    period_end: date
    due_date: date
    amount: str
    paid_at: datetime | None


class RegisterCreditCardPurchase(BaseModel):
    credit_card_id: str
    qt_months: int = Field(gt=0)
    amount_per_installment: str


class PayCreditCardInvoiceRequest(BaseModel):
    wallet_id: str


class CreateSubscription(BaseModel):
    brand_name: str = Field(min_length=2, max_length=50)
    billing_cycle: Literal["monthly", "yearly"]
    amount: str
    date_assigned: datetime
    is_active: bool = True


class SubscriptionResponse(BaseModel):
    id: str
    user_id: str
    brand_name: str
    billing_cycle: Literal["monthly", "yearly"]
    amount: str
    date_assigned: datetime
    is_active: bool


class CreateOutcome(BaseModel):
    description: str | None = None
    amount: str
    money_to: str | None = None
    category: str | None = None
    date: datetime


class AddModey(BaseModel):
    wallet_id: str
    amount: str
    money_from: str
    date: datetime | None = None
    category: str | None = None
    description: str | None = None


class SubMoney(BaseModel):
    wallet_id: str
    amount: str
    money_to: str
    date: datetime | None = None
    category: str | None = None
    description: str | None = None


class AddMoneyResponse(BaseModel):
    income_id: str
    date: datetime


class SubMoneyResponse(BaseModel):
    outcome_id: str
    date: datetime


class CreatePiggyBank(BaseModel):
    name: str
    objective: str | None = None
    get_until: datetime | None = None
    stored: str


class PiggyBankResponse(BaseModel):
    id: str
    user_id: str
    name: str
    objective: str | None
    get_until: datetime | None
    stored: str


class AddMoneyToPiggyBank(BaseModel):
    piggy_bank_id: str
    amount: str
    wallet_id: str | None = None


class AddMoneyToPiggyBankResponse(BaseModel):
    piggy_bank_id: str
    user_id: str
    wallet_id: str | None = None
    amount_stored: str


class TotalMoneyResponse(BaseModel):
    user_id: str
    total_money: str


class SeparateIncomes(BaseModel):
    amount: str
    money_from: str
    category: Literal["cash", "bank"] | None = None
    bank: str | None = None


class SeparateIncomesResponse(BaseModel):
    user_id: str
    amount: str
    money_from: str
    category: Literal["cash", "bank"] | None = None
    bank: str | None = None


class PayCreditCardInvoice(BaseModel):
    credit_card_invoice_id: str
    wallet_id: str


class CreatePlan(BaseModel):
    year: int = Field(ge=2000, le=2100)
    month: int = Field(ge=1, le=12)
    expected_amount: Decimal = Field(ge=0, decimal_places=2)
    essential_percent: int = Field(default=50, ge=0, le=100)
    personal_percent: int = Field(default=30, ge=0, le=100)

    @model_validator(mode="after")
    def check_total(self):
        if self.essential_percent + self.personal_percent > 100:
            raise ValueError("Percentages cannot exceed 100")
        return self


class UpdatePlan(BaseModel):
    expected_amount: Decimal = Field(ge=0, decimal_places=2)
    essential_percent: int | None = Field(default=None, ge=0, le=100)
    personal_percent: int | None = Field(default=None, ge=0, le=100)

    @model_validator(mode="after")
    def check_total(self):
        e, p = self.essential_percent, self.personal_percent
        if e is None and p is None:
            return self
        if e is None or p is None:
            raise ValueError("Send both percentages")
        if e + p > 100:
            raise ValueError("Percentages cannot exceed 100")
        return self


class PlanItemData(BaseModel):
    description: str = Field(min_length=1, max_length=100)
    bucket: SpendingBucket
    amount: Decimal = Field(gt=0, decimal_places=2)


class PayPlanItem(BaseModel):
    wallet_id: str | None = None
    already_paid: bool = False


class PlanItemResponse(BaseModel):
    id: str
    plan_id: str
    description: str
    bucket: SpendingBucket
    amount: str
    paid: bool
    paid_without_wallet: bool = False
    paid_at: datetime | None
    wallet_id: str | None
    outcome_id: str | None
    subscription_id: str | None = None


class BucketSummary(BaseModel):
    limit: str
    planned: str
    paid: str
    available: str


class PlanResponse(BaseModel):
    id: str
    year: int
    month: int
    expected_amount: str
    items_total: str
    paid_total: str
    available: str
    essential: BucketSummary
    personal: BucketSummary
    reserve_amount: str
    items: list[PlanItemResponse]
    essential_percent: int
    personal_percent: int
