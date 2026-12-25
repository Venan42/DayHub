from datetime import UTC, datetime
from decimal import Decimal
from typing import Literal

from beanie import PydanticObjectId

from app.modules.finance.models import (
    Wallet,
    Subscription
)


class FinanceServices:
    @staticmethod
    async def add_money(
        wallet_id: PydanticObjectId,
        user_id: PydanticObjectId, 
        amount: Decimal
        ) -> Wallet:

        if amount <= 0:
            raise ValueError("Amount must be greater than zero")

        wallet = await Wallet.find_one(
            Wallet.id == wallet_id,
            Wallet.user_id==user_id
            )

        if wallet is None:
            raise ValueError("Wallet not found")
        
        wallet.balance += amount
        wallet.updated_at = datetime.now(UTC)

        await wallet.save()
        return wallet

    @staticmethod
    async def sub_money(
        wallet_id: PydanticObjectId,
        user_id: PydanticObjectId, 
        amount: Decimal
        ) -> Wallet:

        if amount <= 0:
            raise ValueError("Amount must be greater than zero")

        wallet = await Wallet.find_one(
            Wallet.id == wallet_id,
            Wallet.user_id==user_id
            )

        if wallet is None:
            raise ValueError("Wallet not found")

        if wallet.balance < amount:
            raise ValueError("Amount to subtract is bigger than balance in the wallet.")

        wallet.balance -= amount
        wallet.updated_at = datetime.now(UTC)

        await wallet.save()
        return wallet
