; FDC2 Studio installer and uninstaller (NSIS).
; Built by scripts/build-windows.ps1:  makensis -DVERSION=1.0.0 -DSTAGE=<folder with the program> -DOUTFILE=<setup.exe> fdc2-studio.nsi
Unicode true
!include "MUI2.nsh"
!include "FileFunc.nsh"
!insertmacro GetSize

!ifndef VERSION
  !define VERSION "1.0.0"
!endif
!ifndef STAGE
  !error "give -DSTAGE=<the folder holding fdc2-studio.exe and its libraries>"
!endif
!ifndef OUTFILE
  !define OUTFILE "FDC2-Studio-Setup-${VERSION}.exe"
!endif

!define APPNAME "FDC2 Studio"
!define UNKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\FDC2Studio"

Name "${APPNAME} ${VERSION}"
OutFile "${OUTFILE}"
InstallDir "$PROGRAMFILES64\${APPNAME}"
InstallDirRegKey HKLM "Software\FDC2Studio" "InstallDir"
RequestExecutionLevel admin
SetCompressor /SOLID lzma
BrandingText "${APPNAME} ${VERSION}"

VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "${APPNAME}"
VIAddVersionKey "FileDescription" "${APPNAME} installer"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "ProductVersion" "${VERSION}"

!define MUI_ICON "..\studio\windows\fdc2.ico"
!define MUI_UNICON "..\studio\windows\fdc2.ico"
!define MUI_ABORTWARNING
!define MUI_COMPONENTSPAGE_SMALLDESC

Var LibDir
Var LibStd

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_COMPONENTS
!define MUI_PAGE_CUSTOMFUNCTION_LEAVE DirLeave      ; keeps the folder name "FDC2 Studio" at the end of the path
!insertmacro MUI_PAGE_DIRECTORY
; where the themes and parts folder goes (Documents\FDC2 Studio unless chosen); the program makes it, with a folder and a README for
; every kind of part, the first time it starts
!define MUI_PAGE_HEADER_TEXT "Your themes and parts"
!define MUI_PAGE_HEADER_SUBTEXT "Choose where the FDC2 Studio folder goes."
!define MUI_DIRECTORYPAGE_VARIABLE $LibDir
!define MUI_DIRECTORYPAGE_TEXT_TOP "Your themes, gauges, needles, rings and everything else you make are kept in this folder. Each kind has its own folder inside, with a README on how to make it.$\r$\n$\r$\nIt is never deleted, not even when the program is removed."
!define MUI_DIRECTORYPAGE_TEXT_DESTINATION "Themes and parts folder"
!define MUI_PAGE_CUSTOMFUNCTION_LEAVE LibLeave
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_RUN
!define MUI_FINISHPAGE_RUN_FUNCTION StartStudio
!define MUI_FINISHPAGE_RUN_TEXT "Start ${APPNAME}"
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

