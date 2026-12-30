from datetime import UTC, datetime
from decimal import Decimal
from typing import Literal

from beanie import PydanticObjectId

from app.modules.finance.exceptions import ObjectNotFoundError
from app.modules.finance.models import Subscription


class SubscriptionRepository:
    @staticmethod
    async def create_subscription(
        user_id: PydanticObjectId,
        brand_name: str,
        amount: Decimal,
        billing_cycle: Literal["monthly", "yearly"],
        date_assigned: datetime,
        is_active: bool = True,
    ) -> Subscription:
        subscription = Subscription(
            user_id=user_id,
            brand_name=brand_name,
            amount=amount,
            billing_cycle=billing_cycle,
            date_assigned=date_assigned,
            is_active=is_active,
        )
        await subscription.insert()
        return subscription

    @staticmethod
    async def get_subscription(
        subscription_id: PydanticObjectId,
        user_id: PydanticObjectId,
    ) -> Subscription:
        subscription = await Subscription.find_one(
            Subscription.id == subscription_id,
            Subscription.user_id == user_id,
        )

        if subscription is None:
            raise ObjectNotFoundError("Subscription not found")

        return subscription

    @staticmethod
    async def remove_subscription(
        subscription_id: PydanticObjectId,
        user_id: PydanticObjectId,
    ) -> None:
        subscription = await SubscriptionRepository.get_subscription(
            subscription_id, user_id
        )
        await subscription.delete()

    @staticmethod
    async def search_subscription(
        user_id: PydanticObjectId,
        brand_name: str | None = None,
        amount: Decimal | None = None,
        billing_cycle: Literal["monthly", "yearly"] | None = None,
        date_assigned: datetime | None = None,
        is_active: bool | None = None,
    ) -> list[Subscription]:
        filters = [Subscription.user_id == user_id]
        if brand_name is not None:
            filters.append(Subscription.brand_name == brand_name)
        if amount is not None:
            filters.append(Subscription.amount == amount)
        if billing_cycle is not None:
            filters.append(Subscription.billing_cycle == billing_cycle)
        if date_assigned is not None:
            filters.append(Subscription.date_assigned == date_assigned)
        if is_active is not None:
            filters.append(Subscription.is_active == is_active)

        return await Subscription.find(*filters).to_list()

    @staticmethod
    async def update_subscription(
        subscription_id: PydanticObjectId,
        user_id: PydanticObjectId,
        brand_name: str,
        amount: Decimal,
        billing_cycle: Literal["monthly", "yearly"],
        date_assigned: datetime,
        is_active: bool,
    ) -> None:
        subscription = await SubscriptionRepository.get_subscription(
            subscription_id, user_id
        )
        validated = Subscription(
            user_id=user_id,
            brand_name=brand_name,
            amount=amount,
            billing_cycle=billing_cycle,
            date_assigned=date_assigned,
            is_active=is_active,
        )

        await subscription.set(
            {
                "brand_name": validated.brand_name,
                "amount": validated.amount,
                "billing_cycle": validated.billing_cycle,
                "date_assigned": validated.date_assigned,
                "is_active": validated.is_active,
                "updated_at": datetime.now(UTC),
            }
        )
