from datetime import UTC, date, datetime
from decimal import Decimal

from beanie import PydanticObjectId

from app.modules.finance.exceptions import ObjectNotFoundError
from app.modules.finance.models import CreditCard


class CreditCardRepository:
    @staticmethod
    async def create_credit_card(
        user_id: PydanticObjectId,
        name: str,
        bank: str,
        limit: Decimal,
        closing_day: int,
        due_day: int,
        last_four: str,
        expiration_date: date,
    ) -> CreditCard:
        credit_card = CreditCard(
            user_id=user_id,
            name=name,
            bank=bank,
            limit=limit,
            closing_day=closing_day,
            due_day=due_day,
            last_four=last_four,
            expiration_date=expiration_date,
        )
        await credit_card.insert()
        return credit_card

    @staticmethod
    async def get_credit_card(
        credit_card_id: PydanticObjectId,
        user_id: PydanticObjectId,
    ) -> CreditCard:
        credit_card = await CreditCard.find_one(
            CreditCard.id == credit_card_id,
            CreditCard.user_id == user_id,
        )

        if credit_card is None:
            raise ObjectNotFoundError("Credit card not found")

        return credit_card

    @staticmethod
    async def remove_credit_card(
        credit_card_id: PydanticObjectId,
        user_id: PydanticObjectId,
    ) -> None:
        credit_card = await CreditCardRepository.get_credit_card(
            credit_card_id, user_id
        )
        await credit_card.delete()

    @staticmethod
    async def search_credit_card(
        user_id: PydanticObjectId,
        name: str | None = None,
        bank: str | None = None,
        limit: Decimal | None = None,
        closing_day: int | None = None,
        due_day: int | None = None,
        last_four: str | None = None,
        expiration_date: date | None = None,
    ) -> list[CreditCard]:
        filters = [CreditCard.user_id == user_id]
        if name is not None:
            filters.append(CreditCard.name == name)
        if bank is not None:
            filters.append(CreditCard.bank == bank)
        if limit is not None:
            filters.append(CreditCard.limit == limit)
        if closing_day is not None:
            filters.append(CreditCard.closing_day == closing_day)
        if due_day is not None:
            filters.append(CreditCard.due_day == due_day)
        if last_four is not None:
            filters.append(CreditCard.last_four == last_four)
        if expiration_date is not None:
            filters.append(CreditCard.expiration_date == expiration_date)

        return await CreditCard.find(*filters).to_list()

    @staticmethod
    async def update_credit_card(
        credit_card_id: PydanticObjectId,
        user_id: PydanticObjectId,
        name: str,
        bank: str,
        limit: Decimal,
        closing_day: int,
        due_day: int,
        last_four: str,
        expiration_date: date,
    ) -> None:
        credit_card = await CreditCardRepository.get_credit_card(
            credit_card_id, user_id
        )
        validated = CreditCard(
            user_id=user_id,
            name=name,
            bank=bank,
            limit=limit,
            closing_day=closing_day,
            due_day=due_day,
            last_four=last_four,
            expiration_date=expiration_date,
        )

        await credit_card.set(
            {
                "name": validated.name,
                "bank": validated.bank,
                "limit": validated.limit,
                "closing_day": validated.closing_day,
                "due_day": validated.due_day,
                "last_four": validated.last_four,
                "expiration_date": validated.expiration_date,
                "updated_at": datetime.now(UTC),
            }
        )
