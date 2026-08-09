# KOMPAS-3D v25 Study в CrossOver / Wine на macOS

Эта инструкция описывает конфигурацию, с которой **KOMPAS-3D v25 Study x64** прошёл запуск в CrossOver на Apple Silicon. Она также применима к обычному Wine: меняется только путь к префиксу и способ запуска.

> [!warning]
> Это экспериментальная настройка Wine. Перед началом обязательно сделайте копию бутылки (CrossOver) или всего `WINEPREFIX` (Wine). Все DLL ниже нужны **x64** и кладутся только в `system32`, не в `syswow64`.

## Что исправляем

У KOMPAS есть C++/CLI и WPF-части. С обычными встроенными DLL Wine запуск останавливался на:

```text
err:mscoree:FixupVTableEntry flags 0x1
unsupported vtable fixup flags 0
```

После обхода этого барьера Wine Mono давал `InvalidProgramException`. Переход на native CLR снял обе проблемы, но затем KOMPAS падал так:

```text
Unhandled exception: unimplemented function vcomp140.dll._vcomp_for_dynamic_init_i8
```

Рабочее сочетание:

| Компонент | Режим |
| --- | --- |
| .NET Framework | установленный native .NET Framework 4.8 x64 |
| `mscoree.dll` | native Microsoft x64 shim |
| CLR | `C:\windows\Microsoft.NET\Framework64\v4.0.30319\clr.dll` |
| `vcomp140.dll` | native Microsoft Visual C++ x64 runtime |
| `MDIHost.dll` | копия x64-библиотеки из `Bin\\x64` в `Bin` |
| Windows toast | отключены патчем `GuiElements.dll` |

## Предварительные условия

1. Создайте 64-битную бутылку Windows 10 (или 64-битный Wine prefix).
2. Установите KOMPAS-3D v25 Study.
3. Установите в эту же бутылку **Microsoft .NET Framework 4.8** и **Microsoft Visual C++ Redistributable x64**.
4. Полностью закройте KOMPAS перед заменой файлов.

В CrossOver путь бутылки выглядит так:

```text
~/Library/Application Support/CrossOver/Bottles/<ИМЯ_БУТЫЛКИ>
```

Её `C:` — это каталог `drive_c`.

## Быстрая настройка скриптом

Репозиторий содержит только скрипты и документацию. DLL Microsoft, KOMPAS и
содержимое бутылки сюда намеренно не включены: возьмите x64 `mscoree.dll` и
`vcomp140.dll` из официальных пакетов, указанных ниже.

После установки .NET Framework 4.8 x64 и KOMPAS выполните на Mac:

```bash
git clone https://github.com/Uralmans/kompas3d-crossover-wine.git
cd kompas3d-crossover-wine
chmod +x scripts/setup-kompas-crossover.sh
./scripts/setup-kompas-crossover.sh \
  "$HOME/Library/Application Support/CrossOver/Bottles/<ИМЯ_БУТЫЛКИ>" \
  /путь/к/mscoree.dll \
  /путь/к/vcomp140.dll_amd64
```

Скрипт сохраняет резервные копии, копирует x64 `MDIHost.dll`, задаёт нужные
DLL overrides и применяет toast-патч. Последний строго проверяет SHA-256:
при другой версии KOMPAS файл не изменяется.

## 1. Получить native `mscoree.dll` x64

В тесте использован подписанный Microsoft `mscoree.dll` x64 размером 444 752 байта из официального KB956250. Сам пакет занимает около 5 МБ:

