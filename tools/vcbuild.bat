:: this file only contains vc environemnt settings
:: Copyright (c) 2017-2025 wang bin <wbsecg1 at gmail.com>

:: vcbuild <msvc_ver|vs_ver|cl_ver> <desktop|phone|store> <version(5.1,6.1,6.2,10)/sdk_version(8.1,10.0.15063.0)> <arch>
:: vcbuild <msvc_ver|vs_ver|cl_ver> <xp|vista|win7|win8,win8.1|win10|winphone8.1|winstore10> <arch>
:: arch: x86, x64, arm, arm64, all, or a list (e.g. x64,arm64 or "x64 arm64")
:: windows version affects compiler and linker flags (-D_WIN32_WINNT=)
:: msvc_ver: vs2013, vs2015, vs2017; vs_ver: VS120, VS140; cl_ver: cl18, cl19
:: prefer highest vs compiler from env

@echo off
set MSYS2_PATH_TYPE=inherit
set PATH_CLEAN=%PATH%
set VC_LTL_LIB=%VC_LTL_DIR%\TargetPlatform\6.0.6000.0\lib
:: set cl.exe language to English, used by dep-cc (awk)
set VSLANG=1033

set VC_BUILD=true
set VS_CL=%1
if [%VS_CL%] == [] set /P VS_CL="VS CL name, e.g. vs2026 vs2022 vs2019 vs2017 vs2015, vs140, cl1900: "

set VSVER=150
set CL_VER=191
if /i [%VS_CL:~0,2%] == [vs] (
    set VSVER=%VS_CL:~2%
    if [%VS_CL:~2%] == [2015] set VSVER=140
    if [%VS_CL:~2%] == [2013] set VSVER=120
    if [%VS_CL:~2%] == [2012] set VSVER=110
    set VCRT_VER=$VSVER
    if [%VS_CL:~2%] == [2017] (
        set VSVER=150
        set VCRT_VER=141
    )
    if [%VS_CL:~2%] == [2019] (
        set VSVER=160
        set VCRT_VER=142
    )
	if [%VS_CL:~2%] == [2022] (
        set VSVER=170
        set VCRT_VER=143
    )
	if [%VS_CL:~2%] == [2026] (
        set VSVER=180
        set VCRT_VER=145
    )
)
:: vs2017 cl1910
if /i [%VS_CL:~0,2%] == [cl] (
    if [%VS_CL:~2,2%] == [18] set VSVER=120
    if [%VS_CL:~2,2%] == [19] set VSVER=140
    set VCRT_VER=$VSVER
    if [%VS_CL:~2,3%] == [191] (
        set VSVER=150
        set VCRT_VER=141
    )
    if [%VS_CL:~2,3%] == [192] (
        set VSVER=160
        set VCRT_VER=142
    )
)
echo VS_CL=%VS_CL%
echo VSVER=%VSVER%

:: ------OS----------
:: only check winphone? desktop compiler is not limited
set OS=%2
if [%OS%] == [] set /P OS="OS name (xp, vista, win7, win8, win8.1, win10, winphone80, winphone81, winstore10, winphone, winstore, uwp): "

set WINRT=false
set WINSTORE=false
set WINPHONE=false
if not [%OS:phone=%] == [%OS%] (
    set WINRT=true
    set WINSTORE=true
    set WINPHONE=true
)
if not [%OS:store=%] == [%OS%] (
    set WINRT=true
    set WINSTORE=true
)

set OS_VER=%OS:~-2%
:: store/phone compiler is limited
if not [%OS%] == [%OS:phone80=%] set VSVER=110
if not [%OS%] == [%OS:phone81=%] set VSVER=120
if not [%OS%] == [%OS:store=%] (
    if [%VSVER%] == [140] set OS_VER=10
    if [%VSVER%] == [120] set OS_VER=81
    if [%VSVER%] == [110] set OS_VER=80
)
if not [%OS%] == [%OS:phone=%] (
    if [%VSVER%] == [140] set OS_VER=10
    if [%VSVER%] == [120] set OS_VER=81
    if [%VSVER%] == [110] set OS_VER=80
)
if not [%OS%] == [%OS:uwp=%] (
    set OS_VER=10
    set WINRT=true
    set WINSTORE=true
)
set HOST_WSL=false
if not [%OS%] == [%OS:wsl=%] set HOST_WSL=true
if "%AVBUILD_WSL%"=="1" set HOST_WSL=true

