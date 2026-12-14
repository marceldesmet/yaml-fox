#INCLUDE js_package.h

*========================================================================
*      Class: Not a class but a group of global functions
*    Purpose: Provide small application-level message and error handling helpers
*             used by many classes in the application. These include logging
*             to text files and propagating error state on objects.
* Attributes: none - functions are scoped to the global namespace in this file
*      Usage: ErrorHandler(this, "Something bad", ERROR_CODE, "SomeMethod", _LINE)
*      Notes: The functions here are small wrappers making error/log handling
*             consistent across the codebase (see `SetError` and `ResetError`).
*========================================================================

*------------------------------------------------------------------------
*  Function: ErrorHandler - 
*    Params: toCallingObject - object: object which will receive error info
*            tcMessage        - string: human readable message or VFP MESSAGE()
*            tnError          - numeric: error code (optional)
*            tcMethod         - string: name of method which raised the error
*            tnLine           - numeric: line number in method where error occurred
*    Assume: Caller passes either an object or .null. for toCallingObject
*   Returns: None
*     Usage: ErrorHandler(this, "Failed to foo()", 123, "foo", _LINE)
*      Note: Sets error properties on `toCallingObject` and logs message to disk
*------------------------------------------------------------------------
FUNCTION ErrorHandler(toCallingObject, tcMessage, tnError, tcMethod, tnLine)

	LOCAL lnError,lcMethod,lnLine,lcMessage,lcDescription

	* This procedure handles errors that occur in the class.
	* Parameters:
	*   nError  - Numeric error code
	*   cMethod - Name of the method where the error occurred
	*   nLine   - Line number where the error occurred
	lnError = IIF(VARTYPE(tnError)==T_NUMERIC,tnError,0)
	lcMethod = IIF(VARTYPE(tcMethod)==T_CHARACTER,tcMethod,"")
	lnLine = IIF(VARTYPE(tnLine)==T_NUMERIC,tnLine,0)
	lcDescription = IIF(VARTYPE(tcMessage)==T_CHARACTER .AND. !EMPTY(tcMessage),tcMessage,MESSAGE())

	IF VARTYPE(toCallingObject) = T_OBJECT
		WITH toCallingObject
			.nError = lnError										&& Visual classes have nError property
			IF PEMSTATUS(toCallingObject,"lError",5)			    && Visual classes don't have cErrorMethod property
				.lError = .T.
			ENDIF
			.cErrorMsg = lcDescription								&& Visual classes have cErrorMsg property
			IF PEMSTATUS(toCallingObject,"cErrorMethod",5)			&& Visual classes don't have cErrorMethod property
				.cErrorMethod = tcMethod
			ENDIF
		ENDWITH
		IF VARTYPE(toCallingObject.NAME) = T_CHARACTER
			lcMethod = toCallingObject.NAME + "." + lcMethod + "()"
		ENDIF
	ENDIF

	* Construct the full error message including request ID, site name, error code, method, and line number
	IF VARTYPE(PROCESS)="O" .AND. PEMSTATUS(PROCESS,'cRequestId',5)
		* If PROCESS is an object, include the request ID in the error message
		lcMessage = "Request id : "  + TRANSFORM(PROCESS.cRequestId) + " - "
	ELSE
		lcMessage = ""
	ENDIF

	IF VARTYPE(SERVER)="O" .AND. PEMSTATUS(SERVER,'cSiteName',5)
		lcMessage = "Site: " + SERVER.cSiteName + " - " + lcMessage
	ENDIF

	lcMessage = lcMessage + "Error "+ TRANSFORM(lnError) +" in "+ lcMethod + " at line " + TRANSFORM(lnLine) + " : " + lcDescription
	IF VARTYPE(goApp) = T_OBJECT
		IF PEMSTATUS(goApp,"ldebugmode",5) .AND. goApp.ldebugmode
			SET STEP ON
		ENDIF
		IF TYPE("goApp.oMsg") ="O"
			goApp.oMsg.AddError(lcMessage)
		ENDIF
	ENDIF

	* Log to error.log file
	logm(lcMessage)

ENDFUNC

