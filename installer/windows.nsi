; NSIS Modern User Interface Script for Drei Reiche · Werkstatt
Target amd64-unicode
Unicode True

!include "MUI2.nsh"
!include "FileFunc.nsh"
!include "x64.nsh"

!ifndef APP_VERSION
  !define APP_VERSION "1.4.0"
!endif
!ifndef INPUT_EXE
  !define INPUT_EXE "..\dist\windows\Drei-Reiche-Werkstatt.exe"
!endif
!ifndef OUTPUT_SETUP
  !define OUTPUT_SETUP "..\dist\Drei-Reiche-Werkstatt-${APP_VERSION}-Windows-Setup.exe"
!endif

!define APP_NAME "Drei Reiche · Werkstatt"
!define APP_PUBLISHER "Drei Reiche"
!define APP_EXE "Drei-Reiche-Werkstatt.exe"
!define APP_REGKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\DreiReicheWerkstatt"

Name "${APP_NAME} ${APP_VERSION}"
OutFile "${OUTPUT_SETUP}"
InstallDir "$PROGRAMFILES64\Drei Reiche Werkstatt"
InstallDirRegKey HKLM "${APP_REGKEY}" "InstallLocation"
RequestExecutionLevel admin
SetCompressor /SOLID lzma
ShowInstDetails show
ShowUnInstDetails show

; Branding & Icons
!define MUI_ICON "assets\drei-reiche-icon.ico"
!define MUI_UNICON "assets\drei-reiche-icon.ico"
!define MUI_WELCOMEFINISHPAGE_BITMAP "assets\welcome.bmp"
!define MUI_UNWELCOMEFINISHPAGE_BITMAP "assets\welcome.bmp"
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_RIGHT
!define MUI_HEADERIMAGE_BITMAP "assets\header.bmp"
!define MUI_HEADERIMAGE_UNBITMAP "assets\header.bmp"
!define MUI_ABORTWARNING

; Welcome Page
!define MUI_WELCOMEPAGE_TITLE "Willkommen zur Installation von ${APP_NAME}"
!define MUI_WELCOMEPAGE_TEXT "Dieser Assistent führt Sie durch die Installation von ${APP_NAME} (Version ${APP_VERSION}).$\r$\n$\r$\nErrichten Sie blühende Siedlungen in den Drei Reichen – mit Endlosspiel, Kampagne und Dorfrundgang.$\r$\n$\r$\nKlicken Sie auf Weiter, um fortzufahren."

; License / Credits Page
!define MUI_LICENSEPAGE_TEXT_TOP "Bitte lesen Sie die folgenden Lizenz- und CC0-Credits-Hinweise vor der Installation:"
!define MUI_LICENSEPAGE_BUTTON "Akzeptieren"

; Finish Page
!define MUI_FINISHPAGE_TITLE "${APP_NAME} wurde installiert"
!define MUI_FINISHPAGE_TEXT "${APP_NAME} (Version ${APP_VERSION}) wurde erfolgreich auf Ihrem Computer installiert.$\r$\n$\r$\nKlicken Sie auf Fertigstellen, um den Assistenten zu schließen."
!define MUI_FINISHPAGE_RUN "$INSTDIR\${APP_EXE}"
!define MUI_FINISHPAGE_RUN_TEXT "${APP_NAME} jetzt starten"

; Installer Pages
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE "LICENSE-CREDITS.txt"
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH

; Uninstaller Pages
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_UNPAGE_FINISH

; Language
!insertmacro MUI_LANGUAGE "German"

; Sections
Section "Drei Reiche · Werkstatt (Hauptprogramm)" SecMain
  SectionIn RO
  SetOutPath "$INSTDIR"
  File "/oname=${APP_EXE}" "${INPUT_EXE}"
  File "LICENSE-CREDITS.txt"
  File "assets\drei-reiche-icon.ico"

  WriteUninstaller "$INSTDIR\Uninstall.exe"

  ; Registry entries for Add/Remove Programs
  SetRegView 64
  WriteRegStr HKLM "${APP_REGKEY}" "DisplayName" "${APP_NAME}"
  WriteRegStr HKLM "${APP_REGKEY}" "DisplayVersion" "${APP_VERSION}"
  WriteRegStr HKLM "${APP_REGKEY}" "Publisher" "${APP_PUBLISHER}"
  WriteRegStr HKLM "${APP_REGKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKLM "${APP_REGKEY}" "DisplayIcon" "$INSTDIR\drei-reiche-icon.ico"
  WriteRegStr HKLM "${APP_REGKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKLM "${APP_REGKEY}" "NoModify" 1
  WriteRegDWORD HKLM "${APP_REGKEY}" "NoRepair" 1

  ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
  IntFmt $0 "0x%08X" $0
  WriteRegDWORD HKLM "${APP_REGKEY}" "EstimatedSize" "$0"
SectionEnd

Section "Startmenü-Verknüpfungen" SecStartMenu
  SetShellVarContext all
  CreateDirectory "$SMPROGRAMS\${APP_NAME}"
  CreateShortCut "$SMPROGRAMS\${APP_NAME}\${APP_NAME}.lnk" "$INSTDIR\${APP_EXE}" "" "$INSTDIR\drei-reiche-icon.ico" 0
  CreateShortCut "$SMPROGRAMS\${APP_NAME}\${APP_NAME} deinstallieren.lnk" "$INSTDIR\Uninstall.exe" "" "$INSTDIR\drei-reiche-icon.ico" 0
SectionEnd

Section "Desktop-Verknüpfung" SecDesktop
  SetShellVarContext all
  CreateShortCut "$DESKTOP\${APP_NAME}.lnk" "$INSTDIR\${APP_EXE}" "" "$INSTDIR\drei-reiche-icon.ico" 0
SectionEnd

; Component descriptions
!insertmacro MUI_FUNCTION_DESCRIPTION_BEGIN
  !insertmacro MUI_DESCRIPTION_TEXT ${SecMain} "Installiert die ausführbare Datei von ${APP_NAME} sowie die Lizenz- und CC0-Credits-Hinweise."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecStartMenu} "Erstellt Verknüpfungen für Spiel und Deinstallation im Windows-Startmenü."
  !insertmacro MUI_DESCRIPTION_TEXT ${SecDesktop} "Erstellt eine Verknüpfung auf dem Desktop."
!insertmacro MUI_FUNCTION_DESCRIPTION_END

; Uninstaller Section
Section "Uninstall"
  SetShellVarContext all
  Delete "$DESKTOP\${APP_NAME}.lnk"
  Delete "$SMPROGRAMS\${APP_NAME}\${APP_NAME}.lnk"
  Delete "$SMPROGRAMS\${APP_NAME}\${APP_NAME} deinstallieren.lnk"
  RMDir "$SMPROGRAMS\${APP_NAME}"

  Delete "$INSTDIR\${APP_EXE}"
  Delete "$INSTDIR\LICENSE-CREDITS.txt"
  Delete "$INSTDIR\drei-reiche-icon.ico"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"

  SetRegView 64
  DeleteRegKey HKLM "${APP_REGKEY}"
SectionEnd