:: Arch: x86, x64, arm, arm64, all, or a list. CMD splits on comma, so also accept
:: trailing args (x64,arm64 / x64 arm64) and quoted lists ("x64 arm64").
:: Trailing "all" after a real arch is ignored (appveyor: vcbuild ... arm all).
set ARCH_ARG=
set ARCH_LIST=
call :ParseArchArgs %3 %4 %5 %6 %7 %8 %9
if errorlevel 1 exit /B 1
if not "%ARCH_LIST%"=="" goto ArchArgsReady
:: Keep input separate from the normalized parser output; parse outside ().
set ARCH_INPUT=
set /P ARCH_INPUT="architecture (x86, x64, arm, arm64, all, or list e.g. x64,arm64): "
if not defined ARCH_INPUT exit /B 1
call :ParseArchArgs %ARCH_INPUT%
set ARCH_INPUT=
if errorlevel 1 exit /B 1
:ArchArgsReady
if /i not "%ARCH_ARG%"=="all" if defined ARCH_LIST if "%ARCH_LIST:~0,1%"==" " set ARCH_LIST=%ARCH_LIST:~1%
if /i not "%ARCH_ARG%"=="all" if defined ARCH_ARG if "%ARCH_ARG:~0,1%"==" " set ARCH_ARG=%ARCH_ARG:~1%
set ARCH_COUNT=0
for %%A in (%ARCH_LIST%) do set /a ARCH_COUNT+=1
echo ARCH_ARG=%ARCH_ARG% ARCH_LIST=%ARCH_LIST% ARCH_COUNT=%ARCH_COUNT%

:: Single-arch ARG/ARCH2 for legacy and single vcvarsall path
set ARCH=%ARCH_LIST%
set ARCH2=%ARCH%
set ARG=x86_%ARCH%
if /i "%ARCH%" == "x86" (
  set ARCH2=
  set ARG=x86
)
if /i "%ARCH%" == "x64" (
  set ARCH2=amd64
  set ARG=x86_amd64
)
goto AfterArchParse

:ParseArchArgs
if "%~1"=="" goto :eof
if /i "%~1"=="all" (
  if not "%ARCH_LIST%"=="" goto :eof
  set ARCH_ARG=all
  :: x86 last so it remains the active env; no ARM32 (matches prior disabled setup)
  set ARCH_LIST=arm64 x64 x86
  goto :eof
)
for %%A in (%~1) do (
  call :AppendValidatedArch %%A
  if errorlevel 1 exit /B 1
)
shift
goto ParseArchArgs

:AppendValidatedArch
if /i "%~1"=="x86" goto AppendArchOk
if /i "%~1"=="x64" goto AppendArchOk
if /i "%~1"=="arm64" goto AppendArchOk
if /i "%~1"=="arm" (
  if %VSVER% LSS 180 goto AppendArchOk
  echo ERROR: ARM32 is not supported for VS2026+
  exit /B 1
)
echo ERROR: unknown architecture: %~1
exit /B 1
:AppendArchOk
set ARCH_LIST=%ARCH_LIST% %~1
if /i not "%ARCH_ARG%"=="all" set ARCH_ARG=%ARCH_ARG% %~1
goto :eof

:AfterArchParse

if [%VSVER%] == [150] goto SetupVC150Env
if [%VSVER%] == [160] goto SetupVC160Env
if [%VSVER%] == [170] goto SetupVC160Env
if [%VSVER%] == [180] goto SetupVC160Env

goto SetupVCEnvLegacy

:SetupVC160Env
for /f "usebackq tokens=*" %%i in (`%~dp0vswhere  -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do (
  set VS_INSTALL_DIR=%%i
)
if ["%VS_INSTALL_DIR%"] == [""] (
  for /f "usebackq tokens=*" %%i in (`%~dp0vswhere -prerelease -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do (
    set VS_INSTALL_DIR=%%i
  )
)
set VCVARSALL_BAT=%VS_INSTALL_DIR%\VC\Auxiliary\Build\vcvarsall.bat
echo VCVARSALL_BAT=%VCVARSALL_BAT%
goto SetupVCEnv

:SetupVC150Env
:: copy from https://github.com/Leandros/VisualStudioStandalone
:: Registry keys.
set VS_KEY="HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\VisualStudio\SxS\VS7"
set VS_VAL="15.0"
set WIN_SDK_KEY="SOFTWARE\WOW6432Node\Microsoft\Windows Kits\Installed Roots"
set WIN_SDK_VAL="KitsRoot10"

:: Find out where Visual Studio is installed.
FOR /F "usebackq skip=2 tokens=1-2*" %%A IN (`REG QUERY %VS_KEY% /v %VS_VAL% 2^>nul`) DO (
    set VS_INSTALL_DIR=%%C
)
if not defined VS_INSTALL_DIR (
    echo No Visual Studio installation found!
    exit /B 1
)
echo Visual Studio installation found at %VS_INSTALL_DIR%