*------------------------------------------------------------------------
*  Function: Logm
*    Params: tcMessage - string: message text to log
*            tcLogFile - string: optional file name (defaults to Error.log)
*    Assume: Disk is writable and TEXTMERGE operations will not fail
*   Returns: None
*     Usage: Logm("Something occurred", "MyLog.log")
*------------------------------------------------------------------------
FUNCTION Logm(tcMessage,tcLogFile)

	LOCAL lcMessage,lcLogFile
	lcMessage = IIF(VARTYPE(tcMessage)==T_CHARACTER,tcMessage,"Unknow message")
	lcLogFile = IIF(!EMPTY(tcLogFile),tcLogFile,"Error.log")
	SET TEXTMERGE OFF   && IN case there is a recursive call error within TEXTMERGE
	SET TEXTMERGE TO (lcLogFile) ADDITIVE NOSHOW
	SET TEXTMERGE DELIMITERS TO "<<",">>"
	SET TEXTMERGE ON
	_PRETEXT = ''
    \<<TRANSFORM(DATETIME()) + " - " + lcMessage>>
	SET TEXTMERGE TO
	SET TEXTMERGE OFF

ENDFUNC

*------------------------------------------------------------------------
*  Function: SetError - A functional error : a predictable error your own code detects 
*    Params: toCallingObject - object: object to set error flags on
*            tcErrorMsg      - string: error message to set
*            tnError         - numeric: optional error code
*    Assume: toCallingObject supports `.cErrorMsg`, `.lError`, `.nError`
*   Returns: None
*     Usage: SetError(this, "File not found", 42)
*      Note: If only one parameter passed, this will reset the error state for the object
*------------------------------------------------------------------------
FUNCTION SetError(toCallingObject,tcErrorMsg, tnError)

	LOCAL lnError,lcErrorMsg

	lnError = IIF(VARTYPE(tnError)==T_NUMERIC,tnError,0)
	lcErrorMsg = IIF(VARTYPE(tcErrorMsg)==T_CHARACTER,tcErrorMsg,"Unknow message")

	IF lnError = JS_FATAL_ERROR
		* Publish the error
		Logm(lcErrorMsg)
	ELSE
		* Unpublished method to set the error properties of the object only
	ENDIF

	IF VARTYPE(toCallingObject)=T_OBJECT .AND. PEMSTATUS(toCallingObject,"lerror",5) ;
			.AND. PEMSTATUS(toCallingObject,"cerrormsg",5) .AND. PEMSTATUS(toCallingObject,"nError",5)

		IF PCOUNT() = 1                 && If only one parameter is passed reset the error flag
			WITH toCallingObject
				.cerrormsg = ""
				.lerror = .F.
				.nError = 0
			ENDWITH
			RETURN
		ENDIF

		WITH toCallingObject
			.cerrormsg = lcErrorMsg
			.lerror = .T.
			.nError = lnError
		ENDWITH

	ENDIF

ENDFUNC

*------------------------------------------------------------------------
*  Function: ResetError
*    Params: toCallingObject - object: object to clear error flags on
*    Assume: toCallingObject supports `.cErrorMsg`, `.lError`, `.nError`
*   Returns: None
*     Usage: ResetError(this)
*      Note: Convenience wrapper that clears error fields by calling SetError
*------------------------------------------------------------------------
FUNCTION ResetError(toCallingObject)
	RETURN SetError(toCallingObject)
ENDFUNC

