from datetime import UTC, date, datetime
from decimal import ROUND_DOWN, Decimal
from typing import ClassVar, Literal

from beanie import PydanticObjectId
from bson.errors import InvalidId
from litestar import Controller, Request, Response, delete, get, post, put
from litestar.di import NamedDependency, Provide
from litestar.exceptions import HTTPException
from litestar.params import FromPath, FromQuery, SkipValidation
from litestar.status_codes import HTTP_200_OK, HTTP_201_CREATED, HTTP_204_NO_CONTENT
from pymongo.errors import DuplicateKeyError

from app.modules.auth.dependencies import provide_current_user
from app.modules.auth.models import User
from app.modules.finance.allocation import SpendingBucket, split_amount
from app.modules.finance.exceptions import ConflictError, ObjectNotFoundError
from app.modules.finance.models import (
    CreditCard,
    CreditCardInvoice,
    PiggyBank,
    Plan,
    PlanItem,
    Subscription,
    Wallet,
)
from app.modules.finance.repositories import *
from app.modules.finance.schemas import *
from app.modules.finance.services import FinanceServices


def _error_handler(status_code: int):
    def handler(_: Request, exc: Exception) -> Response:
        return Response(
            {"status_code": status_code, "detail": str(exc)}, status_code=status_code
        )

    return handler


def _object_id(value: str) -> PydanticObjectId:
    try:
        return PydanticObjectId(value)
    except InvalidId as exc:
        raise ObjectNotFoundError("Object not found") from exc


def _user_id(user: User) -> PydanticObjectId:
    if user.id is None:
        raise ValueError("Current user must have an ID")
    return PydanticObjectId(user.id)


def _item_response(item: PlanItem) -> PlanItemResponse:
    return PlanItemResponse(
        id=str(item.id),
        plan_id=str(item.plan_id),
        description=item.description,
        bucket=item.bucket,
        amount=str(item.amount),
        paid=item.paid,
        paid_without_wallet=item.paid_without_wallet,
        paid_at=item.paid_at,
        wallet_id=str(item.wallet_id) if item.wallet_id else None,
        outcome_id=str(item.outcome_id) if item.outcome_id else None,
        subscription_id=(str(item.subscription_id) if item.subscription_id else None),
    )


def _cents(value: Decimal) -> Decimal:
    return value.quantize(Decimal("0.01"), rounding=ROUND_DOWN)


def _bucket_summary(
    items: list[PlanItem], bucket: SpendingBucket, limit: Decimal
) -> BucketSummary:
    selected = [item for item in items if item.bucket == bucket]
    planned = sum((item.amount for item in selected), Decimal(0))
    paid = sum((item.amount for item in selected if item.paid), Decimal(0))
    return BucketSummary(
        limit=str(limit),
        planned=str(planned),
        paid=str(paid),
        available=str(limit - planned),
    )


async def _plan_response(plan: Plan) -> PlanResponse:
    plan_id = _object_id(str(plan.id))
    items = await PlanItemRepository.search_item(plan.user_id, plan_id)
    subscriptions = await SubscriptionRepository.search_subscription(
        user_id=plan.user_id, billing_cycle="monthly", is_active=True
    )
    existing_subscription_ids = {
        item.subscription_id for item in items if item.subscription_id is not None
    }
    for subscription in subscriptions:
        if subscription.id is None or subscription.id in existing_subscription_ids:
            continue
        try:
            item = await PlanItemRepository.create_item(
                user_id=plan.user_id,
                plan_id=plan_id,
                description=subscription.brand_name,
                amount=subscription.amount,
                bucket="personal",
                subscription_id=subscription.id,
            )
        except DuplicateKeyError:
            continue
        items.append(item)
        existing_subscription_ids.add(subscription.id)

    total = sum((item.amount for item in items), Decimal(0))
    paid = sum((item.amount for item in items if item.paid), Decimal(0))
    split = split_amount(
        plan.expected_amount, plan.essential_percent, plan.personal_percent
    )
    essential = _cents(split.essential)
    # evita reserva negativa por arredondamento
    personal = min(_cents(split.personal), _cents(plan.expected_amount) - essential)
    reserve = _cents(plan.expected_amount) - essential - personal
    return PlanResponse(
        id=str(plan.id),
        year=plan.year,
        month=plan.month,
        expected_amount=str(plan.expected_amount),
        items_total=str(total),
        paid_total=str(paid),
        available=str(plan.expected_amount - reserve - total),
        essential=_bucket_summary(items, "essential", essential),
        personal=_bucket_summary(items, "personal", personal),
        reserve_amount=str(reserve),
        items=[_item_response(item) for item in items],
        essential_percent=plan.essential_percent,
        personal_percent=plan.personal_percent,
    )


