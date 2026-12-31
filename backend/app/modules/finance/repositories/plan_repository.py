from datetime import UTC, datetime
from decimal import Decimal

from beanie import PydanticObjectId

from app.modules.finance.exceptions import ObjectNotFoundError
from app.modules.finance.models import Plan


class PlanRepository:
    @staticmethod
    async def create_plan(
        user_id: PydanticObjectId, year: int, month: int, expected_amount: Decimal, essencial_percent: int, personal_percent: int 
    ) -> Plan:
        plan = Plan(
            user_id=user_id, year=year, month=month, expected_amount=expected_amount, essential_percent=essencial_percent, personal_percent=personal_percent
        )
        await plan.insert()
        return plan

    @staticmethod
    async def get_plan(plan_id: PydanticObjectId, user_id: PydanticObjectId) -> Plan:
        plan = await Plan.find_one(Plan.id == plan_id, Plan.user_id == user_id)
        if plan is None:
            raise ObjectNotFoundError("Plan not found")
        return plan

    @staticmethod
    async def search_plan(
        user_id: PydanticObjectId, year: int | None = None, month: int | None = None
    ) -> list[Plan]:
        filters = [Plan.user_id == user_id]
        if year is not None:
            filters.append(Plan.year == year)
        if month is not None:
            filters.append(Plan.month == month)
        return await Plan.find(*filters).sort("+year", "+month").to_list()

    @staticmethod
    async def update_plan(
        plan_id: PydanticObjectId,
        user_id: PydanticObjectId,
        expected_amount: Decimal,
        essential_percent: int | None,
        personal_percent: int | None
    ) -> Plan:
        plan = await PlanRepository.get_plan(plan_id, user_id)
        changes = {"expected_amount": expected_amount, "updated_at": datetime.now(UTC)}
        if essential_percent is not None:
            changes["essential_percent"] = essential_percent
            changes["personal_percent"] = personal_percent
        await plan.set(changes)
        
        return plan

    @staticmethod
    async def remove_plan(plan_id: PydanticObjectId, user_id: PydanticObjectId) -> None:
        plan = await PlanRepository.get_plan(plan_id, user_id)
        await plan.delete()
