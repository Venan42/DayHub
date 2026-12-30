from datetime import UTC, datetime
from decimal import Decimal

from beanie import PydanticObjectId

from app.modules.finance.exceptions import ObjectNotFoundError
from app.modules.finance.models import Income


class IncomeRepository:
    @staticmethod
    async def create_income(
        user_id: PydanticObjectId,
        amount: Decimal,
        money_from: str,
        date: datetime,
        category: str | None = None,
        description: str | None = None,
    ) -> Income:
        income = Income(
            user_id=user_id,
            amount=amount,
            money_from=money_from,
            date=date,
            category=category,
            description=description,
        )
        await income.insert()
        return income

    @staticmethod
    async def get_income(
        income_id: PydanticObjectId,
        user_id: PydanticObjectId,
    ) -> Income:
        income = await Income.find_one(
            Income.id == income_id,
            Income.user_id == user_id,
        )

        if income is None:
            raise ObjectNotFoundError("Income not found")

        return income

    @staticmethod
    async def remove_income(
        income_id: PydanticObjectId,
        user_id: PydanticObjectId,
    ) -> None:
        income = await IncomeRepository.get_income(income_id, user_id)
        await income.delete()

    @staticmethod
    async def search_income(
        user_id: PydanticObjectId,
        amount: Decimal | None = None,
        money_from: str | None = None,
        date: datetime | None = None,
        category: str | None = None,
        description: str | None = None,
        date_from: datetime | None = None,
        date_to: datetime | None = None,
    ) -> list[Income]:
        filters = [Income.user_id == user_id]
        if amount is not None:
            filters.append(Income.amount == amount)
        if money_from is not None:
            filters.append(Income.money_from == money_from)
        if date is not None:
            filters.append(Income.date == date)
        if category is not None:
            filters.append(Income.category == category)
        if description is not None:
            filters.append(Income.description == description)
        if date_from is not None:
            filters.append(Income.date >= date_from)
        if date_to is not None:
            filters.append(Income.date <= date_to)

        return await Income.find(*filters).to_list()

    @staticmethod
    async def update_income(
        income_id: PydanticObjectId,
        user_id: PydanticObjectId,
        amount: Decimal,
        money_from: str,
        date: datetime,
        category: str | None,
        description: str | None,
    ) -> None:
        income = await IncomeRepository.get_income(income_id, user_id)
        validated = Income(
            user_id=user_id,
            amount=amount,
            money_from=money_from,
            date=date,
            category=category,
            description=description,
        )

        await income.set(
            {
                "amount": validated.amount,
                "money_from": validated.money_from,
                "date": validated.date,
                "category": validated.category,
                "description": validated.description,
                "updated_at": datetime.now(UTC),
            }
        )
