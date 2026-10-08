"""docs/screens/<SHOTS>/compare-<экран>.png: слева кроп референса, справа наш экран (одной высоты)."""
import os
from PIL import Image

V = os.environ.get('SHOTS', 'v4')

D = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'docs'))
PAIRS = {
    'login': ('sporty-login', '02-login-phone'),
    'onboarding': ('sporty-onboarding', '09-onboarding-sections'),
    'onboarding-welcome': ('sporty-onboarding', '04-onboarding-welcome'),
    'onboarding-goal': ('sporty-onboarding', '08-onboarding-goal'),
    'home': ('sporty-home', '11-home'),
    'news': ('dunkra-feed', '13b-news'),
    'qr': ('sporty-login', '14-qr'),
    'schedule': ('dunkra-games', '16-schedule'),
}
for name, (ref, ours) in PAIRS.items():
    a = Image.open(f'{D}/refs/crops/{ref}.png').convert('RGB')
    b = Image.open(f'{D}/screens/{V}/{ours}.png').convert('RGB')
    h = 1688
    a = a.resize((round(a.width * h / a.height), h), Image.LANCZOS)
    b = b.resize((round(b.width * h / b.height), h), Image.LANCZOS)
    out = Image.new('RGB', (a.width + b.width + 40, h), (40, 40, 40))
    out.paste(a, (0, 0))
    out.paste(b, (a.width + 40, 0))
    out.save(f'{D}/screens/{V}/compare-{name}.png')
    print(name, out.size)
