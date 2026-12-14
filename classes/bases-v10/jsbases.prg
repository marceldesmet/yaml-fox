#INCLUDE js_package.h


*========================================================================
*      Class: jsCustom
*    Purpose: Base class that implements standard error handling and reporting ;
*             for VFP objects. It provides properties for error flags, message ;
*             and notification via an observer object.
* Attributes: lSendError   : When .T. optionally forward errors to observer
*             oObserver    : Optional observer implementing OnEvent for notifications
*             nError       : Numeric last error code
*             lError       : Flag indicating an error has occurred
*             cErrorMsg    : Last error message
*             cErrorMethod : Method/name where the error occurred
*             cLastError   : Human readable custom last error
*      Usage: lo = CREATEOBJECT('jsCustom')
*             lo.Error(1, 'DoSomething', _LINE)
*      Notes: Subclasses should call `Error()` to report errors and can override behavior. ;
*             The errors are labelled with Name: VFP sets it to the class name ;
*             (CREATEOBJECT) or the member name (ADDOBJECT). Never set Name in ;
*             DEFINE CLASS: it changes Class too. There is no cName
*========================================================================
DEFINE CLASS jsCustom AS CUSTOM

	* Common error handling routine ->

	* These properties and methods are to add to all non child of this classes
	* Properties for error handling
	lSendError = .T.                            && Flag to determine if errors should be sent
	oObserver = .NULL.
	nError = 0                                  && Numeric code of the last error

	lError = .F.                                && Flag to indicate if an error has occurred
	cErrorMsg = "Error message unknown"         && Stores the last error message
	cErrorMethod = ""

	cLastError   = ""							&& Custom coded error messages

	*------------------------------------------------------------------------
	*  Function: error
	*    Params: nError - numeric: error code
	*            cMethod - string: method name where error occurred
	*            nLine - numeric: line number of error in method
	*    Assume: Caller passes a meaningful error code and method context
	*   Returns: None
	*     Usage: THIS.Error(100, 'Process', _LINE)
	*      Note: Delegates to global `ErrorHandler` to set object error properties and log
	*------------------------------------------------------------------------
	FUNCTION ERROR(nError, cMethod, nLine)
		ErrorHandler(THIS,MESSAGE(),nError, cMethod, nLine)
	ENDFUNC
	* End of <- Common error handling routine

	*------------------------------------------------------------------------
	*  Function: cLastError_assign (assign)
	*    Params: tvValue - string: textual error description to publish
	*    Assume: `oObserver` may be set to an object with OnEvent method
	*   Returns: None
	*     Usage: THIS.cLastError = "Something failed"
	*      Note: Adds "Name : value" to goApp.oMsg ( log of predictable errors ) ;
	*            like jsCollection and jsTimer, and sets local `cLastError`
	*------------------------------------------------------------------------
	FUNCTION cLastError_assign(tvValue)
		IF TYPE('goApp.oMsg')="O"  .AND. !EMPTY(tvValue)
			goApp.oMsg.AddError(THIS.Name + " : " + TRANSFORM(tvValue))
		ENDIF
		THIS.cLastError = tvValue
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Generate a unique id string
	*    Params: tnLen - numeric (unused) : suggested length (function uses GUID)
	*    Assume: CoCreateGuid exists in Ole32.dll and Strconv is available
	*   Returns: String - shortened GUID (~22 characters) used as unique identifier
	*     Usage: lcId = THIS.UniqueId()
	*      Note: Useful for keys, log correlation, or uniqueness in collections
	*------------------------------------------------------------------------
	FUNCTION UniqueId()  AS STRING
		LOCAL lcGuidBinary
		lcGuidBinary = REPLICATE(CHR(0),16)
		* Declare and call CoCreateGuid from Ole32.dll
		DECLARE INTEGER CoCreateGuid IN Ole32.DLL STRING @lcGuidBinary
		CoCreateGuid(@lcGuidBinary)
		RETURN LEFT(STRCONV(lcGuidBinary,13),22)
	ENDFUNC

	FUNCTION SetError(tvValue,tnError)
		IF VARTYPE(tnError)="N"
			SetError(THIS,tvValue,tnError)
		ELSE 
			THIS.cLastError = tvValue	
		ENDIF
	ENDFUNC 
	
ENDDEFINE

