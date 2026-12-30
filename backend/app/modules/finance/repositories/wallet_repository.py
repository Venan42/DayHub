from datetime import UTC, datetime
from decimal import Decimal
from typing import Literal

from beanie import PydanticObjectId

from app.modules.finance.exceptions import ObjectNotFoundError
from app.modules.finance.models import Wallet


class WalletRepository:
    @staticmethod
    async def create_wallet(
        user_id: PydanticObjectId,
        balance: Decimal,
        category: Literal["cash", "bank"],
        bank: str | None = None,
        name: str = "cash",
    ) -> Wallet:
        wallet = Wallet(
            user_id=user_id,
            balance=balance,
            category=category,
            bank=bank,
            name=name,
        )
        await wallet.insert()
        return wallet

    @staticmethod
    async def get_wallet(
        wallet_id: PydanticObjectId,
        user_id: PydanticObjectId,
    ) -> Wallet:
        wallet = await Wallet.find_one(
            Wallet.id == wallet_id,
            Wallet.user_id == user_id,
        )

        if wallet is None:
            raise ObjectNotFoundError("Wallet not found")

        return wallet

    @staticmethod
    async def remove_wallet(
        wallet_id: PydanticObjectId,
        user_id: PydanticObjectId,
    ) -> None:
        wallet = await WalletRepository.get_wallet(wallet_id, user_id)
        await wallet.delete()

    @staticmethod
    async def search_wallet(
        user_id: PydanticObjectId,
        balance: Decimal | None = None,
        category: Literal["cash", "bank"] | None = None,
        bank: str | None = None,
        name: str | None = None,
    ) -> list[Wallet]:
        filters = [Wallet.user_id == user_id]
        if balance is not None:
            filters.append(Wallet.balance == balance)
        if category is not None:
            filters.append(Wallet.category == category)
        if bank is not None:
            filters.append(Wallet.bank == bank)
        if name is not None:
            filters.append(Wallet.name == name)

        return await Wallet.find(*filters).to_list()

    @staticmethod
    async def update_wallet(
        wallet_id: PydanticObjectId,
        user_id: PydanticObjectId,
        balance: Decimal,
        category: Literal["cash", "bank"],
        bank: str | None,
        name: str,
    ) -> None:
        wallet = await WalletRepository.get_wallet(wallet_id, user_id)
        validated = Wallet(
            user_id=user_id,
            balance=balance,
            category=category,
            bank=bank,
            name=name,
        )

        await wallet.set(
            {
                "balance": validated.balance,
                "category": validated.category,
                "bank": validated.bank,
                "name": validated.name,
                "updated_at": datetime.now(UTC),
            }
        )