; started through Explorer, so it runs as the person and not as the administrator (Windows blocks drag and drop into an administrator's window)
Function StartStudio
  Exec '"$WINDIR\explorer.exe" "$INSTDIR\fdc2-studio.exe"'
FunctionEnd

; The uninstaller deletes the whole install folder, so the folder must be one the installer made for this program.
Function DirLeave
  StrLen $0 "${APPNAME}"
  IntOp $1 0 - $0
  StrCpy $2 $INSTDIR "" $1
  StrCmp $2 "${APPNAME}" +2 0
    StrCpy $INSTDIR "$INSTDIR\${APPNAME}"
FunctionEnd

; the parts folder keeps the name "FDC2 Studio" and stays out of the program's own folder, which the uninstaller deletes
Function LibLeave
  StrLen $0 "${APPNAME}"
  IntOp $1 0 - $0
  StrCpy $2 $LibDir "" $1
  StrCmp $2 "${APPNAME}" +2 0
    StrCpy $LibDir "$LibDir\${APPNAME}"
  StrLen $0 $INSTDIR
  StrCpy $1 $LibDir $0
  StrCmp $1 $INSTDIR 0 ok
    MessageBox MB_OK|MB_ICONEXCLAMATION "Please choose a folder outside the program's own folder, so your work is safe when the program is updated or removed."
    StrCpy $LibDir $LibStd
    Abort
ok:
FunctionEnd

; An older install is removed first (its program files only), so no stale files stay behind after an update.
Function .onInit
  SetShellVarContext current
  StrCpy $LibStd "$DOCUMENTS\${APPNAME}"
  ReadRegStr $LibDir HKLM "Software\FDC2Studio" "LibraryDir"
  StrCmp $LibDir "" 0 +2
    StrCpy $LibDir $LibStd
  ReadRegStr $0 HKLM "Software\FDC2Studio" "InstallDir"
  StrCmp $0 "" done
  IfFileExists "$0\Uninstall.exe" 0 done
  ReadRegStr $1 HKLM "Software\FDC2Studio" "Version"
  MessageBox MB_YESNO|MB_ICONQUESTION "${APPNAME} $1 is already installed. Replace it with ${VERSION}?$\r$\n$\r$\nYour themes and settings are kept." /SD IDYES IDYES +2
    Abort
  ExecWait '"$0\Uninstall.exe" /UPGRADE _?=$0'
  Delete "$0\Uninstall.exe"
  RMDir "$0"
done:
FunctionEnd

Section "${APPNAME} (required)" SecMain
  SectionIn RO
  SetShellVarContext all
  SetOutPath "$INSTDIR"
  File /r /x python "${STAGE}\*.*"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  ; the December test version had another program name: its file and its shortcuts would start the old Studio
  Delete "$INSTDIR\e85-studio.exe"
  Delete "$SMPROGRAMS\E85 Studio\*.lnk"
  RMDir "$SMPROGRAMS\E85 Studio"
  Delete "$DESKTOP\E85 Studio.lnk"

  ; the Visual C++ runtime the Qt files need (Qt's own copy of Microsoft's installer): quiet, and skipped by Windows if present
  IfFileExists "$INSTDIR\vc_redist.x64.exe" 0 +3
    ExecWait '"$INSTDIR\vc_redist.x64.exe" /install /quiet /norestart'
    Delete "$INSTDIR\vc_redist.x64.exe"

  CreateDirectory "$SMPROGRAMS\${APPNAME}"
  CreateShortcut "$SMPROGRAMS\${APPNAME}\${APPNAME}.lnk" "$INSTDIR\fdc2-studio.exe" "" "$INSTDIR\fdc2-studio.exe" 0
  CreateShortcut "$SMPROGRAMS\${APPNAME}\${APPNAME} (safe graphics).lnk" "$INSTDIR\fdc2-studio.exe" "--graphics=software" "$INSTDIR\fdc2-studio.exe" 0
  CreateShortcut "$SMPROGRAMS\${APPNAME}\Uninstall ${APPNAME}.lnk" "$INSTDIR\Uninstall.exe"

  WriteRegStr HKLM "Software\FDC2Studio" "InstallDir" "$INSTDIR"
  WriteRegStr HKLM "Software\FDC2Studio" "Version" "${VERSION}"
  StrCmp $LibDir $LibStd +2 0                              ; the usual place is not written down: each person has their own Documents
    WriteRegStr HKLM "Software\FDC2Studio" "LibraryDir" "$LibDir"
  WriteRegStr HKLM "${UNKEY}" "DisplayName" "${APPNAME}"
  WriteRegStr HKLM "${UNKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKLM "${UNKEY}" "Publisher" "FDC2"
  WriteRegStr HKLM "${UNKEY}" "DisplayIcon" "$INSTDIR\fdc2-studio.exe"
  WriteRegStr HKLM "${UNKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKLM "${UNKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegStr HKLM "${UNKEY}" "QuietUninstallString" '"$INSTDIR\Uninstall.exe" /S'
  WriteRegDWORD HKLM "${UNKEY}" "NoModify" 1
  WriteRegDWORD HKLM "${UNKEY}" "NoRepair" 1
  ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
  IntFmt $0 "0x%08X" $0
  WriteRegDWORD HKLM "${UNKEY}" "EstimatedSize" "$0"
SectionEnd

Section "Desktop icon" SecDesktop
  SetShellVarContext all
  CreateShortcut "$DESKTOP\${APPNAME}.lnk" "$INSTDIR\fdc2-studio.exe" "" "$INSTDIR\fdc2-studio.exe" 0
SectionEnd

Section "3D model upload (built-in Python)" SecPython
  SetOutPath "$INSTDIR\python"
  File /r "${STAGE}\python\*.*"
SectionEnd

!insertmacro MUI_FUNCTION_DESCRIPTION_BEGIN
  !insertmacro MUI_DESCRIPTION_TEXT ${SecMain} "The program, its Start menu entries and the uninstaller."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecDesktop} "An icon on the desktop."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecPython} "A small built-in Python, so a 3D model (.glb) from Blender can be uploaded without installing anything else."
!insertmacro MUI_FUNCTION_DESCRIPTION_END

Var UpgradeMode

Function un.onInit
  StrCpy $UpgradeMode "0"
  ${GetParameters} $0
  ClearErrors
  ${GetOptions} $0 "/UPGRADE" $1
  IfErrors +2 0
    StrCpy $UpgradeMode "1"
FunctionEnd

Section "Uninstall"
  SetShellVarContext all
  ; the install folder must end in "FDC2 Studio": never delete any other folder
  StrLen $0 "${APPNAME}"
  IntOp $1 0 - $0
  StrCpy $2 $INSTDIR "" $1
  StrCmp $2 "${APPNAME}" ok 0
    MessageBox MB_OK|MB_ICONSTOP "The install folder does not look right ($INSTDIR). Nothing was removed." /SD IDOK
    Abort
ok:
  Delete "$DESKTOP\${APPNAME}.lnk"
  RMDir /r "$SMPROGRAMS\${APPNAME}"

  ; everything in the install folder except this uninstaller
  RMDir /r "$INSTDIR\python"
  RMDir /r "$INSTDIR\platforms"
  RMDir /r "$INSTDIR\qml"
  RMDir /r "$INSTDIR\plugins"
  Delete "$INSTDIR\*.dll"
  Delete "$INSTDIR\*.exe.*"
  Delete "$INSTDIR\fdc2-studio.exe"
  Delete "$INSTDIR\qt.conf"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir /r "$INSTDIR"

  DeleteRegKey HKLM "${UNKEY}"
  DeleteRegKey HKLM "Software\FDC2Studio"

  ; the program's own settings and autosave: asked (not on an update, and not when run silently)
  StrCmp $UpgradeMode "1" done
  SetShellVarContext current
  IfFileExists "$LOCALAPPDATA\FDC2 Studio\*.*" 0 done
  MessageBox MB_YESNO|MB_ICONQUESTION "Also remove FDC2 Studio's settings and autosave?$\r$\n($LOCALAPPDATA\FDC2 Studio)$\r$\n$\r$\nYour themes and parts folder is never deleted." /SD IDNO IDNO done
  RMDir /r "$LOCALAPPDATA\FDC2 Studio"
done:
SectionEnd