:: Get current Visual Studio version.
set VS_TOOLS="%VS_INSTALL_DIR%\VC\Auxiliary\Build\Microsoft.VCToolsVersion.default.txt"
set /p VS_TOOLS_VERSION=<%VS_TOOLS%
set VS_TOOLS_VERSION=%VS_TOOLS_VERSION: =%
set VCVARSALL_BAT=%VS_INSTALL_DIR%\VC\Auxiliary\Build\vcvarsall.bat
echo Using tools version %VS_TOOLS_VERSION%
goto SetupVCEnv

:SetupVCEnv
if [%WINRT%] == [true] set EXTRA_ARGS=store
:: TODO: sdk version, or pass all vcvarsall.bat parameters to support old windows target, onecore etc
if %ARCH_COUNT% LEQ 1 (
    call "%VCVARSALL_BAT%" %ARG% %EXTRA_ARGS%
    if errorlevel 1 (
      echo ERROR: vcvarsall.bat failed for %ARCH%
      exit /B 1
    )
    goto end
)

:: Multi-arch: set PATH_*/LIB_*/LIBPATH_*/INCLUDE_* for each requested arch
:: TODO: vs2013 vcvarsall.bat does not set store env correctly
:: after vcvarsall.bat, main paths are %VCINSTALLDIR%\Tools\MSVC\%VS_TOOLS_VERSION%\bin\HostX86\x86;%WindowsSdkVerBinPath%\x86;%WindowsSdkBinPath%
:: args can be x64, x86_x64, amd64, x86_amd64, amd64_arm64, or simply %HOSTARCH%_x64
:: Branch only sets vcvarsall arg + optional VC-LTL prefix; call/save must be outside () so %%VAR%% expands after vcvarsall.
set ARCH_INDEX=0
set ARCH_SETUP_ERR=0
for %%A in (%ARCH_LIST%) do (
  set /a ARCH_INDEX+=1
  call :SetupArchEnv %%A
  if errorlevel 1 set ARCH_SETUP_ERR=1
)
if "%ARCH_SETUP_ERR%"=="1" exit /B 1
goto end


:SetupArchEnv
:: %1 = arch (x86|x64|arm|arm64). Clears env after each arch except the last.
set _a=%~1
set VCVARS_ARCH=
set ARCH_LTL=
if /i "%_a%" == "x86" set VCVARS_ARCH=x86
if /i "%_a%" == "x86" set ARCH_LTL=%VC_LTL_LIB%\Win32;
if /i "%_a%" == "x64" set VCVARS_ARCH=x86_amd64
if /i "%_a%" == "x64" set ARCH_LTL=%VC_LTL_LIB%\x64;
if /i "%_a%" == "arm" set VCVARS_ARCH=x86_arm
if /i "%_a%" == "arm64" set VCVARS_ARCH=x86_arm64
if "%VCVARS_ARCH%"=="" (
  echo ERROR: unknown architecture: %_a%
  exit /B 1
)
call "%VCVARSALL_BAT%" %VCVARS_ARCH% %EXTRA_ARGS%
if errorlevel 1 (
  echo ERROR: vcvarsall.bat failed for %_a% ^(%VCVARS_ARCH%^)
  exit /B 1
)
set PATH_%_a%=%PATH%
set LIBPATH_%_a%=%LIBPATH%
set LIB_%_a%=%ARCH_LTL%%LIB%
set INCLUDE_%_a%=%INCLUDE%
if not "%ARCH_INDEX%"=="%ARCH_COUNT%" (
  set "PATH=%PATH_CLEAN%"
  set LIB=
  set LIBPATH=
  set INCLUDE=
)
goto :eof


:SetupVCEnvLegacy
:: setlocal enableDelayedExpansion
:: set VCDIR=!%VS%VSVER%COMNTOOLS%!
:: endlocal
call set VCDIR=%%VS%VSVER%COMNTOOLS%%
echo VCDIR VS%VSVER%COMNTOOLS=%VCDIR%
set VCVARSALL_BAT=%VCDIR%\..\..\VC\vcvarsall.bat
call "%VCVARSALL_BAT%" %ARG%

:: default is win10 desktop sdk
if [%WINRT%] == [false] (
	goto SetEnvDesktop

)
if [%WINPHONE%] == [true] goto SetEnvPhone81SDK
if [%OS_VER%] == [81] goto SetEnv81SDK
if [%OS_VER%] == [10] (
	set ARG=%ARG% store
	goto SetEnv10SDK
)


:SetEnv81SDK
echo "win8.1 sdk"
SET LIB=%VSINSTALLDIR%VC\lib\store\%ARCH2%;%WindowsSdkDir%lib\winv6.3\um\%ARCH%;;
SET LIBPATH=%WindowsSdkDir%References\CommonConfiguration\Neutral;%VSINSTALLDIR%VC\lib\%ARCH2%;
SET INCLUDE=%VSINSTALLDIR%VC\include;%WindowsSdkDir%Include\um;%WindowsSdkDir%Include\shared;%WindowsSdkDir%Include\winrt;
goto end

