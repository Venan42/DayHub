from datetime import UTC, date, datetime
from decimal import Decimal

from beanie import PydanticObjectId

from app.modules.finance.exceptions import ObjectNotFoundError
from app.modules.finance.models import CreditCardInvoice


class CreditCardInvoiceRepository:
    @staticmethod
    async def create_credit_card_invoice(
        user_id: PydanticObjectId,
        credit_card_id: PydanticObjectId,
        period_start: date,
        period_end: date,
        due_date: date,
        amount: Decimal,
        paid_at: datetime | None = None,
    ) -> CreditCardInvoice:
        invoice = CreditCardInvoice(
            user_id=user_id,
            credit_card_id=credit_card_id,
            period_start=period_start,
            period_end=period_end,
            due_date=due_date,
            amount=amount,
            paid_at=paid_at,
        )
        await invoice.insert()
        return invoice

    @staticmethod
    async def get_credit_card_invoice(
        invoice_id: PydanticObjectId,
        user_id: PydanticObjectId,
    ) -> CreditCardInvoice:
        invoice = await CreditCardInvoice.find_one(
            CreditCardInvoice.id == invoice_id,
            CreditCardInvoice.user_id == user_id,
        )

        if invoice is None:
            raise ObjectNotFoundError("Credit card invoice not found")

        return invoice

    @staticmethod
    async def get_credit_card_invoice_by_due_month(
        user_id: PydanticObjectId,
        credit_card_id: PydanticObjectId,
        year: int,
        month: int,
    ) -> CreditCardInvoice:
        month_start = date(year, month, 1)
        if month == 12:
            next_month_start = date(year + 1, 1, 1)
        else:
            next_month_start = date(year, month + 1, 1)

        invoice = await CreditCardInvoice.find_one(
            CreditCardInvoice.user_id == user_id,
            CreditCardInvoice.credit_card_id == credit_card_id,
            CreditCardInvoice.due_date >= month_start,
            CreditCardInvoice.due_date < next_month_start,
        )

        if invoice is None:
            raise ObjectNotFoundError("Credit card invoice for month not found")

        return invoice

    @staticmethod
    async def remove_credit_card_invoice(
        invoice_id: PydanticObjectId,
        user_id: PydanticObjectId,
    ) -> None:
        invoice = await CreditCardInvoiceRepository.get_credit_card_invoice(
            invoice_id, user_id
        )
        await invoice.delete()

    @staticmethod
    async def search_credit_card_invoice(
        user_id: PydanticObjectId,
        credit_card_id: PydanticObjectId | None = None,
        period_start: date | None = None,
        period_end: date | None = None,
        due_date: date | None = None,
        amount: Decimal | None = None,
        paid_at: datetime | None = None,
        is_paid: bool | None = None,
    ) -> list[CreditCardInvoice]:
        filters = [CreditCardInvoice.user_id == user_id]
        if credit_card_id is not None:
            filters.append(CreditCardInvoice.credit_card_id == credit_card_id)
        if period_start is not None:
            filters.append(CreditCardInvoice.period_start == period_start)
        if period_end is not None:
            filters.append(CreditCardInvoice.period_end == period_end)
        if due_date is not None:
            filters.append(CreditCardInvoice.due_date == due_date)
        if amount is not None:
            filters.append(CreditCardInvoice.amount == amount)
        if paid_at is not None:
            filters.append(CreditCardInvoice.paid_at == paid_at)
        if is_paid is True:
            filters.append(CreditCardInvoice.paid_at != None)
        elif is_paid is False:
            filters.append(CreditCardInvoice.paid_at == None)

        return await CreditCardInvoice.find(*filters).to_list()

    @staticmethod
    async def update_credit_card_invoice(
        invoice_id: PydanticObjectId,
        user_id: PydanticObjectId,
        credit_card_id: PydanticObjectId,
        period_start: date,
        period_end: date,
        due_date: date,
        amount: Decimal,
        paid_at: datetime | None,
    ) -> None:
        invoice = await CreditCardInvoiceRepository.get_credit_card_invoice(
            invoice_id, user_id
        )
        validated = CreditCardInvoice(
            user_id=user_id,
            credit_card_id=credit_card_id,
            period_start=period_start,
            period_end=period_end,
            due_date=due_date,
            amount=amount,
            paid_at=paid_at,
        )

        await invoice.set(
            {
                "credit_card_id": validated.credit_card_id,
                "period_start": validated.period_start,
                "period_end": validated.period_end,
                "due_date": validated.due_date,
                "amount": validated.amount,
                "paid_at": validated.paid_at,
                "updated_at": datetime.now(UTC),
            }
        )