*========================================================================
*      Class: jsCollection
*    Purpose: Collection type that adds error handling and observation to the
*             standard VFP collection base class. Mirrors `jsCustom` behavior
*             so code using collections receives error notifications consistently.
* Attributes: lSendError - logical : forward errors to observer
*             oObserver - object : observer object for events
*      Usage: loColl = CREATEOBJECT('jsCollection')\n        loColl.Error(42, 'Add', _LINE)
*      Notes: Shares the same UniqueId pattern used by other base classes.
*========================================================================
DEFINE CLASS jsCollection AS COLLECTION

	* Common error handling routine ->

	* These properties and methods are to add to all non child of this classes
	* Properties for error handling
	lSendError = .T.                            && Flag to determine if errors should be sent
	oObserver = .NULL.

	nError = 0                                  && Numeric code of the last error

	lError = .F.                                && Flag to indicate if an error has occurred
	cErrorMsg = ""                && Stores the last error message
	cErrorMethod = ""

	cLastError   = ""							&& Custom coded error messages

	*------------------------------------------------------------------------
	*  Function: error
	*    Params: nError - numeric: error code
	*            cMethod - string: method name where error occurred
	*            nLine - numeric: line number of error in method
	*    Assume: Caller passes a meaningful error code and method context
	*   Returns: None
	*     Usage: THIS.Error(100, 'Process', _LINE)
	*      Note: Delegates to global `ErrorHandler` to set object error properties and log
	*------------------------------------------------------------------------
	PROCEDURE ERROR(nError, cMethod, nLine)
		ErrorHandler(THIS,MESSAGE(),nError, cMethod, nLine)
	ENDPROC
	* End of <- Common error handling routine

	FUNCTION cLastError_assign(tvValue)
		IF TYPE('goApp.oMsg')="O"  .AND. !EMPTY(tvValue)
			goApp.oMsg.AddError(THIS.Name + " : " + tvValue,OBS_EVT_HANDLED_CE)
		ENDIF
		THIS.cLastError = tvValue
	ENDFUNC

	FUNCTION SetError(tvValue,tnError)
		IF VARTYPE(tnError)="N"
			SetError(THIS,tvValue,tnError)
		ELSE 
			THIS.cLastError = tvValue	
		ENDIF
	ENDFUNC 
	
	*------------------------------------------------------------------------
	*  Function: Generate a unique id string
	*    Params: tnLen - Length of the unique id is 22
	*    Return: Unique id string
	*      Note: This function is replicated in collections/jscollections_base.prg
	*------------------------------------------------------------------------
	FUNCTION UniqueId()  AS STRING
		LOCAL lcGuidBinary
		lcGuidBinary = REPLICATE(CHR(0),16)
		* Declare and call CoCreateGuid from Ole32.dll
		DECLARE INTEGER CoCreateGuid IN Ole32.DLL STRING @lcGuidBinary
		CoCreateGuid(@lcGuidBinary)
		RETURN LEFT(STRCONV(lcGuidBinary,13),22)
	ENDFUNC

	FUNCTION CLEAR
		LOCAL lnI,loCol,lnCount
		lnCount = THIS.COUNT
		FOR lnI = lnCount TO 1 STEP -1
			THIS.REMOVE(lnI)
		ENDFOR
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: ReleaseAllItems
	*    Params: tlRelease - logical: if .T., calls Release() on all child objects
	*    Assume: Child objects may have Release() method
	*   Returns: None
	*     Usage: loColl.ReleaseAllItems(.T.)
	*      Note: When tlRelease=.T., recursively releases all objects and clears
	*            When tlRelease=.F., just clears the collection
	*------------------------------------------------------------------------
	FUNCTION ReleaseAllItems(tlRelease)
		LOCAL lnI, loChild, lnCount
		
		IF tlRelease
			lnCount = THIS.Count
			
			* Delete objects that have Release method
			FOR lnI = lnCount TO 1 STEP -1
				loChild = THIS.Item(lnI)
				IF VARTYPE(loChild) = "O"
					IF PEMSTATUS(loChild, "release", 5)
						loChild.Release()
					ENDIF
					loChild = .NULL.
				ENDIF
			ENDFOR
			
			lnCount = THIS.Count
			
			* Delete the references
			IF lnCount > 0
				FOR lnI = lnCount TO 1 STEP -1
					THIS.Remove(lnI)
				ENDFOR
			ENDIF
		ELSE
			lnCount = THIS.Count
			FOR lnI = lnCount TO 1 STEP -1
				THIS.Remove(lnI)
			ENDFOR
		ENDIF
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: IsPartOf
	*    Params: tuParm1 - string or numeric: key to check for existence
	*   Returns: Logical - .T. if key exists, .F. otherwise
	*     Usage: IF loColl.IsPartOf("MyKey") THEN ... ENDIF
	*      Note: Works with both string and numeric keys
	*------------------------------------------------------------------------
	FUNCTION IsPartOf(tuParm1)
		IF INLIST(VARTYPE(tuParm1), "C", "N")
			RETURN !EMPTY(THIS.GetKey(tuParm1))
		ELSE
			RETURN .F.
		ENDIF
	ENDFUNC

