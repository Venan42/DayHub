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


def split_amount(amount: Decimal) -> Allocation:
    essential = amount * Decimal("0.5")
    personal = amount * Decimal("0.3")

    return Allocation(essential, personal, amount - essential - personal)
