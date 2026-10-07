"""Провайдеры онлайн-оплаты. mock — рабочий (мгновенная «оплата» для демо);
kaspi и freedompay — заглушки: контракт готов, боевой вызов добавим, когда у зала
появятся реквизиты (см. docs/DECISIONS.md)."""
from dataclasses import dataclass

from app.config import settings
from app.models import Payment


@dataclass
class ProviderResult:
    status: str  # paid / pending / failed
    external_id: str | None = None
    redirect_url: str | None = None  # куда отправить клиента для оплаты


class ProviderUnavailable(Exception):
    pass


class PaymentProvider:
    name = ""

    async def create(self, payment: Payment) -> ProviderResult:
        raise NotImplementedError


class MockProvider(PaymentProvider):
    name = "mock"

    async def create(self, payment: Payment) -> ProviderResult:
        return ProviderResult(status="paid", external_id=f"mock-{payment.id}")


class KaspiProvider(PaymentProvider):
    name = "kaspi"

    async def create(self, payment: Payment) -> ProviderResult:
        # TODO(kaspi): Kaspi Pay (merchant API): создать платёж по сумме, вернуть ссылку/QR,
        # статус приходит вебхуком на /api/v1/payments/webhook/kaspi.
        raise ProviderUnavailable("Kaspi Pay пока не подключён")


class FreedomPayProvider(PaymentProvider):
    name = "freedompay"

    async def create(self, payment: Payment) -> ProviderResult:
        # TODO(freedompay): init_payment.php с подписью (pg_sig), вернуть pg_redirect_url,
        # результат приходит на result_url (вебхук).
        raise ProviderUnavailable("Freedom Pay пока не подключён")


PROVIDERS: dict[str, PaymentProvider] = {p.name: p for p in (MockProvider(), KaspiProvider(), FreedomPayProvider())}


def get_provider(name: str | None) -> PaymentProvider:
    name = name or settings.payment_provider
    if name not in PROVIDERS:
        raise ProviderUnavailable(f"Неизвестный провайдер: {name}")
    return PROVIDERS[name]
