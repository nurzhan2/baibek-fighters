# Фото для приложения — промпты для генерации

Куда класть: `mobile/assets/photos/` строго с этими именами (png или jpg). Приложение подхватит само.
Общий стиль (уже вписан в каждый промпт): cinematic sports photography, dark moody background, dramatic rim light, warm orange + subtle lime-green accents, motion blur, sweat and dust particles, photorealistic, no text, no logos, no watermarks.

| Файл | Формат | Экран |
|---|---|---|
| login_hero | 1024×1536 | вход |
| onb_welcome | 1024×1536 | онбординг 1 |
| onb_goal | 1024×1536 | онбординг цель |
| onb_sections | 1024×1536 | онбординг секции |
| sec_mma, sec_boxing, sec_wrestling, sec_kickboxing, sec_grappling, sec_kids | 1536×1024 | карточки секций, тарифы, ближайшая тренировка |
| hero_inline | 1024×1024, прозрачный фон | вставка в заголовок главной |
| news_tournament, news_camp | 1536×1024 | новости |
| qr_bg | 1024×1536 | фон экрана QR (очень тёмный) |

Промпты — в сообщении заказчику (чат) и ниже.

```
STYLE = cinematic sports photography, dark moody background, dramatic rim light, warm orange and subtle lime-green accents, motion blur, sweat and dust particles in the air, photorealistic, shot on 35mm, no text, no logos, no watermarks

login_hero (1024x1536): A Central Asian male boxer throwing a powerful right cross straight toward the camera in a dark boxing gym, red gloves, strong motion blur on the arm, intense focused face in sharp focus, sweat drops flying, lower third of the frame fades into pure black for text. STYLE

onb_welcome (1024x1536): Close-up of a fighter's hands wrapping white hand wraps before training, dim gym, warm side light, chalk dust in the air, top half dark, background bokeh of punching bags. STYLE

onb_goal (1024x1536): Silhouette of an athletic fighter shadowboxing in a dark empty gym, single orange spotlight from above, dust swirling around, long shadow on the floor, lots of black negative space in the bottom half. STYLE

onb_sections (1024x1536): Boxing gloves, MMA gloves, a wrestling headgear and a jump rope flying in the air against a dark background, frozen in motion, dramatic lighting, sparks and dust particles, objects in the upper half, bottom half fades to black. STYLE

sec_mma (1536x1024): Two MMA fighters clinching against the cage of an octagon, sweat and motion, view through the chain-link fence, arena lights in the background. STYLE

sec_boxing (1536x1024): Boxer hitting a heavy bag in a gritty gym, bag swinging, motion blur, chalk dust exploding from the impact. STYLE

sec_wrestling (1536x1024): Two freestyle wrestlers in singlets in a takedown on a wrestling mat, low angle, intense effort, gym lights above. STYLE

sec_kickboxing (1536x1024): Kickboxer throwing a high roundhouse kick at pads held by a coach, leg in motion blur, dark gym. STYLE

sec_grappling (1536x1024): Two grapplers in rash guards on a mat, one applying a submission hold, top-down angle, dramatic overhead light. STYLE

sec_kids (1536x1024): Group of children aged 8-12 in a bright but moody martial arts class, practicing stances with a coach, joyful and focused, safe friendly atmosphere, gloves and mats. STYLE

hero_inline (1024x1024, transparent background PNG): Cut-out of a fighter in mid-punch, full body, isolated on a fully transparent background, no shadow, sharp edges. Cinematic sports photography lighting, warm orange rim light, photorealistic, no text.

news_tournament (1536x1024): Boxing ring in a packed arena at night, spotlights cutting through smoke, crowd silhouettes, a referee raising a winner's hand. STYLE

news_camp (1536x1024): Group of fighters running uphill on a mountain trail at sunrise near Almaty, snowy peaks in the background, breath vapor, training camp atmosphere. STYLE




qr_bg (1024x1536): Extremely dark abstract background of an empty boxing ring at night, only faint rim light on the ropes, almost black, subtle orange glow at the very top. STYLE
```

Фото тренеров НЕ генерируем (решение заказчика): тренеры показываются с инициалами в круге surface3, реальные фото загружаются через админку позже.
