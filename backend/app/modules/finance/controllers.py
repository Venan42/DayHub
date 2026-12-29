from datetime import UTC, date, datetime
from decimal import Decimal
from typing import ClassVar, Literal

from beanie import PydanticObjectId
from litestar import Controller, delete, get, post, put
from litestar.di import NamedDependency, Provide
from litestar.params import FromPath, FromQuery, SkipValidation
from litestar.status_codes import HTTP_200_OK, HTTP_201_CREATED, HTTP_204_NO_CONTENT

from app.modules.auth.dependencies import provide_current_user
from app.modules.auth.models import User
from app.modules.finance.models import CreditCard, PiggyBank, Subscription
from app.modules.finance.repositories import *
from app.modules.finance.schemas import *
from app.modules.finance.services import FinanceServices


class FinanceController(Controller):
    path = "/finance"
    dependencies: ClassVar[dict[str, Provide]] = {
        "current_user": Provide(provide_current_user)
    }

    # Conversores das entidades dos repositórios para os schemas da API.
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
    def _piggy_bank_response(piggy_bank: PiggyBank) -> PiggyBankResponse:
        return PiggyBankResponse(
            id=str(piggy_bank.id),
            user_id=str(piggy_bank.user_id),
            name=piggy_bank.name,
            objective=(
                str(piggy_bank.objective)
                if piggy_bank.objective is not None
                else None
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

        return WalletResponse(
            id=str(wallet.id),
            user_id=str(user_id),
            name=wallet.name,
            balance=str(wallet.balance),
            category=wallet.category,
            bank=wallet.bank,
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
            wallet_id= PydanticObjectId(data.wallet_id),
            user_id=user_id,
            amount=Decimal(data.amount),
            money_from=data.money_from,
            date=date,
            category=data.category,
            description=data.description
        )

        income = await IncomeRepository.search_income(user_id=user_id, date=date)

        if not income:
            raise ValueError("The income was not generated")
        return AddMoneyResponse(
            income_id=str(income[0].id),
            date=date
        )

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
            wallet_id= PydanticObjectId(data.wallet_id),
            user_id=user_id,
            amount=Decimal(data.amount),
            money_to=data.money_to,
            date=date,
            category=data.category,
            description=data.description
        )

        outcome = await OutcomeRepository.search_outcome(user_id=user_id, date=date)

        if not outcome:
            raise ValueError("The outcome was not generated")
        
        return SubMoneyResponse(
            outcome_id=str(outcome[0].id),
            date=date
        )
    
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

        piggy_bank = await PiggyBankRepository.get_piggy_bank(PydanticObjectId(data.piggy_bank_id), user_id)

        if not piggy_bank:
            raise ValueError("The outcome was not generated")
        
        return AddMoneyToPiggyBankResponse(
            piggy_bank_id=str(piggy_bank.id),
            user_id=str(user_id),
            wallet_id=str(data.wallet_id),
            amount_stored=str(piggy_bank.stored)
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
        
        return TotalMoneyResponse(
            user_id=str(user_id),
            total_money=str(total_money)
        )

    @get(path="/monthly-subscriptions", status_code=HTTP_200_OK)
    async def monthly_subscriptions(
        self,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> TotalMoneyResponse:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        total_money = await FinanceServices.get_total_money_spent_monthly_by_subscriptions(
            user_id=PydanticObjectId(user_id)
        )
        
        return TotalMoneyResponse(
            user_id=str(user_id),
            total_money=str(total_money)
        )

    @get(path="/yearly-subscriptions", status_code=HTTP_200_OK)
    async def yearly_subscriptions(
        self,
        current_user: SkipValidation[NamedDependency[User]],
    ) -> TotalMoneyResponse:
        user_id = current_user.id
        if user_id is None:
            raise ValueError("Current user must have an ID")

        total_money = await FinanceServices.get_total_money_spent_yearly_by_subscriptions(
            user_id=PydanticObjectId(user_id)
        )
        
        return TotalMoneyResponse(
            user_id=str(user_id),
            total_money=str(total_money)
        )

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
            bank=data.bank
        )