class FinanceController(Controller):
    path = "/finance"
    dependencies: ClassVar[dict[str, Provide]] = {
        "current_user": Provide(provide_current_user)
    }
    exception_handlers: ClassVar = {
        ObjectNotFoundError: _error_handler(404),
        ConflictError: _error_handler(409),
    }

    # Conversores das entidades dos repositórios para os schemas da API.
    @staticmethod
    def _wallet_response(wallet: Wallet) -> WalletResponse:
        return WalletResponse(
            id=str(wallet.id),
            user_id=str(wallet.user_id),
            name=wallet.name,
            balance=str(wallet.balance),
            category=wallet.category,
            bank=wallet.bank,
        )

    @staticmethod
    def _credit_card_response(card: CreditCard) -> CreditCardResponse:
        return CreditCardResponse(
            id=str(card.id),
            user_id=str(card.user_id),
            name=card.name,
            bank=card.bank,
            limit=str(card.limit),
            closing_day=card.closing_day,
            due_day=card.due_day,
            last_four=card.last_four,
            expiration_date=card.expiration_date,
        )

    @staticmethod
    def _credit_card_invoice_response(
        invoice: CreditCardInvoice,
    ) -> CreditCardInvoiceResponse:
        return CreditCardInvoiceResponse(
            id=str(invoice.id),
            user_id=str(invoice.user_id),
            credit_card_id=str(invoice.credit_card_id),
            period_start=invoice.period_start,
            period_end=invoice.period_end,
            due_date=invoice.due_date,
            amount=str(invoice.amount),
            paid_at=invoice.paid_at,
        )

    @staticmethod
    def _piggy_bank_response(piggy_bank: PiggyBank) -> PiggyBankResponse:
        return PiggyBankResponse(
            id=str(piggy_bank.id),
            user_id=str(piggy_bank.user_id),
            name=piggy_bank.name,
            objective=(
                str(piggy_bank.objective) if piggy_bank.objective is not None else None
            ),
            get_until=piggy_bank.get_until,
            stored=str(piggy_bank.stored),
        )

    @staticmethod
    def _subscription_response(subscription: Subscription) -> SubscriptionResponse:
        return SubscriptionResponse(
            id=str(subscription.id),
            user_id=str(subscription.user_id),
            brand_name=subscription.brand_name,
            billing_cycle=subscription.billing_cycle,
            amount=str(subscription.amount),
            date_assigned=subscription.date_assigned,
            is_active=subscription.is_active,
        )

    # Rotas que acessam os repositórios diretamente.
    @post(path="/create-wallet", status_code=HTTP_201_CREATED)
    async def create_wallet(
        self,
        data: CreateWallet,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> WalletResponse:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        wallet = await WalletRepository.create_wallet(
            user_id=user_id,
            balance=Decimal(data.balance),
            category=data.category,
            bank=data.bank,
            name=data.name,
        )

        return self._wallet_response(wallet)

    @get(path="/wallets", status_code=HTTP_200_OK)
    async def search_wallets(
        self,
        current_user: SkipValidation[NamedDependency[User]],
        balance: FromQuery[Decimal | None] = None,
        category: FromQuery[Literal["cash", "bank"] | None] = None,
        bank: FromQuery[str | None] = None,
        name: FromQuery[str | None] = None,
    ) -> list[WalletResponse]:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        wallets = await WalletRepository.search_wallet(
            user_id=user_id,
            balance=balance,
            category=category,
            bank=bank,
            name=name,
        )
        return [self._wallet_response(wallet) for wallet in wallets]

    @get(path="/transactions", status_code=HTTP_200_OK)
    async def search_transactions(
        self,
        current_user: SkipValidation[NamedDependency[User]],
        from_date: FromQuery[datetime | None] = None,
        to_date: FromQuery[datetime | None] = None,
        transaction_type: FromQuery[Literal["income", "outcome"] | None] = None,
    ) -> list[FinanceTransactionResponse]:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")
        if from_date is not None and to_date is not None and from_date > to_date:
            raise HTTPException(
                status_code=400,
                detail="from_date must be earlier than or equal to to_date",
            )

        transactions: list[FinanceTransactionResponse] = []
        if transaction_type != "outcome":
            incomes = await IncomeRepository.search_income(
                user_id=user_id,
                date_from=from_date,
                date_to=to_date,
            )
            transactions.extend(
                FinanceTransactionResponse(
                    id=str(income.id),
                    transaction_type="income",
                    amount=str(income.amount),
                    counterparty=income.money_from,
                    category=income.category,
                    description=income.description,
                    date=income.date,
                )
                for income in incomes
            )
        if transaction_type != "income":
            outcomes = await OutcomeRepository.search_outcome(
                user_id=user_id,
                date_from=from_date,
                date_to=to_date,
            )
            transactions.extend(
                FinanceTransactionResponse(
                    id=str(outcome.id),
                    transaction_type="outcome",
                    amount=str(outcome.amount),
                    counterparty=outcome.money_to,
                    category=outcome.category,
                    description=outcome.description,
                    date=outcome.date,
                )
                for outcome in outcomes
            )

        return sorted(
            transactions, key=lambda transaction: transaction.date, reverse=True
        )

    # Cartões de crédito
    @get(path="/credit-cards", status_code=HTTP_200_OK)
    async def search_credit_cards(
        self,
        current_user: SkipValidation[NamedDependency[User]],
        name: FromQuery[str | None] = None,
        bank: FromQuery[str | None] = None,
        limit: FromQuery[Decimal | None] = None,
        closing_day: FromQuery[int | None] = None,
        due_day: FromQuery[int | None] = None,
        last_four: FromQuery[str | None] = None,
        expiration_date: FromQuery[date | None] = None,
    ) -> list[CreditCardResponse]:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        cards = await CreditCardRepository.search_credit_card(
            user_id=user_id,
            name=name,
            bank=bank,
            limit=limit,
            closing_day=closing_day,
            due_day=due_day,
            last_four=last_four,
            expiration_date=expiration_date,
        )
        return [self._credit_card_response(card) for card in cards]

    @post(path="/credit-cards", status_code=HTTP_201_CREATED)
    async def create_credit_card(
        self,
        data: CreateCreditCard,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> CreditCardResponse:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        card = await CreditCardRepository.create_credit_card(
            user_id=user_id,
            name=data.name,
            bank=data.bank,
            limit=Decimal(data.limit),
            closing_day=data.closing_day,
            due_day=data.due_day,
            last_four=data.last_four,
            expiration_date=data.expiration_date,
        )
        return self._credit_card_response(card)

    @put(path="/credit-cards/{credit_card_id:str}", status_code=HTTP_200_OK)
    async def update_credit_card(
        self,
        credit_card_id: FromPath[str],
        data: CreateCreditCard,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> CreditCardResponse:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        card_id = PydanticObjectId(credit_card_id)
        await CreditCardRepository.update_credit_card(
            credit_card_id=card_id,
            user_id=user_id,
            name=data.name,
            bank=data.bank,
            limit=Decimal(data.limit),
            closing_day=data.closing_day,
            due_day=data.due_day,
            last_four=data.last_four,
            expiration_date=data.expiration_date,
        )
        card = await CreditCardRepository.get_credit_card(card_id, user_id)
        return self._credit_card_response(card)

    @delete(
        path="/credit-cards/{credit_card_id:str}",
        status_code=HTTP_204_NO_CONTENT,
    )
    async def delete_credit_card(
        self,
        credit_card_id: FromPath[str],
        current_user: SkipValidation[NamedDependency[User]],
    ) -> None:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        await CreditCardRepository.remove_credit_card(
            credit_card_id=PydanticObjectId(credit_card_id),
            user_id=user_id,
        )

    @get(path="/credit-card-invoices", status_code=HTTP_200_OK)
    async def search_credit_card_invoices(
        self,
        current_user: SkipValidation[NamedDependency[User]],
        credit_card_id: FromQuery[str | None] = None,
        is_paid: FromQuery[bool | None] = None,
    ) -> list[CreditCardInvoiceResponse]:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        card_id = None
        if credit_card_id is not None:
            try:
                card_id = PydanticObjectId(credit_card_id)
            except ValueError as exc:
                raise HTTPException(
                    status_code=400,
                    detail="credit_card_id must be a valid ID",
                ) from exc

        invoices = await CreditCardInvoiceRepository.search_credit_card_invoice(
            user_id=user_id,
            credit_card_id=card_id,
            is_paid=is_paid,
        )
        invoices.sort(key=lambda invoice: invoice.due_date)
        return [self._credit_card_invoice_response(invoice) for invoice in invoices]

    @post(
        path="/credit-card-purchases",
        status_code=HTTP_204_NO_CONTENT,
    )
    async def register_credit_card_purchase(
        self,
        data: RegisterCreditCardPurchase,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> None:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        await FinanceServices.register_credit_card_purchase(
            user_id=user_id,
            credit_card_id=PydanticObjectId(data.credit_card_id),
            qt_months=data.qt_months,
            amount_per_installment=Decimal(data.amount_per_installment),
        )

    @post(path="/credit-card-invoices/{invoice_id:str}/pay", status_code=HTTP_200_OK)
    async def pay_credit_card_invoice(
        self,
        invoice_id: FromPath[str],
        data: PayCreditCardInvoiceRequest,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> CreditCardInvoiceResponse:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        invoice_object_id = PydanticObjectId(invoice_id)
        await FinanceServices.pay_credit_card_invoice(
            user_id=user_id,
            credit_card_invoice_id=invoice_object_id,
            wallet_id=PydanticObjectId(data.wallet_id),
        )
        invoice = await CreditCardInvoiceRepository.get_credit_card_invoice(
            invoice_id=invoice_object_id,
            user_id=user_id,
        )
        return self._credit_card_invoice_response(invoice)

    # Cofrinhos
    @get(path="/piggy-banks", status_code=HTTP_200_OK)
    async def search_piggy_banks(
        self,
        current_user: SkipValidation[NamedDependency[User]],
        name: FromQuery[str | None] = None,
        stored: FromQuery[Decimal | None] = None,
        objective: FromQuery[Decimal | None] = None,
        get_until: FromQuery[datetime | None] = None,
    ) -> list[PiggyBankResponse]:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        piggy_banks = await PiggyBankRepository.search_piggy_bank(
            user_id=user_id,
            name=name,
            stored=stored,
            objective=objective,
            get_until=get_until,
        )
        return [self._piggy_bank_response(item) for item in piggy_banks]

    @post(path="/piggy-banks", status_code=HTTP_201_CREATED)
    async def create_piggy_bank(
        self,
        data: CreatePiggyBank,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> PiggyBankResponse:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        piggy_bank = await PiggyBankRepository.create_piggy_bank(
            user_id=user_id,
            name=data.name,
            stored=Decimal(data.stored),
            objective=Decimal(data.objective) if data.objective is not None else None,
            get_until=data.get_until,
        )
        return self._piggy_bank_response(piggy_bank)

    @put(path="/piggy-banks/{piggy_bank_id:str}", status_code=HTTP_200_OK)
    async def update_piggy_bank(
        self,
        piggy_bank_id: FromPath[str],
        data: CreatePiggyBank,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> PiggyBankResponse:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        bank_id = PydanticObjectId(piggy_bank_id)
        await PiggyBankRepository.update_piggy_bank(
            piggy_bank_id=bank_id,
            user_id=user_id,
            name=data.name,
            stored=Decimal(data.stored),
            objective=Decimal(data.objective) if data.objective is not None else None,
            get_until=data.get_until,
        )
        piggy_bank = await PiggyBankRepository.get_piggy_bank(bank_id, user_id)
        return self._piggy_bank_response(piggy_bank)

    @delete(
        path="/piggy-banks/{piggy_bank_id:str}",
        status_code=HTTP_204_NO_CONTENT,
    )
    async def delete_piggy_bank(
        self,
        piggy_bank_id: FromPath[str],
        current_user: SkipValidation[NamedDependency[User]],
    ) -> None:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        await PiggyBankRepository.remove_piggy_bank(
            piggy_bank_id=PydanticObjectId(piggy_bank_id),
            user_id=user_id,
        )

    # Assinaturas
    @get(path="/subscriptions", status_code=HTTP_200_OK)
    async def search_subscriptions(
        self,
        current_user: SkipValidation[NamedDependency[User]],
        brand_name: FromQuery[str | None] = None,
        amount: FromQuery[Decimal | None] = None,
        billing_cycle: FromQuery[Literal["monthly", "yearly"] | None] = None,
        date_assigned: FromQuery[datetime | None] = None,
        is_active: FromQuery[bool | None] = None,
    ) -> list[SubscriptionResponse]:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        subscriptions = await SubscriptionRepository.search_subscription(
            user_id=user_id,
            brand_name=brand_name,
            amount=amount,
            billing_cycle=billing_cycle,
            date_assigned=date_assigned,
            is_active=is_active,
        )
        return [self._subscription_response(item) for item in subscriptions]

    @post(path="/subscriptions", status_code=HTTP_201_CREATED)
    async def create_subscription(
        self,
        data: CreateSubscription,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> SubscriptionResponse:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        subscription = await SubscriptionRepository.create_subscription(
            user_id=user_id,
            brand_name=data.brand_name,
            amount=Decimal(data.amount),
            billing_cycle=data.billing_cycle,
            date_assigned=data.date_assigned,
            is_active=data.is_active,
        )
        return self._subscription_response(subscription)

    @put(path="/subscriptions/{subscription_id:str}", status_code=HTTP_200_OK)
    async def update_subscription(
        self,
        subscription_id: FromPath[str],
        data: CreateSubscription,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> SubscriptionResponse:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        sub_id = PydanticObjectId(subscription_id)
        await SubscriptionRepository.update_subscription(
            subscription_id=sub_id,
            user_id=user_id,
            brand_name=data.brand_name,
            amount=Decimal(data.amount),
            billing_cycle=data.billing_cycle,
            date_assigned=data.date_assigned,
            is_active=data.is_active,
        )
        subscription = await SubscriptionRepository.get_subscription(sub_id, user_id)
        return self._subscription_response(subscription)

    @delete(
        path="/subscriptions/{subscription_id:str}",
        status_code=HTTP_204_NO_CONTENT,
    )
    async def delete_subscription(
        self,
        subscription_id: FromPath[str],
        current_user: SkipValidation[NamedDependency[User]],
    ) -> None:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        await SubscriptionRepository.remove_subscription(
            subscription_id=PydanticObjectId(subscription_id),
            user_id=user_id,
        )

    # Rotas que delegam as operações financeiras aos serviços.
    @post(path="/add-money", status_code=HTTP_200_OK)
    async def add_money(
        self,
        data: AddModey,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> AddMoneyResponse:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        date = data.date if data.date else datetime.now(UTC)

        await FinanceServices.add_money(
            wallet_id=PydanticObjectId(data.wallet_id),
            user_id=user_id,
            amount=Decimal(data.amount),
            money_from=data.money_from,
            date=date,
            category=data.category,
            description=data.description,
        )

        income = await IncomeRepository.search_income(user_id=user_id, date=date)

        if not income:
            raise ValueError("The income was not generated")
        return AddMoneyResponse(income_id=str(income[0].id), date=date)

    @post(path="/sub-money", status_code=HTTP_200_OK)
    async def sub_money(
        self,
        data: SubMoney,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> SubMoneyResponse:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        date = data.date if data.date else datetime.now(UTC)

        await FinanceServices.sub_money(
            wallet_id=PydanticObjectId(data.wallet_id),
            user_id=user_id,
            amount=Decimal(data.amount),
            money_to=data.money_to,
            date=date,
            category=data.category,
            description=data.description,
        )

        outcome = await OutcomeRepository.search_outcome(user_id=user_id, date=date)

        if not outcome:
            raise ValueError("The outcome was not generated")

        return SubMoneyResponse(outcome_id=str(outcome[0].id), date=date)

    @post(path="/add-money-to-piggy-bank", status_code=HTTP_200_OK)
    async def add_money_to_piggy_bank(
        self,
        data: AddMoneyToPiggyBank,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> AddMoneyToPiggyBankResponse:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        await FinanceServices.add_money_to_piggy_bank(
            wallet_id=PydanticObjectId(data.wallet_id),
            piggy_bank_id=PydanticObjectId(data.piggy_bank_id),
            user_id=PydanticObjectId(user_id),
            amount=Decimal(data.amount),
        )

        piggy_bank = await PiggyBankRepository.get_piggy_bank(
            PydanticObjectId(data.piggy_bank_id), user_id
        )

        if not piggy_bank:
            raise ValueError("The outcome was not generated")

        return AddMoneyToPiggyBankResponse(
            piggy_bank_id=str(piggy_bank.id),
            user_id=str(user_id),
            wallet_id=str(data.wallet_id),
            amount_stored=str(piggy_bank.stored),
        )

    @get(path="/total-money", status_code=HTTP_200_OK)
    async def total_money(
        self,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> TotalMoneyResponse:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        total_money = await FinanceServices.get_total_money(
            user_id=PydanticObjectId(user_id)
        )

        return TotalMoneyResponse(user_id=str(user_id), total_money=str(total_money))

    @get(path="/monthly-subscriptions", status_code=HTTP_200_OK)
    async def monthly_subscriptions(
        self,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> TotalMoneyResponse:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        total_money = (
            await FinanceServices.get_total_money_spent_monthly_by_subscriptions(
                user_id=PydanticObjectId(user_id)
            )
        )

        return TotalMoneyResponse(user_id=str(user_id), total_money=str(total_money))

    @get(path="/yearly-subscriptions", status_code=HTTP_200_OK)
    async def yearly_subscriptions(
        self,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> TotalMoneyResponse:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        total_money = (
            await FinanceServices.get_total_money_spent_yearly_by_subscriptions(
                user_id=PydanticObjectId(user_id)
            )
        )

        return TotalMoneyResponse(user_id=str(user_id), total_money=str(total_money))

    @post(path="/separate-incomes", status_code=HTTP_200_OK)
    async def separate_incomes(
        self,
        data: SeparateIncomes,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> SeparateIncomesResponse:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        await FinanceServices.separate_incomes(
            user_id=PydanticObjectId(user_id),
            amount=Decimal(data.amount),
            money_from=data.money_from,
            category=data.category,
            bank=data.bank,
        )

        return SeparateIncomesResponse(
            user_id=str(user_id),
            amount=data.amount,
            money_from=data.money_from,
            category=data.category,
            bank=data.bank,
        )

    # Planejamento
    @post("/plans")
    async def create_plan(
        self, data: CreatePlan, current_user: SkipValidation[NamedDependency[User]]
    ) -> PlanResponse:
        plan = await FinanceServices.create_plan(
            _user_id(current_user), data.year, data.month, data.expected_amount,
            data.essential_percent, data.personal_percent,
        )
        return await _plan_response(plan)

    @get("/plans")
    async def search_plans(
        self,
        current_user: SkipValidation[NamedDependency[User]],
        year: FromQuery[int | None] = None,
        month: FromQuery[int | None] = None,
    ) -> list[PlanResponse]:
        plans = await PlanRepository.search_plan(_user_id(current_user), year, month)
        return [await _plan_response(plan) for plan in plans]

    @get("/plans/{plan_id:str}")
    async def get_plan(
        self,
        plan_id: FromPath[str],
        current_user: SkipValidation[NamedDependency[User]],
    ) -> PlanResponse:
        plan = await PlanRepository.get_plan(
            _object_id(plan_id), _user_id(current_user)
        )
        return await _plan_response(plan)

    @put("/plans/{plan_id:str}")
    async def update_plan(
        self,
        plan_id: FromPath[str],
        data: UpdatePlan,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> PlanResponse:
        plan = await PlanRepository.update_plan(
            _object_id(plan_id), _user_id(current_user), data.expected_amount,
            data.essential_percent, data.personal_percent,
        )
        return await _plan_response(plan)

    @delete("/plans/{plan_id:str}")
    async def remove_plan(
        self,
        plan_id: FromPath[str],
        current_user: SkipValidation[NamedDependency[User]],
    ) -> None:
        await FinanceServices.remove_plan(_object_id(plan_id), _user_id(current_user))

    @post("/plans/{plan_id:str}/items")
    async def add_item(
        self,
        plan_id: FromPath[str],
        data: PlanItemData,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> PlanItemResponse:
        item = await FinanceServices.add_item(
            _user_id(current_user),
            _object_id(plan_id),
            data.description,
            data.amount,
            data.bucket,
        )
        return _item_response(item)

    @put("/plan-items/{item_id:str}")
    async def update_item(
        self,
        item_id: FromPath[str],
        data: PlanItemData,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> PlanItemResponse:
        item = await FinanceServices.update_item(
            _object_id(item_id),
            _user_id(current_user),
            data.description,
            data.amount,
            data.bucket,
        )
        return _item_response(item)

    @delete("/plan-items/{item_id:str}")
    async def remove_item(
        self,
        item_id: FromPath[str],
        current_user: SkipValidation[NamedDependency[User]],
    ) -> None:
        await FinanceServices.remove_item(_object_id(item_id), _user_id(current_user))

    @post("/plan-items/{item_id:str}/pay", status_code=200)
    async def pay_item(
        self,
        item_id: FromPath[str],
        data: PayPlanItem,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> PlanItemResponse:
        item = await FinanceServices.pay_item(
            _object_id(item_id),
            _user_id(current_user),
            _object_id(data.wallet_id) if data.wallet_id else None,
            already_paid=data.already_paid,
        )
        return _item_response(item)

    @post("/plan-items/{item_id:str}/unpay", status_code=200)
    async def unpay_item(
        self,
        item_id: FromPath[str],
        current_user: SkipValidation[NamedDependency[User]],
    ) -> PlanItemResponse:
        item = await FinanceServices.unpay_item(
            _object_id(item_id), _user_id(current_user)
        )
        return _item_response(item)
