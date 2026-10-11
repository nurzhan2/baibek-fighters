"""s18: живая проверка на запущенном бэкенде (:8010, dev-сид owner/owner123, код SMS 0000) + скриншоты админки
в docs/screens/s18/admin-*.png. Создаёт тестовые данные с пометкой «S18TEST», проверяет весь путь клиента и сотрудника,
снимает страницы админки и в конце всё удаляет — база остаётся как была.

Запуск: backend\\.venv\\Scripts\\python backend\\scripts\\s18_live_check.py"""
import asyncio
import os
import re
import sys
from datetime import date, timedelta

import httpx
from playwright.sync_api import sync_playwright

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), '..')))

BASE = os.environ.get('ADMIN_URL', 'http://127.0.0.1:8010')
API = BASE + '/api/v1'
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'docs', 'screens', 's18'))
BUYER, FRIEND = '+77000018001', '+77000018002'
log: list[str] = []


def ok(cond, what):
    log.append(('OK   ' if cond else 'FAIL ') + what)
    print(log[-1])
    if not cond:
        raise SystemExit(1)


def client_login(c: httpx.Client, phone: str) -> dict:
    c.post(API + '/auth/otp/request', json={'phone': phone}).raise_for_status()
    r = c.post(API + '/auth/otp/verify', json={'phone': phone, 'code': '0000', 'consent': True})
    r.raise_for_status()
    h = {'Authorization': 'Bearer ' + r.json()['access_token']}
    c.post(API + '/me/onboarding', json={'name': 'S18TEST Покупатель' if phone == BUYER else 'S18TEST Друг'}, headers=h)
    return h


def admin_session(c: httpx.Client, login='owner', password='owner123') -> str:
    r = c.post(BASE + '/admin/login', data={'login': login, 'password': password}, follow_redirects=True)
    m = re.search(r'name="csrf" value="([^"]+)"', r.text)
    ok(m is not None, f'вход в админку ({login})')
    return m.group(1)