*========================================================================
*      Class: ClipConsoleLog
*    Purpose: Test logger: Assert, Pass, Fail and Summary print to the screen, ;
*             every line is also written to a log file
* Attributes: cLogFile         - Character : Log file written when the object is released, ;
*                                default test_last.log in the start directory
*             lCopyToClipboard - Logical   : .T. also copies the log to the clipboard
*             nPass, nFail     - Numeric   : Number of passed and failed checks
*             cTempFile        - Character : Temporary file of SET ALTERNATE
*      Usage: loDebugLog = CREATEOBJECT("ClipConsoleLog")
*             loDebugLog.Assert(lnTotal = 100, "Total amount equals 100")
*      Notes: The log file is the result to read: the clipboard is shared with ;
*             every other program and can change while a test runs. ;
*             A test runner sets cLogFile and lCopyToClipboard = .F. ;
*             run_tests.prg does it with the public variable gcTestLogFile: ;
*             when it holds a file name, the log goes there, not to the clipboard
*========================================================================
DEFINE CLASS ClipConsoleLog AS jsCustom

	cTempFile = ""
	cLogFile = ""
	lCopyToClipboard = .T.
	nPass = 0
	nFail = 0

	*------------------------------------------------------------------------
	*  Function: Start writing the screen output to a temporary file
	*   Returns: Logical - .T.
	*------------------------------------------------------------------------
	FUNCTION INIT()
		THIS.cLogFile = ADDBS(SYS(5) + SYS(2003)) + "test_last.log"
		* Batch run by run_tests.prg: one log file for each test, no clipboard
		IF TYPE("gcTestLogFile") == "C" .AND. !EMPTY(gcTestLogFile)
			THIS.cLogFile = gcTestLogFile
			THIS.lCopyToClipboard = .F.
		ENDIF
		THIS.cTempFile = ADDBS(SYS(2023)) + SYS(2015) + ".tmp"
		SET ALTERNATE TO (THIS.cTempFile)
		SET ALTERNATE ON
	ENDFUNC

	* Write a passing message to the console and increment the pass counter
	FUNCTION PASS(tcMsg)
		THIS.nPass = THIS.nPass + 1
		? "  [PASS] " + tcMsg
	ENDFUNC

	* Write a failing message to the console and increment the fail counter
	FUNCTION FAIL(tcMsg)
		THIS.nFail = THIS.nFail + 1
		? "  [FAIL] " + tcMsg
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Close the temporary file, write the log file, copy to the clipboard
	*   Returns: None
	*      Note: The log file is written first: it is the result to read. ;
	*            The clipboard copy is only a help to paste the log by hand
	*------------------------------------------------------------------------
	FUNCTION DESTROY
		LOCAL lcLog
		* Close output file
		SET ALTERNATE OFF
		SET ALTERNATE TO
		CLOSE ALTERNATE
		IF FILE(THIS.cTempFile)
			lcLog = FILETOSTR(THIS.cTempFile)
			IF !EMPTY(THIS.cLogFile)
				=STRTOFILE(lcLog, THIS.cLogFile)
			ENDIF
			IF THIS.lCopyToClipboard
				_CLIPTEXT = lcLog
			ENDIF
			DELETE FILE (THIS.cTempFile)
		ENDIF
	ENDFUNC

	* Print a summary of the test results to the console
	FUNCTION SUMMARY
		ACTIVATE SCREEN
		? "================================================"
		? "RESULTS: " + TRANSFORM(THIS.nPass) + " passed, " + ;
			TRANSFORM(THIS.nFail) + " failed"
		? "================================================"
		IF THIS.nFail = 0
			? "ALL TESTS PASSED"
		ELSE
			? "FAILURES: " + TRANSFORM(THIS.nFail) + " -- review output above"
		ENDIF
		?
		? "=============================================="
		? " Code error Summary:"
		? "----------------------------------------------"
		IF TYPE('goApp.oMsg') = "O"
			? goApp.oMsg.ErrorSummary()
		ENDIF
		? "=============================================="
	ENDFUNC

	*------------------------------------------------------------------------
	* Assert: Test Assertion helper
	*
	* Check that a calculation returned the expected value
	* THIS.Assert(lnTotal = 100, "Total amount equals 100")
	*
	* [PASS] Total amount equals 100
	* [FAIL] Total amount equals 100
	*------------------------------------------------------------------------
	FUNCTION ASSERT(tlCondition, tcMessage)
		IF tlCondition
			THIS.PASS(tcMessage)
		ELSE
			THIS.FAIL(tcMessage)
		ENDIF
	ENDFUNC

ENDDEFINE

DEFINE CLASS jsErrorMessageQueue AS jsCollection

	lPublishCodeError = .F.

	*------------------------------------------------------------------------
	* Function: AddError
	* Purpose : Adds an error message to the message queue.
	* Parameters: tcMessage - The error message to add.
	*             tvEvent   - event of the error (optional, ex: OBS_EVT_HANDLED_CE ;
	*                         passed by jsCollection.cLastError_assign)
	* Returns: None
	* Usage: THIS.AddError("An error occurred")
	* Notes: Baseclass implementation for adding error messages use separate collection to simplify implementation.
	*------------------------------------------------------------------------
	FUNCTION AddError(tcMessage, tvEvent)
		LOCAL loErrorMessage
		loErrorMessage = CREATE("EMPTY")
		ADDPROPERTY(loErrorMessage,"DATA",tcMessage)
		THIS.ADD(loErrorMessage)
		IF THIS.lPublishCodeError
			THIS.HandleEvent(tcMessage, IIF(VARTYPE(tvEvent) = "C", tvEvent, "ERROR"))
		ENDIF
	ENDFUNC

	* HandleEvent: (typically) Processes events directly or synchronously
	* Use to diaply on form when testing
	FUNCTION HandleEvent(tcMessage, tcCateg)
		? tcCateg + tcMessage
	ENDFUNC

	* OnEvent: Forwards events to the job observer queue for async processing
	FUNCTION OnEvent(tcEvent, toData)
		? tcEvent
	ENDPROC 

	*------------------------------------------------------------------------
	* Implementation for summarizing error messages goes here
	*------------------------------------------------------------------------
	FUNCTION ErrorSummary()
		LOCAL lcErrorSummary
		lcErrorSummary = ""

		IF THIS.COUNT > 0
			lcErrorSummary = "Code Errors : " + CRLF
			FOR EACH loErrorMessage IN THIS
				lcErrorSummary = lcErrorSummary + loErrorMessage.DATA + CRLF
			ENDFOR
		ELSE
			lcErrorSummary = "No code errors." + CRLF
		ENDIF
		RETURN lcErrorSummary
	ENDFUNC


