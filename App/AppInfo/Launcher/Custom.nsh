${SegmentFile}
!include WinMessages.nsh
!include StrFunc.nsh
!include LogicLib.nsh
!include ProcFunc.nsh

${StrStr}
${StrRep}

!macro UpdateJsonValue KEY VALUE

	StrCpy $R6 "$\"${KEY}$\""
	${StrStr} $6 $5 $R6

	${If} $6 != ""

		${StrStr} $7 $6 ":"

		${If} $7 != ""

			${StrStr} $8 $7 "$\""

			${If} $8 != ""

				StrCpy $9 $8 "" 1
				${StrStr} $R0 $9 "$\""

				${If} $R0 != ""

					StrLen $R1 $5
					StrLen $R2 $6
					IntOp $R1 $R1 - $R2

					StrLen $R2 $6
					StrLen $R3 $7
					IntOp $R2 $R2 - $R3
					IntOp $R1 $R1 + $R2

					StrLen $R2 $7
					StrLen $R3 $8
					IntOp $R2 $R2 - $R3
					IntOp $R1 $R1 + $R2
					IntOp $R1 $R1 + 1

					StrLen $R2 $5
					StrLen $R3 $R0
					IntOp $R2 $R2 - $R3

					StrCpy $R4 $5 $R1
					StrCpy $R5 $5 "" $R2

					StrCpy $5 "$R4${VALUE}$R5"

				${EndIf}
			${EndIf}
		${EndIf}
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

!macroend


${SegmentPre}

; Read IgnoreLanguage
ReadEnvStr $R6 "PAL:_IgnoreLanguage"

; Read Language only when language synchronization is enabled
StrCpy $0 ""

${If} $R6 != "true"
	ReadEnvStr $0 "PortableApps.comLocaleCode2_INTERNAL"
${EndIf}

	; Set Download Directory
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

	; Escape Windows backslashes for JSON
	${StrRep} $1 $1 "\" "\\"


	; Settings file
	StrCpy $2 "$EXEDIR\Data\Settings\Settings.json"


	${If} ${FileExists} "$2"

		; --------------------------------
		; PASS 1: Check existing properties
		; --------------------------------

		StrCpy $R7 "0" ; Locale found
		StrCpy $R9 "0" ; Destination found
		StrCpy $R8 "0" ; Existing property count

		ClearErrors
		FileOpen $3 "$2" r
		IfErrors settings_update_done


settings_scan_loop:

		ClearErrors
		FileRead $3 $5
		IfErrors settings_scan_finished

		; Count existing property lines
		${StrStr} $6 $5 ":"

		${If} $6 != ""
			IntOp $R8 $R8 + 1
		${EndIf}

		; Check locale property
		${StrStr} $6 $5 "$\"flutter.ls_locale$\""

		${If} $6 != ""
			StrCpy $R7 "1"
		${EndIf}

		; Check destination property
		${StrStr} $6 $5 "$\"flutter.ls_destination$\""

		${If} $6 != ""
			StrCpy $R9 "1"
		${EndIf}

		Goto settings_scan_loop


settings_scan_finished:

		FileClose $3


		; --------------------------------
		; PASS 2: Update and preserve JSON
		; --------------------------------

		ClearErrors
		FileOpen $3 "$2" r
		IfErrors settings_update_done

		ClearErrors
		FileOpen $4 "$2.tmp" w
		IfErrors settings_close_input


settings_update_loop:

		ClearErrors
		FileRead $3 $5
		IfErrors settings_update_finished

		; Insert missing properties immediately after {
		StrCpy $6 $5 1

		${If} $6 == "{"

			; Preserve opening line
			FileWrite $4 "$5"

			; Add missing locale
			${If} $R7 == "0"

				${If} $0 != ""

					FileWrite $4 "  $\"flutter.ls_locale$\": $\"$0$\""

					${If} $R9 == "0"
					${OrIf} $R8 > 0
						FileWrite $4 ","
					${EndIf}

					FileWrite $4 "$\r$\n"

				${EndIf}
			${EndIf}

			; Add missing destination
			${If} $R9 == "0"

				FileWrite $4 "  $\"flutter.ls_destination$\": $\"$1$\""

				${If} $R8 > 0
					FileWrite $4 ","
				${EndIf}

				FileWrite $4 "$\r$\n"

			${EndIf}

			Goto settings_update_loop

		${EndIf}


		; Update existing language
		StrCmp $0 "" skip_language_update

		!insertmacro UpdateJsonValue "flutter.ls_locale" "$0"

skip_language_update:


		; Update existing download destination
		!insertmacro UpdateJsonValue "flutter.ls_destination" "$1"


		; Write original/updated line
		FileWrite $4 "$5"

		Goto settings_update_loop


settings_update_finished:

		FileClose $3
		FileClose $4

		; Replace original using temporary backup
		Delete "$2.bak"
		Rename "$2" "$2.bak"
		Rename "$2.tmp" "$2"

		${If} ${FileExists} "$2"
			Delete "$2.bak"
		${Else}
			Rename "$2.bak" "$2"
		${EndIf}

		Goto settings_update_done


settings_close_input:

		FileClose $3
		Delete "$2.tmp"
		Goto settings_update_done


	${Else}

		; Create Settings.json if missing
		CreateDirectory "$EXEDIR\Data\Settings"

		ClearErrors
		FileOpen $3 "$2" w
		IfErrors settings_update_done

		FileWrite $3 "{$\r$\n"
		FileWrite $3 "  $\"flutter.ls_locale$\": $\"$0$\",$\r$\n"
		FileWrite $3 "  $\"flutter.ls_destination$\": $\"$1$\"$\r$\n"
		FileWrite $3 "}$\r$\n"

		FileClose $3

	${EndIf}


settings_update_done:

	; Cleanup
	Delete "$2.tmp"

!macroend
