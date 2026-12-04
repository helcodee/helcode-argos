# helcode-argos

Три минималистичные панели для [Argos](https://extensions.gnome.org/extension/1176/argos/) в GNOME:

- `NET` - Tailscale, домашний сервер, SSH и срок сертификата сайта;
- `OPS` - failed units, диск, load, RAM и обновления Fedora;
- `OC GO` - лимиты OpenCode Go: 5 часов, неделя, месяц, плюс расход за сегодня.

Панели показывают короткий заголовок, детали - в выпадающем меню. Обновление: `NET` раз в минуту, `OPS` и `OC GO` раз в 5 минут. Тяжёлые проверки кэшируются.

## Требования

- GNOME и расширение [Argos](https://extensions.gnome.org/extension/1176/argos/).
- Python 3, только стандартная библиотека.
- `tailscale` для `NET`.
- `dnf` и `systemd` для `OPS`.
- OpenCode и локальный `auth.json` для `OC GO`.

## Установка

```bash
git clone https://github.com/helcodee/helcode-argos.git
cd helcode-argos
./install.sh
```

Скрипт создаёт симлинки в `~/.config/argos` и сохраняет старые файлы как `.bak.*`.

Перезагрузите Argos:

```bash
gnome-extensions disable argos@pew.worldwidemann.com
gnome-extensions enable argos@pew.worldwidemann.com
```

Если Argos не видит симлинки, скопируйте файлы вручную:

```bash
cp argos/*.sh ~/.config/argos/
chmod +x ~/.config/argos/*.sh
```

## Настройка `NET`

Argos запускается из GNOME и не читает `export` из `.bashrc`. Создайте файл:

```bash
mkdir -p ~/.config/helcode
cp argos.env.example ~/.config/helcode/argos.env
```

и укажите свои значения:

```text
HELCODE_DEB_HOST=100.64.0.1
HELCODE_SITE=example.com
```

`HELCODE_DEB_HOST` - Tailscale-адрес домашнего сервера, `HELCODE_SITE` - домен для проверки HTTPS и сертификата. Переменные окружения имеют приоритет над файлом.

`NET` использует `tailscale status --json`; если Tailscale не запущен, панель покажет `down`.

## `OPS`

Обновления считаются через `dnf -C -q check-update` по локальному кэшу. Если панель показывает `н/д`, один раз выполните:

```bash
sudo dnf makecache
```

`OPS` рассчитан на Fedora: `systemctl`, `df`, `free` и `dnf`.

## `OC GO`

Панель читает ключ OpenCode Go из локального `~/.local/share/opencode/auth.json` или базы OpenCode. Ключ не печатается и в репозиторий не попадает.

Если панель показывает `Ключ не найден`, выполните `opencode auth login` и перезапустите Argos. Верхняя строка всегда `OC GO`; чтобы показывать недельный процент, поставьте `SHOW_PERCENT = True` в начале скрипта.

## Почему `---` сразу после заголовка

Argos считает все строки до первого `---` строками панели. Если их несколько, он переключает их каждые три секунды. Поэтому в скриптах разделитель стоит сразу после короткого заголовка, а всё остальное уходит в меню.

## Если что-то не так

- Панель не появилась - перезагрузите Argos или проверьте, что файл в `~/.config/argos` исполняемый.
- `NET` показывает `down` - проверьте `tailscale status`.
- `OPS` показывает `н/д` - выполните `sudo dnf makecache`.
- `OC GO` показывает `Ключ не найден` - выполните `opencode auth login`.
- Панель дёргается - проверьте, что `---` стоит сразу после заголовка.

## Лицензия

MIT, см. `LICENSE`.
