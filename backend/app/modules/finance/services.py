from app.modules.finance.models import (
    Income,
    Outcome,
    PiggyBank,
    Subscription,
    Wallet,
)
from decimal import Decimal
from typing import Literal
from beanie import PydanticObjectId
from datetime import datetime, timezone

class FinanceServices:
    @staticmethod
    async def create_wallet(
        user_id: PydanticObjectId,
        balance: Decimal, 
        category: Literal["cash", "bank"],
        bank: str | None = None,
        name: str = "cash"
    ) -> Wallet:
        wallet = Wallet(
            user_id=user_id,
            balance=balance,
            category=category,
            bank=bank,
            name=name
        )
        await wallet.insert()
        return wallet

    @staticmethod
    async def remove_wallet(
        wallet_id: PydanticObjectId,
        user_id: PydanticObjectId,
        ) -> None:
        wallet = await Wallet.find_one(
            Wallet.id==wallet_id,
            Wallet.user_id==user_id
            )

        if wallet is None:
            raise ValueError("Wallet not found")

        await wallet.delete()
        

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
        wallet.updated_at = datetime.now(timezone.utc)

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
        wallet.updated_at = datetime.now(timezone.utc)

        await wallet.save()
        return wallet

