"""Юридические документы: шаблоны ru/kk из app/legal/*.md + реквизиты зала из настроек (s9).
Зал может заменить любой текст в админке («Бренд и контакты → Тексты»); пусто = берём шаблон."""
from html import escape
from pathlib import Path

from app.config import settings

# Версия юридических документов. Меняется при правке шаблонов по существу — клиенты увидят «Обновились документы»
# и подтвердят согласие заново (users.consent_version != LEGAL_VERSION).
LEGAL_VERSION = "2026-10-11"
LEGAL_DATE = "11.10.2026"

DIR = Path(__file__).resolve().parent.parent / "legal"

# slug страницы → (файл шаблона, ключ переопределения в настройках или None, заголовок ru, заголовок kk)
DOCS: dict[str, tuple[str, str | None, str, str]] = {
    "privacy": ("privacy", "privacy_text", "Политика конфиденциальности", "Құпиялылық саясаты"),
    "terms": ("terms", "terms_text", "Пользовательское соглашение", "Пайдаланушы келісімі"),
    "offer": ("offer", "offer_text", "Публичная оферта", "Жария оферта"),
    "consent": ("consent_pd", None, "Согласие на обработку персональных данных",
                "Жеке деректерді өңдеуге келісім"),
    "parent-consent": ("consent_parent", None, "Согласие законного представителя",
                       "Заңды өкілдің келісімі"),
}
MISSING = {"ru": "[не указано]", "kk": "[көрсетілмеген]"}


def template_text(slug: str, lang: str) -> str:
    base = DOCS[slug][0]
    path = DIR / f"{base}_{'kk' if lang == 'kk' else 'ru'}.md"
    return path.read_text(encoding="utf-8")


def context(cfg: dict, lang: str) -> dict[str, str]:
    miss = MISSING[lang]
    phones = cfg.get("phones") or []
    phones = ", ".join(p for p in phones if p) if isinstance(phones, list) else str(phones)
    ctx = {
        "gym_name": cfg.get("gym_name"), "legal_form": cfg.get("legal_form"), "legal_name": cfg.get("legal_name"),
        "bin": cfg.get("bin"), "legal_address": cfg.get("legal_address"),
        "address": (cfg.get("address_kk") if lang == "kk" else "") or cfg.get("address"), "phones": phones,
        "email": cfg.get("email"), "bank_name": cfg.get("bank_name"), "iban": cfg.get("iban"), "bik": cfg.get("bik"),
        "site_url": settings.public_base_url,
    }
    out = {k: (str(v).strip() if v else miss) for k, v in ctx.items()}
    out["legal_version"], out["legal_date"] = LEGAL_VERSION, LEGAL_DATE
    return out


def render_text(slug: str, cfg: dict, lang: str) -> str:
    """Текст документа с подставленными реквизитами. Своё (из админки) — как есть, без подстановок."""
    override_key = DOCS[slug][1]
    if override_key:
        own = (cfg.get(f"{override_key}_kk") if lang == "kk" else "") or cfg.get(override_key) or ""
        if own.strip():
            return own
    text = template_text(slug, lang)
    for k, v in context(cfg, lang).items():
        text = text.replace("{{" + k + "}}", v)
    return text


def to_html(text: str) -> str:
    """Простая разметка: «# заголовок», «- список», «**жирный**», остальное — абзацы."""
    out, in_list = [], False
    for line in escape(text or "").splitlines():
        line = line.rstrip()
        if line.startswith("- "):
            if not in_list:
                out.append("<ul>")
                in_list = True
            out.append(f"<li>{line[2:]}</li>")
            continue
        if in_list:
            out.append("</ul>")
            in_list = False
        if line.startswith("#"):
            out.append(f"<h2>{line.lstrip('# ')}</h2>")
        elif line:
            out.append(f"<p>{line}</p>")
    if in_list:
        out.append("</ul>")
    html = "\n".join(out)
    # **жирный** → <b>…</b> (пары; одиночные маркеры просто убираем)
    parts = html.split("**")
    if len(parts) > 1:
        html = parts[0] + "".join(("<b>" if i % 2 == 0 else "</b>") + p for i, p in enumerate(parts[1:]))
        if html.count("<b>") > html.count("</b>"):
            html += "</b>"
    return html
