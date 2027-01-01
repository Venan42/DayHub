import calendar
from datetime import UTC, date, datetime
from decimal import Decimal
from typing import Literal

from beanie import PydanticObjectId
from litestar.exceptions import NotFoundException
from pymongo.errors import DuplicateKeyError

from app.modules.finance.allocation import WALLET_NAMES, SpendingBucket
from app.modules.finance.exceptions import ConflictError, ObjectNotFoundError
from app.modules.finance.models import CreditCardInvoice, PiggyBank, Plan, PlanItem
from app.modules.finance.repositories import (
    CreditCardInvoiceRepository,
    CreditCardRepository,
    IncomeRepository,
    OutcomeRepository,
    PiggyBankRepository,
    PlanItemRepository,
    PlanRepository,
    SubscriptionRepository,
    WalletRepository,
)

PLAN_CATEGORY = "Plano"

class FinanceServices:
    @staticmethod
    async def add_money(
        wallet_id: PydanticObjectId,
        user_id: PydanticObjectId,
        amount: Decimal,
        money_from: str,
        date: datetime | None = None,
        category: str | None = None,
        description: str | None = None,
    ):

        if amount <= 0:
            raise ValueError("Amount must be greater than zero")

        try:
            wallet = await WalletRepository.get_wallet(wallet_id, user_id)
        except ObjectNotFoundError as exc:
            raise NotFoundException(detail="Wallet not found") from exc

        await WalletRepository.update_wallet(
            wallet_id=wallet_id,
            user_id=user_id,
            name=wallet.name,
            balance=wallet.balance + amount,
            category=wallet.category,
            bank=wallet.bank,
        )
        await IncomeRepository.create_income(
            user_id=user_id,
            amount=amount,
            money_from=money_from,
            date=datetime.now(UTC) if not date else date,
            category=category,
            description=description,
        )

    @staticmethod
    async def sub_money(
        wallet_id: PydanticObjectId,
        user_id: PydanticObjectId,
        amount: Decimal,
        money_to: str | None = None,
        date: datetime | None = None,
        category: str | None = None,
        description: str | None = None,
    ):

        if amount <= 0:
            raise ValueError("Amount must be greater than zero")

        try:
            wallet = await WalletRepository.get_wallet(wallet_id, user_id)
        except ObjectNotFoundError as exc:
            raise NotFoundException(detail="Wallet not found") from exc

        if wallet.balance < amount:
            raise ValueError("Amount to subtract is bigger than balance in the wallet.")

        await WalletRepository.update_wallet(
            wallet_id=wallet_id,
            user_id=user_id,
            name=wallet.name,
            balance=wallet.balance - amount,
            category=wallet.category,
            bank=wallet.bank,
        )

        await OutcomeRepository.create_outcome(
            user_id=user_id,
            amount=amount,
            money_to=money_to,
            date=datetime.now(UTC) if not date else date,
            category=category,
            description=description,
        )

    @staticmethod
    async def add_money_to_piggy_bank(
        piggy_bank_id: PydanticObjectId,
        user_id: PydanticObjectId,
        amount: Decimal,
        wallet_id: PydanticObjectId | None = None,
    ) -> PiggyBank:
        if amount <= 0:
            raise ValueError("Amount must be greater than zero")

        try:
            piggy_bank = await PiggyBankRepository.get_piggy_bank(
                piggy_bank_id, user_id
            )
        except ObjectNotFoundError as exc:
            raise NotFoundException(detail="Piggy Bank not found") from exc

        if wallet_id:
            try:
                await WalletRepository.get_wallet(wallet_id, user_id)
            except ObjectNotFoundError as exc:
                raise NotFoundException(detail="Wallet not found") from exc
            await FinanceServices.sub_money(wallet_id, user_id, amount)

        await PiggyBankRepository.update_piggy_bank(
            piggy_bank_id=piggy_bank_id,
            user_id=user_id,
            name=piggy_bank.name,
            stored=piggy_bank.stored + amount,
            objective=piggy_bank.objective,
            get_until=piggy_bank.get_until,
        )

        return await PiggyBankRepository.get_piggy_bank(piggy_bank_id, user_id)

    @staticmethod
    async def get_total_money(user_id: PydanticObjectId) -> Decimal:
        wallets = await WalletRepository.search_wallet(user_id=user_id)
        total: Decimal = Decimal(0)

        for wallet in wallets:
            total += wallet.balance

        return total

    @staticmethod
    async def get_total_money_spent_monthly_by_subscriptions(
        user_id: PydanticObjectId,
    ) -> Decimal:
        monthly_subscriptions = await SubscriptionRepository.search_subscription(
            user_id=user_id, billing_cycle="monthly"
        )
        total: Decimal = Decimal(0)

        for subscription in monthly_subscriptions:
            total += subscription.amount

        yearly_subscriptions = await SubscriptionRepository.search_subscription(
            user_id=user_id, billing_cycle="yearly"
        )

        for subscription in yearly_subscriptions:
            total += subscription.amount / 12

        return total

    @staticmethod
    async def get_total_money_spent_yearly_by_subscriptions(
        user_id: PydanticObjectId,
    ) -> Decimal:
        monthly_subscriptions = await SubscriptionRepository.search_subscription(
            user_id=user_id, billing_cycle="monthly"
        )
        total: Decimal = Decimal(0)

        for subscription in monthly_subscriptions:
            total += subscription.amount * 12

        yearly_subscriptions = await SubscriptionRepository.search_subscription(
            user_id=user_id, billing_cycle="yearly"
        )

        for subscription in yearly_subscriptions:
            total += subscription.amount

        return total

    @staticmethod
    async def separate_incomes(
        user_id: PydanticObjectId,
        amount: Decimal,
        money_from: str,
        category: Literal["cash", "bank"] | None = None,
        bank: str | None = None,
    ):
        if amount <= 0:
            raise ValueError("Amount must be greater than zero")
        if category == "bank" and not bank:
            raise ValueError("bank is required when category is 'bank'")

        wallet_category = category or "cash"
        essential_wallets = await WalletRepository.search_wallet(
            user_id=user_id, name="essencial"
        )
        if essential_wallets:
            essential_wallet = essential_wallets[0]
        else:
            essential_wallet = await WalletRepository.create_wallet(
                user_id=user_id,
                name="essencial",
                balance=Decimal(0),
                category=wallet_category,
                bank=bank,
            )

        personal_wallets = await WalletRepository.search_wallet(
            user_id=user_id, name="personal"
        )
        if personal_wallets:
            personal_wallet = personal_wallets[0]
        else:
            personal_wallet = await WalletRepository.create_wallet(
                user_id=user_id,
                name="personal",
                balance=Decimal(0),
                category=wallet_category,
                bank=bank,
            )

        reserve_piggy_banks = await PiggyBankRepository.search_piggy_bank(
            user_id=user_id, name="reserve"
        )
        if reserve_piggy_banks:
            reserve_piggy_bank = reserve_piggy_banks[0]
        else:
            reserve_piggy_bank = await PiggyBankRepository.create_piggy_bank(
                user_id=user_id,
                name="reserve",
                stored=Decimal(0),
            )

        essential_wallet_id = essential_wallet.id
        personal_wallet_id = personal_wallet.id
        reserve_piggy_bank_id = reserve_piggy_bank.id
        if (
            essential_wallet_id is None
            or personal_wallet_id is None
            or reserve_piggy_bank_id is None
        ):
            raise RuntimeError("Finance records must be persisted before allocation")

        essential_amount = amount * Decimal("0.5")
        personal_amount = amount * Decimal("0.3")
        reserve_amount = amount - essential_amount - personal_amount

        await IncomeRepository.create_income(
            user_id=user_id,
            amount=amount,
            money_from=money_from,
            date=datetime.now(UTC),
        )

        for wallet, wallet_id, allocation in (
            (essential_wallet, essential_wallet_id, essential_amount),
            (personal_wallet, personal_wallet_id, personal_amount),
        ):
            await WalletRepository.update_wallet(
                wallet_id=wallet_id,
                user_id=user_id,
                name=wallet.name,
                balance=wallet.balance + allocation,
                category=wallet.category,
                bank=wallet.bank,
            )

        await FinanceServices.add_money_to_piggy_bank(
            piggy_bank_id=reserve_piggy_bank_id,
            user_id=user_id,
            amount=reserve_amount,
        )

    @staticmethod
    async def pay_credit_card_invoice(
        user_id: PydanticObjectId,
        credit_card_invoice_id: PydanticObjectId,
        wallet_id: PydanticObjectId,
    ) -> None:
        invoice = await CreditCardInvoiceRepository.get_credit_card_invoice(
            credit_card_invoice_id, user_id
        )
        wallet = await WalletRepository.get_wallet(wallet_id, user_id)
        credit_card = await CreditCardRepository.get_credit_card(
            invoice.credit_card_id, user_id
        )

        if invoice.paid_at is not None:
            raise ValueError("Credit card invoice has already been paid")

        if invoice.amount <= 0:
            raise ValueError("Invoice amount must be greater than zero")

        if wallet.balance < invoice.amount:
            raise ValueError("The selected wallet does not have enough money")

        paid_at = datetime.now(UTC)

        await FinanceServices.sub_money(
            wallet_id=wallet_id,
            user_id=user_id,
            amount=invoice.amount,
            money_to=credit_card.bank,
            date=paid_at,
            category="credit_card_invoice",
            description="Invoice payment",
        )

        await CreditCardInvoiceRepository.update_credit_card_invoice(
            invoice_id=credit_card_invoice_id,
            user_id=user_id,
            credit_card_id=invoice.credit_card_id,
            period_start=invoice.period_start,
            period_end=invoice.period_end,
            due_date=invoice.due_date,
            amount=invoice.amount,
            paid_at=paid_at,
        )

    @staticmethod
    async def get_current_month_credit_card_invoice(
        user_id: PydanticObjectId,
        credit_card_id: PydanticObjectId,
    ) -> CreditCardInvoice:
        current_date = datetime.now(UTC).date()

        try:
            return (
                await CreditCardInvoiceRepository.get_credit_card_invoice_by_due_month(
                    user_id=user_id,
                    credit_card_id=credit_card_id,
                    year=current_date.year,
                    month=current_date.month,
                )
            )
        except ObjectNotFoundError as exc:
            raise NotFoundException(
                detail="Credit card invoice for the current month not found"
            ) from exc

    @staticmethod
    def _add_months(origin_date: date, months: int) -> date:
        month = origin_date.month - 1 + months
        year = origin_date.year + month // 12
        month = month % 12 + 1
        last_day_month = calendar.monthrange(year, month)[1]
        day = min(origin_date.day, last_day_month)
        return date(year, month, day)

    @staticmethod
    async def register_credit_card_purchase(
        user_id: PydanticObjectId,
        credit_card_id: PydanticObjectId,
        qt_months: int,
        amount_per_installment: Decimal,
    ) -> None:
        if qt_months <= 0:
            raise ValueError("Quantity of months must be greater than zero")
        if amount_per_installment <= 0:
            raise ValueError("Amount per installment must be greater than zero")

        credit_card = await CreditCardRepository.get_credit_card(
            credit_card_id, user_id
        )
        current_date = datetime.now(UTC).date()
        current_invoice = (
            await CreditCardInvoiceRepository.get_credit_card_invoice_by_due_month(
                user_id=user_id,
                credit_card_id=credit_card_id,
                year=current_date.year,
                month=current_date.month,
            )
        )
        invoices = await CreditCardInvoiceRepository.search_credit_card_invoice(
            user_id=user_id,
            credit_card_id=credit_card_id,
        )
        outstanding_amount = sum(
            (invoice.amount for invoice in invoices if invoice.paid_at is None),
            Decimal(0),
        )
        purchase_total = amount_per_installment * qt_months

        if outstanding_amount + purchase_total > credit_card.limit:
            raise ValueError("Insufficient credit limit for the purchase")

        first_month_offset = (
            1
            if (
                current_invoice.paid_at is not None
                or current_invoice.period_end < current_date
            )
            else 0
        )
        invoices_by_due_month = {
            (invoice.due_date.year, invoice.due_date.month): invoice
            for invoice in invoices
        }
        invoices_by_due_month.setdefault(
            (current_invoice.due_date.year, current_invoice.due_date.month),
            current_invoice,
        )
        installments = []

        for installment_index in range(qt_months):
            month_offset = first_month_offset + installment_index
            due_date = FinanceServices._add_months(
                current_invoice.due_date, month_offset
            )
            period_start = FinanceServices._add_months(
                current_invoice.period_start, month_offset
            )
            period_end = FinanceServices._add_months(
                current_invoice.period_end, month_offset
            )
            invoice = invoices_by_due_month.get((due_date.year, due_date.month))

            if invoice is not None and invoice.paid_at is not None:
                raise ValueError("Cannot add a purchase to a paid credit card invoice")

            installments.append((invoice, due_date, period_start, period_end))

        for invoice, due_date, period_start, period_end in installments:
            if invoice is None:
                await CreditCardInvoiceRepository.create_credit_card_invoice(
                    user_id=user_id,
                    credit_card_id=credit_card_id,
                    due_date=due_date,
                    period_start=period_start,
                    period_end=period_end,
                    amount=amount_per_installment,
                )
                continue

            if invoice.id is None:
                raise RuntimeError("Credit card invoice must be persisted")

            await CreditCardInvoiceRepository.update_credit_card_invoice(
                invoice_id=invoice.id,
                user_id=user_id,
                credit_card_id=credit_card_id,
                period_start=invoice.period_start,
                period_end=invoice.period_end,
                due_date=invoice.due_date,
                paid_at=None,
                amount=invoice.amount + amount_per_installment,
            )

    @staticmethod
    async def create_plan(
        user_id: PydanticObjectId, year: int, month: int, expected_amount: Decimal, essencial_percent: int, personal_percent:int
    ) -> Plan:
        try:
            return await PlanRepository.create_plan(
                user_id, year, month, expected_amount, essencial_percent, personal_percent
            )
        except DuplicateKeyError as exc:
            raise ConflictError("A plan for this month already exists") from exc

    @staticmethod
    async def remove_plan(plan_id: PydanticObjectId, user_id: PydanticObjectId) -> None:
        await PlanRepository.get_plan(plan_id, user_id)
        items = await PlanItemRepository.search_item(user_id, plan_id)
        if any(item.paid for item in items):
            raise ConflictError("Unpay all items before removing the plan")
        for item in items:
            await item.delete()
        await PlanRepository.remove_plan(plan_id, user_id)

    @staticmethod
    async def add_item(
        user_id: PydanticObjectId,
        plan_id: PydanticObjectId,
        description: str,
        amount: Decimal,
        bucket: SpendingBucket,
    ) -> PlanItem:
        await PlanRepository.get_plan(plan_id, user_id)
        return await PlanItemRepository.create_item(
            user_id, plan_id, description, amount, bucket
        )

    @staticmethod
    async def update_item(
        item_id: PydanticObjectId,
        user_id: PydanticObjectId,
        description: str,
        amount: Decimal,
        bucket: SpendingBucket,
    ) -> PlanItem:
        item = await PlanItemRepository.get_item(item_id, user_id)
        if item.paid:
            raise ConflictError("Unpay the item before editing it")
        return await PlanItemRepository.update_item(
            item_id, user_id, description, amount, bucket
        )

    @staticmethod
    async def remove_item(
        item_id: PydanticObjectId, user_id: PydanticObjectId
    ) -> None:
        item = await PlanItemRepository.get_item(item_id, user_id)
        if item.paid:
            raise ConflictError("Unpay the item before removing it")
        await PlanItemRepository.remove_item(item_id, user_id)

    @staticmethod
    async def pay_item(
        item_id: PydanticObjectId,
        user_id: PydanticObjectId,
        wallet_id: PydanticObjectId | None = None,
        *,
        already_paid: bool = False,
    ) -> PlanItem:
        item = await PlanItemRepository.get_item(item_id, user_id)
        plan = await PlanRepository.get_plan(item.plan_id, user_id)
        if already_paid:
            wallet_id = None
        elif wallet_id is None:
            # Usa a carteira do grupo, se existir. O plano nunca a cria.
            name = WALLET_NAMES[item.bucket]
            wallets = await WalletRepository.search_wallet(user_id=user_id, name=name)
            if not wallets:
                raise ConflictError(f"Wallet '{name}' not found; choose a wallet")
            wallet_id = PydanticObjectId(wallets[0].id)
        else:
            await WalletRepository.get_wallet(wallet_id, user_id)

        # Para pagamento com carteira, o ID do outcome fica gravado no item.
        outcome_id = PydanticObjectId()
        paid_at = datetime.now(UTC)
        previous = await PlanItemRepository.set_payment(
            item_id,
            user_id,
            expected_paid=False,
            paid=True,
            paid_at=paid_at,
            wallet_id=wallet_id,
            outcome_id=None if already_paid else outcome_id,
            paid_without_wallet=already_paid,
        )
        if previous is None:
            raise ConflictError("Plan item has already been paid")

        if wallet_id is None:
            return await PlanItemRepository.get_item(item_id, user_id)

        debited = False
        try:
            debited = await WalletRepository.change_balance(
                wallet_id, user_id, -previous.amount
            )
            if not debited:
                raise ConflictError("The selected wallet does not have enough money")
            await OutcomeRepository.create_outcome(
                user_id=user_id,
                outcome_id=outcome_id,
                amount=previous.amount,
                money_to=previous.description,
                date=paid_at,
                category=PLAN_CATEGORY,
                description=f"Plan {plan.month:02d}/{plan.year}: {previous.description}",
            )
        except Exception:
            if debited:
                await WalletRepository.change_balance(
                    wallet_id, user_id, previous.amount
                )
            await PlanItemRepository.set_payment(
                item_id, user_id, expected_paid=True, paid=False
            )
            raise

        return await PlanItemRepository.get_item(item_id, user_id)

    @staticmethod
    async def unpay_item(
        item_id: PydanticObjectId, user_id: PydanticObjectId
    ) -> PlanItem:
        await PlanItemRepository.get_item(item_id, user_id)
        previous = await PlanItemRepository.set_payment(
            item_id, user_id, expected_paid=True, paid=False
        )
        if previous is None:
            raise ConflictError("Plan item is not paid")

        if previous.outcome_id is not None:
            try:
                await OutcomeRepository.remove_outcome(previous.outcome_id, user_id)
            except ObjectNotFoundError:
                pass  # Já removido manualmente; o saldo ainda precisa voltar.
        if previous.wallet_id is not None:
            # Se a carteira foi excluída, não há para onde devolver o valor.
            await WalletRepository.change_balance(
                previous.wallet_id, user_id, previous.amount
            )

        return await PlanItemRepository.get_item(item_id, user_id)
