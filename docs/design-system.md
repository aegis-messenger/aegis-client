# Дизайн-система Aegis (Material You & Кастомизация)

Документ описывает визуальную архитектуру Flutter-клиента Aegis (`app/lib/appearance.dart` → `app/lib/theme/`), ориентированную на выразительность Material You и глубокую пользовательскую настройку (в духе современных кастомных клиентов, с полностью оригинальным кодом и ассетами).

---

## 1. Принципы

1. **Material You (M3) как основа:** динамические цветовые схемы (Monet на Android 12+ через `dynamic_color`, системный акцент на desktop/iOS), семантические поверхности (`surface`, `surfaceContainerLow`, `surfaceContainer`, `surfaceContainerHigh`).
2. **Глубокая кастомизация без перегрузки:** разумные значения по умолчанию + раздел **Settings → Appearance** с живым предпросмотром чата.
3. **Синхронизация настроек:** все параметры оформления (кроме локально переопределённых) сохраняются в зашифрованном settings backup.
4. **Доступность:** уважение системного `disableAnimations` / reduced-motion, контрастность текста не ниже WCAG AA.

---

## 2. Цвета и темы

### Встроенные режимы
- **Light** — светлые тональные поверхности M3.
- **Dark** — тёмные тональные поверхности (без кислотного контраста).
- **AMOLED (Pure Black)** — `#000000` фон, `#0D0D0F` карточки и пузыри, экономия OLED-экранов.
- **Dynamic (System Monet)** — генерация `ColorScheme` из обоев ОС.

### Встроенные акценты (расширение текущего `accents`)
- `Ocean` (`#288BC0`), `Olive` (`#92B95B`), `Violet` (`#896CCD`), `Rose` (`#C76386`), `Amber` (`#D98A2B`), `Mint` (`#2E9E83`).

### Формат пользовательских тем (`.aegistheme` JSON)
```json
{
  "schema": 1,
  "name": "Midnight Slate",
  "brightness": "dark",
  "amoled": false,
  "seed": "#288BC0",
  "overrides": {
    "surface": "#10161D",
    "outgoingBubble": "#1F4E70",
    "incomingBubble": "#1B2632",
    "accent": "#76C9FA"
  },
  "geometry": {
    "bubbleRadius": 18,
    "avatarShape": "squircle"
  }
}
```

---

## 3. Плотность интерфейса (Density Presets)

| Параметр | `Compact` | `Comfortable` (по умолчанию) | `Cozy` |
|---|---|---|---|
| Высота строки чата в списке | 56 dp | 68 dp | 76 dp |
| Размер аватара в списке | 40 dp (или скрыт) | 48 dp | 52 dp |
| Превью последнего сообщения | 1 строка | 2 строки | 2 строки |
| Вертикальный отступ пузырей | 2 dp | 4 dp | 6 dp |
| Базовый размер шрифта сообщений | 14 sp | 15 sp | 16 sp |

---

## 4. Система иконки-паков (`AegisIconPack`)

Прямые вызовы `Icons.*` заменяются на токены `AegisIcons.of(context).<name>`:
- **Навигация:** `chats`, `contacts`, `settings`, `search`, `compose`, `nodes`
- **Чат:** `send`, `attach`, `voice`, `videoNote`, `stickers`, `emoji`, `reply`, `lockVerified`, `lockArchive`
- **Пакеты:**
  1. `material_rounded` (по умолчанию)
  2. `solar` (мягкая геометрия)
  3. `phosphor` (чистые штрихи)
  4. `minimal_outline` (строгий минимализм)

---

## 5. Точки расширения для плагинов в UI

- **Chat Header Badge:** статус-бейдж (например, индикатор шифрования или расширение плагина).
- **Composer Action Slot:** дополнительные кнопки в строке ввода (лимит до 2 видимых + overflow-меню).
- **Message Context Menu:** действия над сообщением (перевод, форматирование, экспорт).
- **Settings → Plugins:** список установленных плагинов, переключатели, просмотр разрешений и экран настроек плагина.
