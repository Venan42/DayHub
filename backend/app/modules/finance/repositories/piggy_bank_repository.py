from datetime import UTC, datetime
from decimal import Decimal

from beanie import PydanticObjectId

from app.modules.finance.exceptions import ObjectNotFoundError
from app.modules.finance.models import PiggyBank


class PiggyBankRepository:
    @staticmethod
    async def create_piggy_bank(
        user_id: PydanticObjectId,
        name: str,
        stored: Decimal,
        objective: Decimal | None = None,
        get_until: datetime | None = None,
    ) -> PiggyBank:
        piggy_bank = PiggyBank(
            user_id=user_id,
            name=name,
            stored=stored,
            objective=objective,
            get_until=get_until,
        )
        await piggy_bank.insert()
        return piggy_bank

    @staticmethod
    async def get_piggy_bank(
        piggy_bank_id: PydanticObjectId,
        user_id: PydanticObjectId,
    ) -> PiggyBank:
        piggy_bank = await PiggyBank.find_one(
            PiggyBank.id == piggy_bank_id,
            PiggyBank.user_id == user_id,
        )

        if piggy_bank is None:
            raise ObjectNotFoundError("Piggy Bank not found")

        return piggy_bank

    @staticmethod
    async def remove_piggy_bank(
        piggy_bank_id: PydanticObjectId,
        user_id: PydanticObjectId,
    ) -> None:
        piggy_bank = await PiggyBankRepository.get_piggy_bank(piggy_bank_id, user_id)
        await piggy_bank.delete()

    @staticmethod
    async def search_piggy_bank(
        user_id: PydanticObjectId,
        name: str | None = None,
        stored: Decimal | None = None,
        objective: Decimal | None = None,
        get_until: datetime | None = None,
    ) -> list[PiggyBank]:
        filters = [PiggyBank.user_id == user_id]
        if name is not None:
            filters.append(PiggyBank.name == name)
        if stored is not None:
            filters.append(PiggyBank.stored == stored)
        if objective is not None:
            filters.append(PiggyBank.objective == objective)
        if get_until is not None:
            filters.append(PiggyBank.get_until == get_until)

        return await PiggyBank.find(*filters).to_list()

    @staticmethod
    async def update_piggy_bank(
        piggy_bank_id: PydanticObjectId,
        user_id: PydanticObjectId,
        name: str,
        stored: Decimal,
        objective: Decimal | None,
        get_until: datetime | None,
    ) -> None:
        piggy_bank = await PiggyBankRepository.get_piggy_bank(piggy_bank_id, user_id)
        validated = PiggyBank(
            user_id=user_id,
            name=name,
            stored=stored,
            objective=objective,
            get_until=get_until,
        )

        await piggy_bank.set(
            {
                "name": validated.name,
                "stored": validated.stored,
                "objective": validated.objective,
                "get_until": validated.get_until,
                "updated_at": datetime.now(UTC),
            }
        )