ENDDEFINE


*========================================================================
*      Class: jsTimer
*    Purpose: Timer class that also exposes base error handling features so
*             timed callbacks can report errors in the same way as other objects.
* Attributes: (inherits lSendError, oObserver, nError, lError, cErrorMsg, cErrorMethod, cLastError)
*      Usage: lo = CREATEOBJECT('jsTimer'); lo.Error(1,'Tick',_LINE)
*      Notes: Useful for periodic background tasks that need robust error handling
*========================================================================
DEFINE CLASS jsTimer AS TIMER 			    && relation is a lightware object for custom building but we need custom for

	* Common error handling routine ->

	* These properties and methods are to add to all non child of this classes
	* Properties for error handling
	lSendError = .T.                            && Flag to determine if errors should be sent
	oObserver = .NULL.
	nError = 0                                  && Numeric code of the last error

	lError = .F.                                && Flag to indicate if an error has occurred
	cErrorMsg = ""                && Stores the last error message
	cErrorMethod = ""

	cLastError   = ""							&& Custom coded error messages

	* Error handling procedure
	PROCEDURE ERROR(nError, cMethod, nLine)
		ErrorHandler(THIS,MESSAGE(),nError, cMethod, nLine)
	ENDPROC
	* End of <- Common error handling routine

	FUNCTION cLastError_assign(tvValue)
		IF TYPE('goApp.oMsg')="O"  .AND. !EMPTY(tvValue)
			goApp.oMsg.AddError(THIS.Name + " : " + tvValue,OBS_EVT_HANDLED_CE)
		ENDIF
		THIS.cLastError = tvValue
	ENDFUNC

	FUNCTION SetError(tvValue,tnError)
		IF VARTYPE(tnError)="N"
			SetError(THIS,tvValue,tnError)
		ELSE 
			THIS.cLastError = tvValue	
		ENDIF
	ENDFUNC 
	
ENDDEFINE


*--------------------------------------------------------------------------
*-- Accepts an object and a class name as parameters.
*-- Returns .T. if toObject was created from tcClass,
*-- either directly or indirectly. The function is called
*-- "IsA" since most inheritance relationships imply that
*-- the subclass "is a" superclass, with additional properties
*-- and/or methods. For example, if you create your own
*-- form class, that class "is" still "a" form.

*-- Note that we don't use the tSet object here for performance
*-- reasons. Code in the tBar class calls this function
*-- once for every bar, and it is much faster without having
*-- to create a tSet object each time.
*--------------------------------------------------------------------------
FUNCTION IsA(toObject, tcClass)


	LOCAL laClasses[1], ;
		llRetVal, ;
		lcSetExact

	IF VARTYPE(toObject)==T_OBJECT
		lcSetExact = SET('EXACT')
		SET EXACT ON
		=ACLASS(laClasses, toObject)
		* "Alias.Class" -> "Class" (was JustFieldName(), not defined in the project)
		llRetVal = ASCAN(laClasses, UPPER(GETWORDNUM(tcClass, GETWORDCOUNT(tcClass, "."), "."))) > 0
		SET EXACT &lcSetExact
		RETURN llRetVal
	ELSE
		RETURN .F.
	ENDIF

ENDFUNC


