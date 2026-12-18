# Експорт и инсталиране

## Среда

Версията е разработена със стандартния Godot 4.7.2 stable, GDScript и Jolt. За игра и редактиране не са нужни Blender, Python или външни плъгини. Моделите се изграждат в Godot, а аудиото е включено във формат `.res`.

1. Изтеглете [Godot 4.7.2 и стандартните export templates](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable). Инсталирайте шаблоните от **Editor → Manage Export Templates**.
2. Импортирайте `project.godot`. Уверете се, че използвате файловете от една ревизия. Производните файлове в `.godot/` се изграждат наново при първия импорт.
3. Стартирайте проекта с F5. Всички команди по-долу се изпълняват от директорията, в която е `project.godot`. Вместо `godot` може да посочите пълния път до изпълнимия файл на редактора.

```sh
mkdir -p ../builds
godot --headless --import
```

## Android

Настройте Android SDK и Java SDK от **Editor Settings → Export → Android**. Използвайте [указанията на Godot за Android](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html) за версията на редактора. За предоставения APK са използвани OpenJDK 21, Android SDK Platform Tools 37.0.3, Build Tools 35.0.0 и предварително компилираният Android шаблон на Godot. Шаблонът задава target SDK 36. Експортерът използва наличните инструменти 35.0.0 за подписване. Не е използван Gradle за собствен шаблон.

Задайте тестов ключ през редактора. При нужда създайте локален **debug** ключ извън хранилището. За Linux или macOS командата е

```sh
keytool -genkeypair -keystore "$HOME/debug.keystore" -storepass android -alias androiddebugkey -keypass android -dname "CN=Android Debug,O=Android,C=US" -keyalg RSA -keysize 2048 -validity 10000
```

Изберете този файл като Debug Keystore, задайте потребител `androiddebugkey` и парола `android`. Това е тестова идентичност. За разпространение използвайте собствен защитен ключ и отделен процес за подписване. Не публикувайте ключове или пароли в Git. Използвайте един и същ ключ при обновяване на вече инсталиран APK.

```sh
godot --headless --export-debug Android ../builds/DrazhOttam.apk
apksigner verify --verbose ../builds/DrazhOttam.apk
zipalign -c -P 16 4 ../builds/DrazhOttam.apk
adb devices
adb install -r ../builds/DrazhOttam.apk
```

Последните две команди предполагат телефон за разработка с разрешено USB отстраняване на грешки. Алтернативно копирайте APK на устройството и го отворете там. Изпълнимите архитектури са arm64-v8a и x86_64. Минималната версия в манифеста е API 24. Разрешенията за мрежа служат за ENet и за откриването на локална стая.

## Windows и Linux

```sh
godot --headless --export-release Windows ../builds/DrazhOttam.exe
godot --headless --export-release Linux ../builds/DrazhOttam.x86_64
```

Съдържанието е вградено в изпълнимите файлове. Получените файлове могат да се стартират от собствената си директория. Сървърният режим използва същия файл с аргументите `--headless -- --server --port=24567`. Вижте [мрежовото ръководство](../net/README.md).

## iOS

В `export_presets.cfg` има начална конфигурация с идентификатор `bg.filevs.drazhottam`. За действителен експорт са нужни macOS, Xcode, шаблонът за iOS и Apple Developer Team ID. В Godot изберете в Export профила за iOS, въведете своя екип и подходящ идентификатор, експортирайте Xcode проекта и изберете профил за подписване. Проверете разрешенията за локална мрежа и изискванията на iOS за UDP broadcast на устройство. При блокирано откриване тествайте с IP адрес. Този процес не е изпълняван в Linux средата.

## Ресурси и лицензи

- [Godot и неговите библиотеки](Godot-LICENSE.txt)
- [Noto Sans Bold](../assets/Noto-LICENSE.txt)
- [Инструменти за оригиналния звук и синтезираните реплики](../audio/README.md)

За тестовете с отделни работни директории и условията на измерване вижте [TESTS.md](TESTS.md).
