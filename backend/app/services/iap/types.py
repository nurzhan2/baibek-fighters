"""Общие типы проверки покупок: оба стора приводятся к одному виду `StoreState`."""
from dataclasses import dataclass
from datetime import datetime

PRODUCTS = {"ai_monthly": "month", "ai_yearly": "year"}


class IapError(Exception):
    """Ошибка проверки покупки. `code` уходит клиенту как код ошибки API, `status` — HTTP-статус."""

    def __init__(self, code: str, message: str, status: int = 400):
        super().__init__(message)
        self.code, self.message, self.status = code, message, status


@dataclass
class StoreState:
    platform: str  # google / apple / mock
    store_ref: str  # purchase token / originalTransactionId
    product_id: str
    status: str  # active / grace / canceled / expired / refunded / pending
    expires_at: datetime | None
    auto_renew: bool
    tx_id: str | None  # id последнего списания (для идемпотентной записи платежа)
    purchased_at: datetime | None = None
    needs_ack: bool = False  # Google: покупку надо подтвердить (acknowledge) в течение 3 суток