:SetEnvPhone81SDK
echo win8.1 phone sdk
SET WindowsPhoneKitDir=%WindowsSdkDir%..\..\Windows Phone Kits\8.1
SET LIB=%VSINSTALLDIR%VC\lib\store\%ARCH2%;%WindowsPhoneKitDir%\lib\%ARCH%;
SET LIBPATH=%VSINSTALLDIR%VC\lib\%ARCH2%
SET INCLUDE=%VSINSTALLDIR%VC\INCLUDE;%WindowsSdkDir%Include\um;%WindowsSdkDir%Include\shared;%WindowsSdkDir%Include\winrt;%WindowsPhoneKitDir%\Include;%WindowsPhoneKitDir%\Include\abi;%WindowsPhoneKitDir%\Include\mincore;%WindowsPhoneKitDir%\Include\minwin;%WindowsPhoneKitDir%\Include\wrl;
goto end


:SetEnv10SDK
echo win10 store sdk
SET LIB=%VSINSTALLDIR%VC\lib\store\%ARCH2%;%UniversalCRTSdkDir%lib\%UCRTVersion%\ucrt\%ARCH%;;%UniversalCRTSdkDir%lib\%UCRTVersion%\um\%ARCH%
SET LIBPATH=%VSINSTALLDIR%VC\lib\%ARCH2%;
SET INCLUDE=%VSINSTALLDIR%VC\include;%UniversalCRTSdkDir%Include\%UCRTVersion%\ucrt;%UniversalCRTSdkDir%Include\%UCRTVersion%\um;%UniversalCRTSdkDir%Include\%UCRTVersion%\shared;%UniversalCRTSdkDir%Include\%UCRTVersion%\winrt
goto end

:SetEnvDesktop
if [%VSVER%] == [120] goto SetEnv81DesktopSDK
if [%VSVER%] == [140] goto SetEnv10DesktopSDK

:SetEnv81DesktopSDK
echo "win8.1 desktop sdk"
SET LIB=%VSINSTALLDIR%VC\lib\%ARCH2%;%WindowsSdkDir%lib\winv6.3\um\%ARCH%;;
SET LIBPATH=%VSINSTALLDIR%VC\lib\%ARCH2%;
SET INCLUDE=%VSINSTALLDIR%VC\include;%WindowsSdkDir%Include\um;%WindowsSdkDir%Include\shared;%WindowsSdkDir%Include\winrt;
goto end

:SetEnv10DesktopSDK
echo win10 desktop sdk
SET LIB=%VSINSTALLDIR%VC\lib\%ARCH2%;%UniversalCRTSdkDir%lib\%UCRTVersion%\ucrt\%ARCH%;;%UniversalCRTSdkDir%lib\%UCRTVersion%\um\%ARCH%
SET LIBPATH=%VSINSTALLDIR%VC\lib\%ARCH2%;
SET INCLUDE=%VSINSTALLDIR%VC\include;%UniversalCRTSdkDir%Include\%UCRTVersion%\ucrt;%UniversalCRTSdkDir%Include\%UCRTVersion%\um;%UniversalCRTSdkDir%Include\%UCRTVersion%\shared;%UniversalCRTSdkDir%Include\%UCRTVersion%\winrt

if exist "%VC_LTL_DIR%\VC-LTL helper for nmake.cmd" (
  echo using VC-LTL
  call "%VC_LTL_DIR%\VC-LTL helper for nmake.cmd"
)
goto end

:end
if /i "%HOST_WSL%"=="true" (
  if defined WSLENV call set "WSLENV=%%WSLENV%%:"
  call set "WSLENV=%%WSLENV%%WindowsSdkDir:WindowsSDKVersion:Platform:VC_BUILD:VS_CL:WINRT:VisualStudioVersion:VSLANG:INCLUDE:LIB:LIBPATH:PATH_arm:LIB_arm:LIBPATH_arm:INCLUDE_arm:PATH_arm64:LIB_arm64:LIBPATH_arm64:INCLUDE_arm64:PATH_x86:LIB_x86:LIBPATH_x86:INCLUDE_x86:PATH_x64:LIB_x64:LIBPATH_x64:INCLUDE_x64:FFSRC/p:VC_LTL_DIR/p:JOBS:USER_OPT"
)
@echo INCLUDE=%INCLUDE%
@echo LIB=%LIB%
@echo LIBPATH=%LIBPATH%
@echo -------------------------------------------------------------------------------
@echo -----Build environment is ready: %OS% %OS_VER% %ARCH_LIST%. WinRT: %WINRT%-----

if exist %~dp0user.bat call %~dp0user.bat
