
${SegmentFile}
!include LogicLib.nsh

!addplugindir "\PortableApps\LocalSendPortable\Other\Source\Plugins"


${SegmentInit}

	ReadRegStr $0 HKLM "HARDWARE\DESCRIPTION\System" "Identifier"
	StrCpy $1 $0 3 0

	${If} $1 == "ARM"
		${ReadLauncherConfig} $ProgramExecutable Launch ProgramExecutableARM64
		${SetEnvironmentVariablesPath} FullAppDir "$EXEDIR\App\LocalSendARM64"
	${Else}
		${If} $Bits = 64
			${SetEnvironmentVariablesPath} FullAppDir "$EXEDIR\App\LocalSend64"
		${Else}
			${If} $Bits = 32
				MessageBox MB_OK|MB_ICONSTOP "LocalSend doesn't have any 32-bit Edition/Version!"
				Abort
			${EndIf}
		${EndIf}
	${EndIf}

!macroend


${Segment.onInit}

	ReadRegStr $0 HKLM "Software\Microsoft\Windows NT\CurrentVersion" "CurrentBuild"

	${If} $0 < 10240
		MessageBox MB_OK|MB_ICONSTOP "LocalSend only runs on Windows 10 or later!"
		Abort
	${EndIf}


	; Read IgnoreLanguage
	ReadEnvStr $R6 "PAL:_IgnoreLanguage"

	; Read language only when synchronization is enabled
	StrCpy $0 ""

	${IfNot} $R6 != "true"
		ReadEnvStr $0 "PortableApps.comLocaleCode2_INTERNAL"
	${EndIf}


	; --------------------------------
	; Resolve Download Directory
	; --------------------------------

	StrCpy $1 ""

	; Read DownloadDir from INI
	${If} ${FileExists} "$EXEDIR\LocalSendPortable.ini"
		ReadINIStr $1 "$EXEDIR\LocalSendPortable.ini" "LocalSendPortable" "DownloadDir"
	${EndIf}

	; Default download directory
	${If} $1 == ""
		StrCpy $1 "$EXEDIR\Data\Downloads"
	${Else}

		; Check for UNC path
		StrCpy $3 $1 2

		${If} $3 == "\\"
			Goto download_path_ready
		${EndIf}

		; Check for drive letter
		StrCpy $3 $1 1 1

		${If} $3 == ":"
			Goto download_path_ready
		${EndIf}

		; Handle root-relative path
		StrCpy $3 $1 1

		${If} $3 == "\"
			StrCpy $3 $EXEDIR 2
			StrCpy $1 "$3$1"
			Goto download_path_ready
		${EndIf}

		; Relative path: prepend EXEDIR drive
		StrCpy $3 $EXEDIR 2
		StrCpy $1 "$3\$1"

	${EndIf}


download_path_ready:

	; Ensure download directory exists
	CreateDirectory "$1"


	; --------------------------------
	; Update Settings.json
	; --------------------------------

	StrCpy $2 "$EXEDIR\Data\Settings\Settings.json"
	StrCpy $R5 "0" ; Existing settings file flag


	; Load existing JSON or create a new document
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


	; Update locale only when language synchronization is enabled
	${If} $0 != ""

		ClearErrors
		JSON::SetString "settings" "$\"flutter.ls_locale$\"" "$0"
		IfErrors settings_free

	${EndIf}


	; Update download destination
	ClearErrors
	JSON::SetString "settings" "$\"flutter.ls_destination$\"" "$1"
	IfErrors settings_free


	; Save to temporary file
	ClearErrors
	JSON::Save "settings" "$2.tmp"
	IfErrors settings_free


	JSON::Free "settings"


	; --------------------------------
	; Replace original settings safely
	; --------------------------------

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
