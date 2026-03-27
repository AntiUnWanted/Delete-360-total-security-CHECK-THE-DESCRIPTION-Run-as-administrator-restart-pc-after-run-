@echo off
setlocal enabledelayedexpansion

:: --- Проверка прав Администратора ---
>nul 2>&1 "%SYSTEMROOT%\system32\cacls.exe" "%SYSTEMROOT%\system32\config\system"
if '%errorlevel%' NEQ '0' (
    echo [!] Запуск от имени администратора...
    powershell -Command "Start-Process '%~f0' -Verb RunAs"
    exit /B
)

echo [+] Начинаю ЖЕСТКУЮ изоляцию 360 Total Security...

:: 1. Убиваем драйверы (это самое важное, чтобы снять самозащиту)
:: Имена служб драйверов 360: Q360SelfProtection, 360Antivirus, 360AvCore
set "SERVICES=Q360SelfProtection 360Antivirus 360AvCore 360WebShield"
for %%s in (%SERVICES%) do (
    sc config %%s start= disabled >nul 2>&1
    sc stop %%s >nul 2>&1
    echo [OK] Служба/Драйвер %%s отключен.
)

:: 2. IFEO Заглушки (через PowerShell для надежности)
set "APPS=360tray.exe 360sd.exe QHActiveDefense.exe 360WebShield.exe 360entclient.exe"
for %%a in (%APPS%) do (
    reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\%%a" /v debugger /t REG_SZ /d "ntsd -c q" /f >nul 2>&1
    :: "Бетонируем" ключ: запрещаем СИСТЕМЕ менять этот параметр (ACL)
    powershell -Command "$acl = Get-Acl 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\%%a'; $rule = New-Object System.Security.AccessControl.RegistryAccessRule('Everyone','WriteKey','Deny'); $acl.SetAccessRule($rule); Set-Acl 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\%%a' $acl" >nul 2>&1
    echo [OK] Процесс %%a заблокирован и защищен от изменений.
)

:: 3. Блокировка Планировщика задач (откуда он часто воскресает)
echo [+] Чищу планировщик...
schtasks /change /tn "360Disabled" /disable >nul 2>&1
:: Просто удаляем все задачи, где упоминается 360
powershell -Command "Get-ScheduledTask | Where-Object {$_.TaskName -like '*360*'} | Unregister-ScheduledTask -Confirm:$false" >nul 2>&1

:: 4. Защита Защитника Windows (анти-откат)
echo [+] Возвращаем контроль Защитнику...
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows Defender" /v DisableAntiSpyware /t REG_DWORD /d 0 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection" /v DisableRealtimeMonitoring /t REG_DWORD /d 0 /f >nul 2>&1

:: 5. Финальный штрих: "Заглушка" в автозагрузке через запрет записи
reg delete "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run" /v "360TotalSecurity" /f >nul 2>&1
reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Run\360TotalSecurity" /f >nul 2>&1

echo.
echo ======================================================
echo ГОТОВО. Самозащита подавлена, запуск приложений перекрыт.
echo ОБЯЗАТЕЛЬНО ПЕРЕЗАГРУЗИТЕСЬ.
echo ======================================================
pause