- [страница Microsoft Support для KB956250](https://support.microsoft.com/en-us/topic/an-update-is-available-for-the-net-framework-3-5-service-pack-1-in-windows-vista-and-in-windows-server-2008-1e349059-ea6e-b475-75a8-40b5784c740a)
- [Microsoft Update Catalog: KB956250](https://www.catalog.update.microsoft.com/Search.aspx?q=956250)

Из MSU извлекается CAB, из CAB — файл по пути, начинающемуся с:

```text
amd64_netfx-mscoree_dll_.../mscoree.dll
```

Проверка файла на macOS:

```bash
file mscoree.dll
# ожидается: PE32+ executable (DLL) ... x86-64
```

Сохраните оригинал и скопируйте native-файл в 64-битный системный каталог бутылки:

```bash
PREFIX="$HOME/Library/Application Support/CrossOver/Bottles/<ИМЯ_БУТЫЛКИ>"
ditto "$PREFIX/drive_c/windows/system32/mscoree.dll" \
  "$PREFIX/drive_c/windows/system32/mscoree.dll.wine-backup"
ditto /путь/к/native/mscoree.dll \
  "$PREFIX/drive_c/windows/system32/mscoree.dll"
```

Для обычного Wine используйте:

```bash
PREFIX="/путь/к/вашему/wineprefix"
```

## 2. Направить 64-битный shim на Framework64

Это критичный момент. 64-битный `mscoree.dll` читает `InstallRoot`; если там стоит `Framework`, он ошибочно пытается загрузить 32-битный `mscoreei.dll`.

### CrossOver

```bash
CXWINE="/Applications/CrossOver.app/Contents/SharedSupport/CrossOver/bin/wine"
"$CXWINE" --bottle '<ИМЯ_БУТЫЛКИ>' --no-update \
  'C:\windows\system32\reg.exe' add 'HKLM\Software\Microsoft\.NETFramework' \
  /v InstallRoot /t REG_SZ /d 'C:\windows\Microsoft.NET\Framework64' /f

"$CXWINE" --bottle '<ИМЯ_БУТЫЛКИ>' --no-update \
  'C:\windows\system32\reg.exe' add 'HKLM\Software\Wow6432Node\Microsoft\.NETFramework' \
  /v InstallRoot /t REG_SZ /d 'C:\windows\Microsoft.NET\Framework' /f
```

### Обычный Wine

```bash
export WINEPREFIX="/путь/к/вашему/wineprefix"
wine reg add 'HKLM\Software\Microsoft\.NETFramework' \
  /v InstallRoot /t REG_SZ /d 'C:\windows\Microsoft.NET\Framework64' /f
wine reg add 'HKLM\Software\Wow6432Node\Microsoft\.NETFramework' \
  /v InstallRoot /t REG_SZ /d 'C:\windows\Microsoft.NET\Framework' /f
```

Затем задайте порядок DLL: native сначала, Wine builtin как запасной вариант.

```bash
# CrossOver: добавьте перед командой --bottle <ИМЯ_БУТЫЛКИ> --no-update
# Обычный Wine: используйте команду wine ниже
reg add 'HKCU\Software\Wine\DllOverrides' /v mscoree \
  /t REG_SZ /d 'native,builtin' /f
```

В CrossOver полная команда имеет такой вид:

```bash
"$CXWINE" --bottle '<ИМЯ_БУТЫЛКИ>' --no-update \
  'C:\windows\system32\reg.exe' add 'HKCU\Software\Wine\DllOverrides' \
  /v mscoree /t REG_SZ /d 'native,builtin' /f
```

## 3. Заменить `vcomp140.dll` на native Microsoft runtime

Скачайте официальный x64 redistributable:

```text
https://aka.ms/vs/17/release/vc_redist.x64.exe
```

Из его x64 runtime CAB нужен файл `vcomp140.dll_amd64`. Его проверка должна показывать экспорт:

```text
_vcomp_for_dynamic_init_i8
```

Сделайте резервную копию и установите DLL:

```bash
ditto "$PREFIX/drive_c/windows/system32/vcomp140.dll" \
  "$PREFIX/drive_c/windows/system32/vcomp140.dll.wine-backup"
ditto /путь/к/vcomp140.dll_amd64 \
  "$PREFIX/drive_c/windows/system32/vcomp140.dll"
```

Добавьте override:

```bash
# Для обычного Wine
wine reg add 'HKCU\Software\Wine\DllOverrides' /v vcomp140 \
  /t REG_SZ /d 'native,builtin' /f

# Для CrossOver
"$CXWINE" --bottle '<ИМЯ_БУТЫЛКИ>' --no-update \
  'C:\windows\system32\reg.exe' add 'HKCU\Software\Wine\DllOverrides' \
  /v vcomp140 /t REG_SZ /d 'native,builtin' /f
```

## 4. Исправить загрузку `MDIHost.dll`

В этой установке KOMPAS пытается искать managed-библиотеку `MDIHost.dll` в
`Bin`, хотя x64-вариант установлен в `Bin\\x64`. Если Fusion log содержит
ошибку загрузки `MDIHost`, скопируйте её рядом с `kStudy.exe`:

```bash
ditto "$PREFIX/drive_c/Program Files/ASCON/KOMPAS-3D v25 Study/Bin/x64/MDIHost.dll" \
  "$PREFIX/drive_c/Program Files/ASCON/KOMPAS-3D v25 Study/Bin/MDIHost.dll"
```

## 5. Отключить Windows toast-уведомления

Для KOMPAS-3D v25 Study `GuiElements` версии `25.0.2.12` после успешного
запуска может возникнуть фатальная ошибка:

```text
System.TypeLoadException: Could not find Windows Runtime type
'Windows.UI.Notifications.ToastNotification'.
```

Это не проблема .NET Framework: KOMPAS вызывает Windows Runtime API для
системного уведомления, а Wine/CrossOver его не реализует. Рабочий обход —
поменять `WindowsToastsManager.ShowAsync`, чтобы он сразу возвращал
завершённый результат и не запускал код Windows Runtime.

> [!warning]
> Патч допустим только для исходного `GuiElements.dll` с SHA-256
> `b9ef34e34c081c94101676477c3d7c30edbede436818bcb0ee46d5f372d63570`.
> Перед обновлением KOMPAS заново проверьте хэш. Для другой версии DLL не
> применяйте смещения из этой инструкции.

В рабочей бутылке уже созданы две копии для отката:

```text
Bin/GuiElements.dll.before-toast-noop-patch
Bin/GuiElements.dll.before-outer-toast-noop-patch
```

Итоговый пропатченный файл имеет SHA-256:

```text
9796a7b9cfca3cc5d1a7644c070962448765d459e0f9b33e66981a48c36c7cfc
```

Патч отключает только всплывающие системные уведомления Windows. Внутренние
сообщения KOMPAS и работа с документами не меняются. Это решение подтвердило
стабильную работу после создания и редактирования детали.

## 6. Запуск и проверка

### CrossOver

```bash
"$CXWINE" --bottle '<ИМЯ_БУТЫЛКИ>' --no-update --wait-children \
  --cx-app 'C:/Program Files/ASCON/KOMPAS-3D v25 Study/Bin/kStudy.exe'
```

### Обычный Wine

```bash
export WINEPREFIX="/путь/к/вашему/wineprefix"
wine 'C:\Program Files\ASCON\KOMPAS-3D v25 Study\Bin\kStudy.exe'
```

В журнале успешная конфигурация содержит:

```text
Loaded C:\windows\system32\mscoree.dll ... native
...Framework64\v4.0.30319\clr.dll
Loaded C:\windows\system32\VCOMP140.DLL ... native
```

И не содержит:

```text
FixupVTableEntry flags 0x1
InvalidProgramException
unimplemented function vcomp140.dll._vcomp_for_dynamic_init_i8
System.TypeLoadException: Could not find Windows Runtime type
'Windows.UI.Notifications.ToastNotification'
```

## Откат

Полностью закройте KOMPAS и верните резервные копии:

```bash
ditto "$PREFIX/drive_c/windows/system32/mscoree.dll.wine-backup" \
  "$PREFIX/drive_c/windows/system32/mscoree.dll"
ditto "$PREFIX/drive_c/windows/system32/vcomp140.dll.wine-backup" \
  "$PREFIX/drive_c/windows/system32/vcomp140.dll"

# Только если применялся toast-патч:
ditto "$PREFIX/drive_c/Program Files/ASCON/KOMPAS-3D v25 Study/Bin/GuiElements.dll.before-toast-noop-patch" \
  "$PREFIX/drive_c/Program Files/ASCON/KOMPAS-3D v25 Study/Bin/GuiElements.dll"
```

Удалите overrides:

```bash
wine reg delete 'HKCU\Software\Wine\DllOverrides' /v mscoree /f
wine reg delete 'HKCU\Software\Wine\DllOverrides' /v vcomp140 /f
```

Также верните исходный `InstallRoot`, если в префиксе используется Wine builtin `mscoree`:

```bash
wine reg add 'HKLM\Software\Microsoft\.NETFramework' \
  /v InstallRoot /t REG_SZ /d 'C:\windows\Microsoft.NET\Framework' /f
wine reg delete 'HKLM\Software\Wow6432Node\Microsoft\.NETFramework' /v InstallRoot /f
```

## Примечания

- Успешный запуск был получен без патча движка Wine для VTable fixups: native `mscoree` передал выполнение native CLR.
- Не подменяйте DLL в `syswow64`: это 32-битный каталог и он не относится к KOMPAS Study x64.
- Если появляется новая ошибка `unimplemented function ...`, сначала смотрите название DLL в backtrace. Часто следующим шагом является извлечение соответствующей native DLL из официального Microsoft redistributable и точечный override `native,builtin`.
- Решение не является официально поддерживаемым ASCON, CodeWeavers или Wine; после обновления CrossOver проверяйте запуск заново.
