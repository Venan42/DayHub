from datetime import UTC, datetime
from decimal import Decimal

from beanie import PydanticObjectId
from pymongo import ReturnDocument

from app.modules.finance.allocation import SpendingBucket
from app.modules.finance.exceptions import ObjectNotFoundError
from app.modules.finance.models import PlanItem


class PlanItemRepository:
    @staticmethod
    async def create_item(
        user_id: PydanticObjectId,
        plan_id: PydanticObjectId,
        description: str,
        amount: Decimal,
        bucket: SpendingBucket,
        subscription_id: PydanticObjectId | None = None,
    ) -> PlanItem:
        item = PlanItem(
            user_id=user_id,
            plan_id=plan_id,
            subscription_id=subscription_id,
            description=description,
            amount=amount,
            bucket=bucket,
        )
        await item.insert()
        return item

    @staticmethod
    async def get_item(
        item_id: PydanticObjectId, user_id: PydanticObjectId
    ) -> PlanItem:
        item = await PlanItem.find_one(
            PlanItem.id == item_id, PlanItem.user_id == user_id
        )
        if item is None:
            raise ObjectNotFoundError("Plan item not found")
        return item

    @staticmethod
    async def search_item(
        user_id: PydanticObjectId, plan_id: PydanticObjectId
    ) -> list[PlanItem]:
        return await PlanItem.find(
            PlanItem.user_id == user_id, PlanItem.plan_id == plan_id
        ).to_list()

    @staticmethod
    async def update_item(
        item_id: PydanticObjectId,
        user_id: PydanticObjectId,
        description: str,
        amount: Decimal,
        bucket: SpendingBucket,
    ) -> PlanItem:
        item = await PlanItemRepository.get_item(item_id, user_id)
        await item.set(
            {
                "description": description,
                "amount": amount,
                "bucket": bucket,
                "updated_at": datetime.now(UTC),
            }
        )
        return item

    @staticmethod
    async def remove_item(
        item_id: PydanticObjectId, user_id: PydanticObjectId
    ) -> None:
        item = await PlanItemRepository.get_item(item_id, user_id)
        await item.delete()

    @staticmethod
    async def set_payment(
        item_id: PydanticObjectId,
        user_id: PydanticObjectId,
        *,
        expected_paid: bool,
        paid: bool,
        paid_at: datetime | None = None,
        wallet_id: PydanticObjectId | None = None,
        outcome_id: PydanticObjectId | None = None,
        paid_without_wallet: bool = False,
    ) -> PlanItem | None:
        """Troca o estado de pagamento de forma atômica.

        Retorna o item como era antes, ou None se ele não estava no estado
        esperado (evita pagar ou estornar duas vezes).
        """
        previous = await PlanItem.get_pymongo_collection().find_one_and_update(
            {"_id": item_id, "user_id": user_id, "paid": expected_paid},
            {
                "$set": {
                    "paid": paid,
                    "paid_without_wallet": paid_without_wallet,
                    "paid_at": paid_at,
                    "wallet_id": wallet_id,
                    "outcome_id": outcome_id,
                    "updated_at": datetime.now(UTC),
                }
            },
            return_document=ReturnDocument.BEFORE,
        )
        return None if previous is None else PlanItem.model_validate(previous)
