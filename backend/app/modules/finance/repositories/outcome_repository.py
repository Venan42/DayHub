from datetime import UTC, datetime
from decimal import Decimal

from beanie import PydanticObjectId

from app.modules.finance.exceptions import ObjectNotFoundError
from app.modules.finance.models import Outcome


class OutcomeRepository:
    @staticmethod
    async def create_outcome(
        user_id: PydanticObjectId,
        amount: Decimal,
        money_to: str | None,
        date: datetime,
        category: str | None = None,
        description: str | None = None,
        outcome_id: PydanticObjectId | None = None,
    ) -> Outcome:
        outcome = Outcome(
            id=outcome_id,
            user_id=user_id,
            amount=amount,
            money_to=money_to,
            date=date,
            category=category,
            description=description,
        )
        await outcome.insert()
        return outcome

    @staticmethod
    async def get_outcome(
        outcome_id: PydanticObjectId,
        user_id: PydanticObjectId,
    ) -> Outcome:
        outcome = await Outcome.find_one(
            Outcome.id == outcome_id,
            Outcome.user_id == user_id,
        )

        if outcome is None:
            raise ObjectNotFoundError("Outcome not found")

        return outcome

    @staticmethod
    async def remove_outcome(
        outcome_id: PydanticObjectId,
        user_id: PydanticObjectId,
    ) -> None:
        outcome = await OutcomeRepository.get_outcome(outcome_id, user_id)
        await outcome.delete()

    @staticmethod
    async def search_outcome(
        user_id: PydanticObjectId,
        amount: Decimal | None = None,
        money_to: str | None = None,
        date: datetime | None = None,
        category: str | None = None,
        description: str | None = None,
        date_from: datetime | None = None,
        date_to: datetime | None = None,
    ) -> list[Outcome]:
        filters = [Outcome.user_id == user_id]
        if amount is not None:
            filters.append(Outcome.amount == amount)
        if money_to is not None:
            filters.append(Outcome.money_to == money_to)
        if date is not None:
            filters.append(Outcome.date == date)
        if category is not None:
            filters.append(Outcome.category == category)
        if description is not None:
            filters.append(Outcome.description == description)
        if date_from is not None:
            filters.append(Outcome.date >= date_from)
        if date_to is not None:
            filters.append(Outcome.date <= date_to)

        return await Outcome.find(*filters).to_list()

    @staticmethod
    async def update_outcome(
        outcome_id: PydanticObjectId,
        user_id: PydanticObjectId,
        amount: Decimal,
        money_to: str | None,
        date: datetime,
        category: str | None,
        description: str | None,
    ) -> None:
        outcome = await OutcomeRepository.get_outcome(outcome_id, user_id)
        validated = Outcome(
            user_id=user_id,
            amount=amount,
            money_to=money_to,
            date=date,
            category=category,
            description=description,
        )

        await outcome.set(
            {
                "amount": validated.amount,
                "money_to": validated.money_to,
                "date": validated.date,
                "category": validated.category,
                "description": validated.description,
                "updated_at": datetime.now(UTC),
            }
        )
