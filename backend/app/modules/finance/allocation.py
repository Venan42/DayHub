"""Divisão 50/30/20 usada pelo separate incomes e pelo planejamento."""

from decimal import Decimal
from typing import Literal, NamedTuple

SpendingBucket = Literal["essential", "personal"]

WALLET_NAMES: dict[SpendingBucket, str] = {
    "essential": "essencial",
    "personal": "personal",
}


class Allocation(NamedTuple):
    essential: Decimal
    personal: Decimal
    reserve: Decimal


def split_amount(
    amount: Decimal, essential_percent: int = 50, personal_percent: int = 30
) -> Allocation:
    essential = amount * essential_percent / Decimal(100)
    personal = amount * personal_percent / Decimal(100)
    return Allocation(essential, personal, amount - essential - personal)
