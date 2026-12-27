${SegmentFile}
!include LogicLib.nsh
!addplugindir "\PortableApps\LocalSendPortable\Other\Source\Plugins"

Var FullAppDir
Var FirstRun

${SegmentPrePrimary}
	StrCpy $FirstRun "0"
	${IfNot} ${FileExists} "$EXEDIR\Data\Settings\settings.json"
		StrCpy $FirstRun "1"
	${EndIf}
!macroend

${SegmentInit}
	ReadRegStr $0 HKLM "HARDWARE\DESCRIPTION\System" "Identifier"
	StrCpy $1 $0 3 0
	${If} $1 == "ARM"
		${ReadLauncherConfig} $ProgramExecutable Launch ProgramExecutableARM64
		${SetEnvironmentVariablesPath} FullAppDir "$EXEDIR\App\LocalSendARM64"
	${Else}
		${If} $Bits = 64
			${SetEnvironmentVariablesPath} FullAppDir "$EXEDIR\App\LocalSend64"
		${ElseIf} $Bits = 32
			MessageBox MB_OK|MB_ICONSTOP "LocalSend doesn't have any 32-bit Edition/Version!"
			Abort
		${EndIf}
	${EndIf}
!macroend

${Segment.onInit}
	ReadRegStr $0 HKLM "Software\Microsoft\Windows NT\CurrentVersion" "CurrentBuild"
	${If} $0 < 10240
		MessageBox MB_OK|MB_ICONSTOP "LocalSend only runs on Windows 10 or later!"
		Abort
	${EndIf}

	ReadEnvStr $R6 "PAL:_IgnoreLanguage"
	StrCpy $0 ""
	${If} $R6 != "true"
		ReadEnvStr $0 "PortableApps.comLocaleCode2_INTERNAL"
	${EndIf}

	StrCpy $2 "$EXEDIR\Data\Settings\Settings.json"
	StrCpy $R5 "0"
	${If} ${FileExists} "$2"
		ClearErrors
		JSON::Load "settings" "$2"
		IfErrors settings_update_done
		StrCpy $R5 "1"
	${Else}
		CreateDirectory "$EXEDIR\Data\Settings"
		ClearErrors
		JSON::New "settings"
		IfErrors settings_update_done
	${EndIf}

	${If} $0 != ""
		ClearErrors
		JSON::SetString "settings" "$\"flutter.ls_locale$\"" "$0"
		IfErrors settings_free
	${EndIf}

	${If} $FirstRun == "1"
		CreateDirectory "$EXEDIR\Data\Downloads"
		ClearErrors
		JSON::SetString "settings" "$\"flutter.ls_destination$\"" "$EXEDIR\Data\Downloads"
		IfErrors settings_free
	${EndIf}

	ClearErrors
	JSON::Save "settings" "$2.tmp"
	IfErrors settings_free

	JSON::Free "settings"
	${If} $R5 == "1"
		Delete "$2.bak"
		Rename "$2" "$2.bak"
		IfErrors settings_replace_done
		Rename "$2.tmp" "$2"
		${If} ${FileExists} "$2"
			Delete "$2.bak"
		${Else}
			Rename "$2.bak" "$2"
		${EndIf}
	${Else}
		Rename "$2.tmp" "$2"
	${EndIf}
	Goto settings_replace_done

settings_free:
	JSON::Free "settings"

settings_replace_done:
	Delete "$2.tmp"

settings_update_done:
!macroend