*========================================================================
*      Class: jsIniSection
*    Purpose: Read the properties of an object from one section of an ;
*             ini file. A key missing in the file is written with the ;
*             current value of the property ( the default of the class ), ;
*             so the file always shows every setting
* Attributes: cIniFile - full path of the ini file ( created when missing )
*             cSection - section name, for example "TrafficMonitor"
*             nRead    - keys read by the last Apply
*      Usage: loIni = CREATEOBJECT("jsIniSection", lcIniFile, "TrafficMonitor")
*             loIni.Apply(loMonitor, "nMaxErrorsPerMinute,cProtectedIps")
*      Notes: Key = property name ( nMaxErrorsPerMinute=10 ). Types: N, L ;
*             ( True / False ), C. Other types and objects are ignored. ;
*             Values up to 1024 characters
*========================================================================
DEFINE CLASS jsIniSection AS CUSTOM

	cIniFile = ""
	cSection = ""
	nRead = 0

	*------------------------------------------------------------------------
	*  Function: Store the file and the section, declare the API
	*    Params: tcIniFile - full path of the ini file
	*            tcSection - section name
	*------------------------------------------------------------------------
	FUNCTION INIT(tcIniFile, tcSection)
		THIS.cIniFile = IIF(VARTYPE(tcIniFile) = "C", ALLTRIM(tcIniFile), "")
		THIS.cSection = IIF(VARTYPE(tcSection) = "C", ALLTRIM(tcSection), "")
		DECLARE INTEGER GetPrivateProfileString IN Win32API AS jsIniGet ;
			STRING cSection, STRING cKey, STRING cDefault, STRING @cBuffer, ;
			INTEGER nSize, STRING cFile
		DECLARE INTEGER WritePrivateProfileString IN Win32API AS jsIniPut ;
			STRING cSection, STRING cKey, STRING cValue, STRING cFile
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Set the properties of an object from the section
	*    Params: toObject     - object to set
	*            tcProperties - comma list of property names
	*   Returns: Numeric - number of keys read, the missing ones are written
	*     Usage: loIni.Apply(THIS, "nBlockListDelay,cProtectedIps")
	*------------------------------------------------------------------------
	FUNCTION Apply(toObject, tcProperties) AS Number

		LOCAL lnI, lcProp, lcValue, lnRead

		lnRead = 0
		IF VARTYPE(toObject) # "O" .OR. EMPTY(THIS.cIniFile) .OR. EMPTY(THIS.cSection) ;
				.OR. VARTYPE(tcProperties) # "C"
			RETURN 0
		ENDIF

		FOR lnI = 1 TO GETWORDCOUNT(tcProperties, ",")
			lcProp = ALLTRIM(GETWORDNUM(tcProperties, lnI, ","))
			IF EMPTY(lcProp) .OR. !PEMSTATUS(toObject, lcProp, 5) .OR. ;
					!INLIST(VARTYPE(GETPEM(toObject, lcProp)), "N", "L", "C")
				LOOP
			ENDIF
			lcValue = THIS.GetValue(lcProp)
			IF ISNULL(lcValue)
				THIS.PutValue(lcProp, GETPEM(toObject, lcProp))
			ELSE
				THIS.SetProperty(toObject, lcProp, lcValue)
				lnRead = lnRead + 1
			ENDIF
		ENDFOR

		THIS.nRead = lnRead
		RETURN lnRead

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Read one key of the section
	*    Params: tcKey - key name
	*   Returns: String - the value, .NULL. when the key is missing
	*------------------------------------------------------------------------
	FUNCTION GetValue(tcKey)
		LOCAL lcBuffer, lnLen, lcMissing
		lcMissing = CHR(1) + "MISSING" + CHR(1)
		lcBuffer = SPACE(1024)
		lnLen = jsIniGet(THIS.cSection, tcKey, lcMissing, @lcBuffer, LEN(lcBuffer), THIS.cIniFile)
		lcBuffer = LEFT(lcBuffer, lnLen)
		RETURN IIF(lcBuffer == lcMissing, .NULL., ALLTRIM(lcBuffer))
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Write one key of the section
	*    Params: tcKey   - key name
	*            tvValue - value ( N, L or C )
	*   Returns: Logical - .T. when written
	*------------------------------------------------------------------------
	FUNCTION PutValue(tcKey, tvValue) AS Logical
		LOCAL lcValue
		DO CASE
			CASE VARTYPE(tvValue) = "L"
				lcValue = IIF(tvValue, "True", "False")
			CASE VARTYPE(tvValue) = "N"
				lcValue = TRANSFORM(tvValue)
			OTHERWISE
				lcValue = TRANSFORM(tvValue)
		ENDCASE
		RETURN jsIniPut(THIS.cSection, tcKey, lcValue, THIS.cIniFile) # 0
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Set one property from its text value
	*    Params: toObject - object
	*            tcProp   - property name
	*            tcValue  - text read in the ini
	*   Returns: Logical - .T.
	*------------------------------------------------------------------------
	PROTECTED FUNCTION SetProperty(toObject, tcProp, tcValue) AS Logical
		LOCAL lvValue
		DO CASE
			CASE VARTYPE(GETPEM(toObject, tcProp)) = "N"
				lvValue = VAL(tcValue)
			CASE VARTYPE(GETPEM(toObject, tcProp)) = "L"
				lvValue = INLIST(UPPER(tcValue), "TRUE", ".T.", "T", "YES", "ON", "1")
			OTHERWISE
				lvValue = tcValue
		ENDCASE
		toObject.&tcProp = lvValue
		RETURN .T.
	ENDFUNC

ENDDEFINE
