#!/bin/zsh
# Настройка уже установленного KOMPAS-3D v25 Study x64 в бутылке CrossOver.
# Не распространяет Microsoft/ASCON DLL: пути к ним передаются явно.

set -euo pipefail

if (( $# != 3 )); then
  print -u2 "Использование: $0 <папка-бутылки> <mscoree.dll-x64> <vcomp140.dll-x64>"
  exit 64
fi

bottle_path="$1"
mscoree_source="$2"
vcomp_source="$3"
cx_wine="/Applications/CrossOver.app/Contents/SharedSupport/CrossOver/bin/wine"
bin_path="$bottle_path/drive_c/Program Files/ASCON/KOMPAS-3D v25 Study/Bin"
system32_path="$bottle_path/drive_c/windows/system32"
bottle_name="${bottle_path:t}"

[[ -x "$cx_wine" ]] || { print -u2 "CrossOver не найден: $cx_wine"; exit 1; }
[[ -f "$bin_path/kStudy.exe" ]] || { print -u2 "KOMPAS не найден в бутылке"; exit 1; }
[[ -f "$mscoree_source" && -f "$vcomp_source" ]] || { print -u2 "Не найдены переданные DLL"; exit 1; }

[[ -f "$system32_path/mscoree.dll.before-native-mscoree-test" ]] || \
  ditto "$system32_path/mscoree.dll" "$system32_path/mscoree.dll.before-native-mscoree-test"
[[ -f "$system32_path/vcomp140.dll.before-native-openmp-fix" ]] || \
  ditto "$system32_path/vcomp140.dll" "$system32_path/vcomp140.dll.before-native-openmp-fix"

ditto "$mscoree_source" "$system32_path/mscoree.dll"
ditto "$vcomp_source" "$system32_path/vcomp140.dll"
ditto "$bin_path/x64/MDIHost.dll" "$bin_path/MDIHost.dll"

"$cx_wine" --bottle "$bottle_name" --no-update 'C:\windows\system32\reg.exe' add \
  'HKLM\Software\Microsoft\.NETFramework' /v InstallRoot /t REG_SZ \
  /d 'C:\windows\Microsoft.NET\Framework64' /f
"$cx_wine" --bottle "$bottle_name" --no-update 'C:\windows\system32\reg.exe' add \
  'HKLM\Software\Wow6432Node\Microsoft\.NETFramework' /v InstallRoot /t REG_SZ \
  /d 'C:\windows\Microsoft.NET\Framework' /f
"$cx_wine" --bottle "$bottle_name" --no-update 'C:\windows\system32\reg.exe' add \
  'HKCU\Software\Wine\DllOverrides' /v mscoree /t REG_SZ /d 'native,builtin' /f
"$cx_wine" --bottle "$bottle_name" --no-update 'C:\windows\system32\reg.exe' add \
  'HKCU\Software\Wine\DllOverrides' /v vcomp140 /t REG_SZ /d 'native,builtin' /f

python3 "${0:a:h}/toast_patch.py" "$bin_path/GuiElements.dll"
print 'Готово. KOMPAS можно запускать из CrossOver.'
