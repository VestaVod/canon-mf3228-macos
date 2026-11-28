# Публикация репозитория на GitHub

Эта папка уже является готовым Git-репозиторием по содержимому. Ниже — шаги,
чтобы выложить её в открытый доступ.

## 1. Проверка перед публикацией

```sh
cd canon-mf3200-macos
make clean
make build
make test
# optional, needs a one-time SANE build:
# ./scan/build-sane.sh && ./scan/test-scan.sh
```

Убедитесь, что в папке **нет** проприетарных файлов Canon: ISO, DLL, `.pkg`
Canon, драйверов Windows, прошивок. В репозиторий должны попасть только
исходники и документация из этой папки.

Проверьте размер и состав:

```sh
du -sh .
git status --short
```

## 2. Инициализация и публикация

Вариант с GitHub CLI:

```sh
git init
git add .
git commit -m "Initial release: Canon MF3200 Series macOS CARPS driver"
gh auth login          # если ещё не выполнен вход
gh repo create canon-mf3200-macos --public --source=. --remote=origin --push
```

Вариант без `gh`:

1. Создайте пустой репозиторий `canon-mf3200-macos` на github.com.
2. Затем:

```sh
git init
git add .
git commit -m "Initial release: Canon MF3200 Series macOS CARPS driver"
git branch -M main
git remote add origin git@github.com:OWNER/canon-mf3200-macos.git
git push -u origin main
```

Замените `OWNER` на ваш GitHub-логин.

## 3. Замените OWNER в файлах

После публикации замените `OWNER` в ссылках:

- `README.md` и `README.ru.md` — команда `git clone`;
- `CHANGELOG.md` — ссылка на релиз;
- при желании добавьте badge CI:

```markdown
[![Build](https://github.com/OWNER/canon-mf3200-macos/actions/workflows/build.yml/badge.svg)](https://github.com/OWNER/canon-mf3200-macos/actions/workflows/build.yml)
```

## 4. Релиз v1.1.0

```sh
git add README.md README.ru.md CHANGELOG.md
git commit -m "docs: set repository owner links"
git tag -a v1.1.0 -m "Canon MF3200 Series macOS driver v1.1.0"
git push origin main --tags
gh release create v1.1.0 --generate-notes
```

Если хотите приложить установщик `.pkg`:

```sh
make package
# dist/Canon-MF3200-Driver-1.1.0-<arch>.pkg
gh release upload v1.1.0 dist/Canon-MF3200-Driver-1.1.0-*.pkg
```

Пакет собирается под архитектуру хоста. Для Intel нужен либо запуск
`install.sh` на Intel-Mac, либо сборка `.pkg` на Intel-машине.

`.pkg` не подписан и не нотаризован. Для установки может потребоваться
разрешение в «Системные настройки → Конфиденциальность и безопасность» либо
запуск из Терминала:

```sh
sudo installer -pkg dist/Canon-MF3200-Driver-1.1.0-*.pkg -target /
```

На macOS 27 `pkgbuild` может добавить в payload служебные AppleDouble `._*`
из-за защищённого xattr `com.apple.provenance`. Они безвредны; для полностью
чистого пакета собирайте его на более старой macOS или в CI. Основной и
рекомендуемый способ установки — `./install.sh`.

## 5. После публикации

- Включите **Issues** и **Discussions** (по желанию).
- Включите GitHub Actions: workflow `.github/workflows/build.yml` запустится
  на push/PR.
- Добавьте темы репозитория (About → Topics):
  `canon`, `mf3200`, `mf3228`, `carps`, `cups`, `sane`, `scanner`, `macos`,
  `apple-silicon`, `printer-driver`, `usb`.
- Описание репозитория:
  `Native CARPS/CUPS printing and SANE flatbed scanning for Canon MF3200 Series (MF3228) on macOS 27.`

## Лицензия

Репозиторий распространяется под **GPL-3.0**. Не удаляйте `LICENSE`,
`NOTICE.md` и заголовки copyright в исходниках: проект является производной
работой `carps-cups`, `canon-mf3110-macos` и `redjoe/carps-cups`, а сборка
сканирования использует SANE `pixma` (GPL-2.0-or-later с исключением SANE).
