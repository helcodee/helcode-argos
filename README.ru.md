# helcode-argos

[English](README.md)

Три небольшие панели для [Argos](https://extensions.gnome.org/extension/1176/argos/) в GNOME:

- **NET** - Tailscale, домашний сервер, SSH и срок сертификата сайта;
- **OPS** - failed units, диск, load, RAM и обновления Fedora;
- **OC GO** - лимиты OpenCode Go (5 часов, неделя, месяц) и расход за сегодня.

В панели только короткий заголовок, остальное - в выпадающем меню. `NET` обновляется раз в минуту, `OPS` и `OC GO` - раз в 5 минут. Тяжёлые проверки кэшируются.

## Скриншоты

| NET | OPS | OC GO |
|:--:|:--:|:--:|
| <img src="docs/net.png" width="240" alt="Панель NET: Tailscale, домашний сервер и сертификат сайта"> | <img src="docs/ops.png" width="240" alt="Панель OPS: failed units, диск, RAM и обновления Fedora"> | <img src="docs/oc-go.png" width="240" alt="Панель OpenCode Go: лимиты и расход"> |

Демо-конфигурация: `100.64.0.0` и `example.com` - заглушки, не реальные адреса.

## Требования

- Linux, GNOME Shell 45-50 и Argos.
- Python 3.8+ (только стандартная библиотека).
- `tailscale` для `NET`.
- `dnf` и `systemd` для `OPS`.
- OpenCode с локальным `auth.json` для `OC GO`.

## Установка

Все панели:

```bash
git clone https://github.com/helcodee/helcode-argos.git
cd helcode-argos
./install.sh
```

По одной:

```bash
./install.sh net
./install.sh ops
./install.sh oc
```

`oc` и `opencode` - одно и то же. Остальные панели при этом не трогаются.

Если Argos не видит симлинки:

```bash
./install.sh --copy net
```

Удалить:

```bash
./install.sh --uninstall net
./install.sh --uninstall all
```

После установки перезагрузите Argos:

```bash
gnome-extensions disable argos@pew.worldwidemann.com
gnome-extensions enable argos@pew.worldwidemann.com
```

## Настройка

### NET

Argos запускается из GNOME и не видит `export` из `.bashrc`. Используйте файл:

```bash
mkdir -p ~/.config/helcode
cp argos.env.example ~/.config/helcode/argos.env
```

```text
HELCODE_DEB_HOST=100.64.0.1
HELCODE_DEB_PORT=22
HELCODE_SITE=example.com
```

`HELCODE_DEB_HOST` - Tailscale-адрес сервера, `HELCODE_DEB_PORT` - SSH-порт, `HELCODE_SITE` - домен для HTTPS и сертификата. Переменные окружения имеют приоритет над файлом.

### OPS

Обновления считаются через `dnf -C -q check-update` по локальному кэшу. Если видите `н/д`, выполните:

```bash
sudo dnf makecache
```

`OPS` рассчитан на Fedora: `systemctl`, `df`, `free`, `dnf`.

### OC GO

Ключ читается из `~/.local/share/opencode/auth.json` или базы OpenCode. В репозитории ключей нет. Если панель пишет `Ключ не найден`, выполните `opencode auth login` и перезагрузите Argos. Верхняя строка всегда `OC GO`; для недельного процента поставьте `SHOW_PERCENT = True` в скрипте.

## Совместимость

| Компонент | Поддержка |
|---|---|
| GNOME Shell | 45-50 (по метаданным Argos); проверено на 50.6 |
| Argos | текущее расширение с extensions.gnome.org |
| Python | 3.8+; проверено на 3.14 |
| `NET` | Linux + Tailscale, SSH-порт настраивается |
| `OPS` | Fedora с `dnf` и `systemd` |
| `OC GO` | OpenCode v2 с авторизацией OpenCode Go |

Ограничения:

- `OPS` только для Fedora. На Debian/Arch замените команду обновления.
- `OC GO` использует endpoint лимитов OpenCode Go; это не стабильный публичный API.
- Если Argos не видит симлинки, используйте `--copy`.
- `NET` проверяет SSH-порт; закрытый порт не всегда значит, что сервер лежит.

## Как это работает

Argos считает все строки до первого `---` заголовком панели. Если их несколько, он переключает их каждые 3 секунды. Поэтому `---` стоит сразу после короткого заголовка.

Скрипты - обычные исполняемые файлы: запустились, вывели текст, вышли. Без демонов, root и фоновых сервисов.

## Если что-то не так

- Панель не появилась - проверьте, что файл исполняемый и лежит в `~/.config/argos`; перезагрузите Argos или используйте `--copy`.
- Заголовок переключается - перед `---` несколько строк; оставьте одну.
- `NET` показывает `down` - проверьте `tailscale status`, `HELCODE_DEB_HOST` и `HELCODE_DEB_PORT`.
- `OPS` показывает `н/д` - выполните `sudo dnf makecache`.
- `OC GO` показывает `Ключ не найден` - выполните `opencode auth login`.
- Предупреждение о сертификате - проверьте `HELCODE_SITE`.

## Безопасность

- В репозитории нет токенов, ключей и личных адресов.
- `OC GO` читает локальный ключ OpenCode и отправляет его только на `opencode.ai`.
- `argos.env` содержит хост, порт и домен, не секреты.
- Скрипты работают от вашего пользователя, root не нужен.

## Автор

Дамир / Helcode. Telegram: [@helcode](https://t.me/helcode) · Сайт: [helcode.ru](https://helcode.ru)

## Лицензия

MIT, см. `LICENSE`.