ENDDEFINE

FUNCTION InitGlobalApplicationObject(tlDebug)
	 
	IF VARTYPE(oMsg) <> "O"
		oMsg = CREATEOBJECT("jsErrorMessageQueue")
	ENDIF
	IF VARTYPE(goApp) <> "O"
		PUBLIC goApp
		goApp = CREATEOBJECT("empty")
	ENDIF
	IF tlDebug
		ADDPROPERTY(goApp,'ldebugmode',.T.)
	ELSE 
		ADDPROPERTY(goApp,'ldebugmode',.F.)
	ENDIF 	
	ADDPROPERTY(goApp,'oMsg',oMsg)
	goApp.oMsg.lPublishCodeError = .T.
	IF VARTYPE(oMain) = "O"
		ADDPROPERTY(goApp,'oMain',oMain)
	ENDIF 
	IF VARTYPE(oFac) = "O"	
		ADDPROPERTY(goApp,'oFac',oFac)
	ENDIF 
	IF VARTYPE(oFiles) = "O"	
		ADDPROPERTY(goApp,'oFiles',oFiles)
	ENDIF
	IF VARTYPE(oMenu) = "O"	
		ADDPROPERTY(goApp,'oMenu',oMenu)
	ENDIF
	IF VARTYPE(oModels) = "O"	
		ADDPROPERTY(goApp,'oModels',oModels)
	ENDIF
	ON ERROR DO ErrorHandler WITH ;
		.NULL., MESSAGE( ), ERROR(), PROGRAM( ), LINENO( )
	goApp.oMsg.OnEvent( "Application environment loaded" )

ENDFUNC

*------------------------------------------------------------------------
*  Function: Release the global application objects
*    Params: None
*   Returns: None
*     Usage: =ReleaseGlobalApplicationObject() in the Unload of the main form
*      Note: Undoes InitGlobalApplicationObject and the main prg: removes ;
*            the form menu, breaks the references to the form, restores ;
*            ON ERROR (ErrorHandler needs goApp.oMsg) and releases goApp ;
*            and the public variables oDep, oMsg, oMain, oFac, oFiles, oMenu, oModels
*------------------------------------------------------------------------
FUNCTION ReleaseGlobalApplicationObject()

	IF TYPE("goApp.oMenu") = "O" .AND. PEMSTATUS(goApp.oMenu, "ReleaseMenu", 5)
		goApp.oMenu.ReleaseMenu()
	ENDIF
	IF TYPE("goApp.oMsg.oEventHandlingLogUi") = "O"
		goApp.oMsg.oEventHandlingLogUi = .NULL.
	ENDIF
	ON ERROR
	RELEASE goApp, oDep, oMsg, oMain, oFac, oFiles, oMenu, oModels

ENDFUNC


*------------------------------------------------------------------------
*  Function: GetProgCall
*    Params: None
*   Returns: String - the call stack, one program per line, outer first
*     Usage: lcStack = GetProgCall()
*      Note: Replaces Obs_GetProgCall(.T.) of the old observer (j_observe.prg)
*------------------------------------------------------------------------
FUNCTION GetProgCall() AS String

	LOCAL lcPath, lnI, laStack[1]

	lcPath = ""
	FOR lnI = 1 TO ASTACKINFO(laStack)
		IF lnI > 1
			lcPath = lcPath + CHR(13) + CHR(10) + CHR(9)
		ENDIF
		lcPath = lcPath + PROPER(laStack[lnI, 3])
	ENDFOR

	RETURN lcPath

ENDFUNC
