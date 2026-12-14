*========================================================================
*      Class: Not a class but the load test of the yaml-fox addon
*    Purpose: Checks that yaml_main.prg "loaddep" loads the yaml-fox and ;
*             base libraries without any code error
* Attributes: tlBlockchain - .T. when run by the test runner (uses goDebugLog)
*      Usage: DO ("test\test_yamlfox_load.prg")
*      Notes: Run from the repository root. Test layer 2 (addon)
*========================================================================
LPARAMETERS tlBlockchain

CLEAR

LOCAL loDebugLog
IF !tlBlockChain
	DO yaml_main WITH "loaddep"
	loDebugLog = CREATEOBJECT("ClipConsoleLog")
ELSE
	loDebugLog = goDebugLog
ENDIF

*========================================================================
LOCAL lnCodeErrors, lcLibs, loException
lnCodeErrors = goApp.oMsg.COUNT
lcLibs = UPPER(SET("PROCEDURE"))

? "--- Global objects of yaml_main.prg"
loDebugLog.Assert(VARTYPE(goApp) == "O" .AND. TYPE("goApp.oMsg") == "O", "goApp and goApp.oMsg exist")
loDebugLog.Assert(TYPE("goApp.lDebugMode") == "L" .AND. !goApp.lDebugMode, "loaddep: debug mode is off")

? "--- Libraries"
loDebugLog.Assert("\YAML_PARSER." $ lcLibs .AND. "\YAML_STRINGIFY." $ lcLibs, "yaml-fox parser and writer are loaded")
loDebugLog.Assert("\YAML_APPLICATION." $ lcLibs, "yaml_application.prg is loaded")
loDebugLog.Assert(!("-V9\" $ lcLibs), "No v9 library is loaded")

? "--- Classes can be created"
TRY
	loDebugLog.Assert(VARTYPE(CREATEOBJECT("jsYamlParser")) == "O", "jsYamlParser")
	loDebugLog.Assert(VARTYPE(CREATEOBJECT("jsYamlStringify")) == "O", "jsYamlStringify")
	loDebugLog.Assert(VARTYPE(CREATEOBJECT("YamlApplication")) == "O", "YamlApplication")
CATCH TO loException
	loDebugLog.Fail("CREATEOBJECT raised error " + TRANSFORM(loException.ErrorNo) + ": " + loException.Message)
ENDTRY

? "--- No code errors"
loDebugLog.Assert(goApp.oMsg.COUNT = lnCodeErrors, "The tested code raised no code error [" + ;
	TRANSFORM(goApp.oMsg.COUNT - lnCodeErrors) + " new]")

*========================================================================
? goApp.oMsg.ErrorSummary()
IF !tlBlockChain
	loDebugLog.SUMMARY()
ENDIF
RETURN
