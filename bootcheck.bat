@echo off
setlocal enabledelayedexpansion

set "EXPECTED=%~1"
if /i not "%EXPECTED%"=="cold" if /i not "%EXPECTED%"=="warm" (
    echo Usage: bootcheck.bat cold^|warm [serial]
    echo   cold = run after pulling power
    echo   warm = run after adb reboot
    exit /b 1
)

set "ADB=adb"
if not "%~2"=="" set "ADB=adb -s %~2"

echo Waiting for device...
%ADB% wait-for-device
:waitboot
set "BOOTED="
for /f "usebackq delims=" %%V in (`%ADB% shell getprop sys.boot_completed`) do set "BOOTED=%%V"
if not "!BOOTED:~0,1!"=="1" (
    timeout /t 1 /nobreak >nul
    goto waitboot
)

call :getprop ro.product.model MODEL

set "BC="
for /f "usebackq delims=" %%V in (`%ADB% shell settings get global boot_count`) do set "BC=%%V"
if not defined BC set "BC=n/a"
if /i "!BC!"=="null" set "BC=n/a"

set "UP="
for /f "usebackq tokens=1" %%V in (`%ADB% shell cat /proc/uptime`) do set "UP=%%V"
if not defined UP set "UP=n/a"

set "CSV=%~dp0bootcheck_results.csv"
if not exist "%CSV%" echo model,boot_count,uptime_s,expected,property,value,detected,result>"%CSV%"

echo Device: !MODEL!   boot_count: !BC!   uptime: !UP!s   expected: %EXPECTED%
echo -------------------------------------------------------------------------------
set i=0
set PASSES=
for %%P in (sys.boot.reason sys.boot.reason.last ro.boot.bootreason persist.sys.boot.reason) do (
    set /a i+=1
    call :getprop %%P VAL
    call :classify "!VAL!" %%P DET
    set "RES=FAIL"
    if /i "!DET!"=="%EXPECTED%" set "RES=PASS"
    if /i "!DET!"=="unknown" set "RES=N/A"
    echo !i!^) %%P -^> !VAL!   [detected: !DET!]   !RES!
    echo "!MODEL!","!BC!","!UP!",%EXPECTED%,%%P,"!VAL!",!DET!,!RES!>>"%CSV%"
    if "!RES!"=="PASS" set "PASSES=!PASSES! %%P"
)
echo -------------------------------------------------------------------------------
if defined PASSES (echo Correct on this device:!PASSES!) else (echo No property reported a %EXPECTED% boot correctly)
echo Results appended to %CSV%

endlocal
pause
goto :eof

:getprop
set "%2="
for /f "usebackq delims=" %%V in (`%ADB% shell getprop %1`) do set "%2=%%V"
if not defined %2 set "%2=(empty)"
goto :eof

:classify
set "V=%~1"
set "%3=unknown"
if "%V%"=="(empty)" (
    if /i "%2"=="persist.sys.boot.reason" set "%3=cold"
    goto :eof
)
if /i "%V%"=="reboot" (
    set "%3=cold"
    goto :eof
)
echo %V%| findstr /b /i "cold hard power_on poweron pon shutdown" >nul && set "%3=cold"
echo %V%| findstr /b /i "warm reboot, recovery bootloader watchdog kernel_panic" >nul && set "%3=warm"
goto :eof