def main():
    today = date.today()
    with httpx.Client(timeout=30) as adm, httpx.Client(timeout=30) as cl:
        csrf = admin_session(adm)
        plans = cl.get(API + '/app/config')  # прогрев
        hb = client_login(cl, BUYER)
        plan = cl.get(API + '/plans', headers=hb).json()['items'][0]

        # 1. промокод: создаёт владелец, применяется в приложении и в Staff
        adm.post(BASE + '/admin/promos/save', data={'csrf': csrf, 'code': 'S18TEST15', 'kind': 'percent', 'value': '15',
                                                    'max_uses': '50', 'max_uses_per_user': '1', 'active': 'on',
                                                    'note': 'S18TEST живая проверка'})
        q = cl.post(API + '/promo/check', json={'code': 's18test15', 'plan_id': plan['id']}, headers=hb).json()
        ok(q.get('amount') == plan['price'] * 85 // 100, f"промокод: {plan['price']} → {q.get('amount')}")
        bad = cl.post(API + '/promo/check', json={'code': 'NOPE-S18', 'plan_id': plan['id']}, headers=hb)
        ok(bad.json()['error']['code'] == 'promo_not_found', 'неизвестный промокод → promo_not_found')

        # 2. подарок с промокодом → получатель активирует
        r = cl.post(API + '/gifts', headers=hb, json={'plan_id': plan['id'], 'recipient_name': 'Друг', 'recipient_phone': FRIEND,
                                                      'message': 'С днём рождения!', 'promo_code': 'S18TEST15'})
        ok(r.status_code == 201, f'покупка подарка {r.status_code}')
        gift = r.json()['gift']
        ok(gift['amount'] == plan['price'] * 85 // 100 and gift['status'] == 'active', f"подарок {gift['code']} за {gift['amount']} ₸")
        page = httpx.get(BASE + '/gift/' + gift['code'])
        ok(page.status_code == 200 and gift['code'] in page.text and FRIEND not in page.text, 'открытка /gift/<код> без телефона')
        hf = client_login(cl, FRIEND)
        ok(cl.get(API + '/home', headers=hf).json()['gifts_received'] == 1, 'у получателя на главной «Вам подарили»')
        red = cl.post(API + '/gifts/redeem', headers=hf, json={'code': gift['code']}).json()
        ok(red['membership']['status'] == 'active', 'подарок активирован — абонемент получателя')

        # 3. соревнования: турнир → «я участвую» → тренер подтверждает → результат и медаль
        adm.post(BASE + '/admin/tournaments/save', data={'csrf': csrf, 'name': 'S18TEST Кубок', 'date': (today + timedelta(days=12)).isoformat(),
                                                          'city': 'Алматы', 'discipline': 'Бокс', 'link_url': 'https://example.kz/polozhenie',
                                                          'description': 'Взвешивание накануне.', 'active': 'on'})
        lst = cl.get(API + '/tournaments', headers=hb).json()
        t = next(x for x in lst['upcoming'] if x['name'] == 'S18TEST Кубок')
        ok(cl.post(API + f"/tournaments/{t['id']}/apply", headers=hb, json={'weight_class': 'до 75 кг'}).status_code == 201, '«Я участвую»')
        det = adm.get(BASE + f"/admin/tournaments/{t['id']}").text
        eid = re.search(r'/entries/(\d+)"', det).group(1)
        adm.post(BASE + f"/admin/tournaments/{t['id']}/entries/{eid}", data={'csrf': csrf, 'status': 'going'})
        me = cl.get(API + '/me', headers=hb).json()['profiles'][0]['id']
        adm.post(BASE + f"/admin/tournaments/{t['id']}/results/save", data={'csrf': csrf, 'profile_id': str(me), 'place': '1', 'category': 'до 75 кг'})
        board = cl.get(API + '/results', headers=hb).json()
        ok(any(r['me'] and r['place'] == 1 for r in board['items']), 'результат на доске зала')
        ach = {a['code']: a['earned'] for a in cl.get(API + '/achievements', headers=hb).json()['items']}
        ok(ach.get('medal_gold') and ach.get('first_tournament'), 'медаль → ачивка в профиле')

        # 4. семья и шаблоны
        kid = cl.post(API + '/profiles', headers=hb, json={'name': 'S18TEST Ребёнок', 'birth_date': today.replace(year=today.year - 8).isoformat(),
                                                           'parent_consent': True}).json()
        fam = cl.get(API + '/family', headers=hb).json()['items']
        ok(len(fam) == 2 and fam[1]['profile']['id'] == kid['id'], 'семья: родитель + ребёнок')
        home = cl.get(API + '/home', headers=hb).json()
        ok(home['birthday'] and home['birthday']['is_child'], f"день рождения ребёнка на главной родителя: «{home['birthday']['title']}»")

        # 5. скриншоты админки
        os.makedirs(OUT, exist_ok=True)
        with sync_playwright() as p:
            b = p.chromium.launch()
            pg = b.new_page(viewport={'width': 1280, 'height': 900})
            pg.goto(BASE + '/admin/login')
            pg.fill('input[name=login]', 'owner')
            pg.fill('input[name=password]', 'owner123')
            pg.click('button')
            pg.wait_for_load_state('networkidle')
            for name, url in [('admin-01-promos', '/admin/promos'), ('admin-02-gifts', '/admin/gifts'),
                              ('admin-03-tournaments', '/admin/tournaments'), ('admin-04-tournament', f"/admin/tournaments/{t['id']}"),
                              ('admin-05-templates-birthday', '/admin/templates'), ('admin-06-analytics-money', '/admin/analytics/money?period=today'),
                              ('admin-07-analytics-trainers', '/admin/analytics/trainers'), ('admin-08-settings', '/admin/settings')]:
                pg.goto(BASE + url)
                pg.wait_for_load_state('networkidle')
                if name == 'admin-05-templates-birthday':
                    pg.locator('text=День рождения клиента').first.scroll_into_view_if_needed()
                pg.screenshot(path=os.path.join(OUT, name + '.png'), full_page=name not in ('admin-05-templates-birthday', 'admin-08-settings'))
            mob = b.new_page(viewport={'width': 390, 'height': 844}, device_scale_factor=2)
            mob.goto(BASE + '/gift/' + gift['code'])
            mob.screenshot(path=os.path.join(OUT, 'site-01-gift-card-redeemed.png'), full_page=True)
            b.close()
        ok(True, 'скриншоты админки сохранены')

    asyncio.run(cleanup())
    print('\n'.join(log))


async def cleanup():
    """Удаляем всё с пометкой S18TEST и тестовые номера — каскадом уходят профили, абонементы, платежи, заявки."""
    from sqlalchemy import delete, select, update
    from app.db import SessionLocal
    from app.models import Gift, Payment, PromoCode, TgOutbox, Tournament, User
    async with SessionLocal() as s:
        uids = [u for (u,) in (await s.execute(select(User.id).where(User.phone.in_([BUYER, FRIEND])))).all()]
        promo_ids = [p for (p,) in (await s.execute(select(PromoCode.id).where(PromoCode.code.like('S18TEST%')))).all()]
        await s.execute(delete(Gift).where(Gift.buyer_user_id.in_(uids or [0])))
        await s.execute(delete(Payment).where(Payment.user_id.in_(uids or [0])))
        await s.execute(update(Payment).where(Payment.promo_id.in_(promo_ids or [0])).values(promo_id=None))
        await s.execute(delete(PromoCode).where(PromoCode.id.in_(promo_ids or [0])))
        await s.execute(delete(Tournament).where(Tournament.name.like('S18TEST%')))
        await s.execute(delete(TgOutbox).where(TgOutbox.text.like('%S18TEST%')))  # заявка «я участвую» для бота
        await s.execute(delete(User).where(User.id.in_(uids or [0])))
        await s.commit()
    log.append('OK   тестовые данные удалены')


if __name__ == '__main__':
    main()
