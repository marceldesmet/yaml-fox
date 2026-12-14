#INCLUDE js_package.h

*========================================================================
*      Class: YamlApplication
*    Purpose: Application layer of the yaml-fox addon: read and write ;
*             YAML texts and files, as an object or an OLE server
* Attributes: lKeepKeyOrder - Logical : .T. ( default ) the keys are ;
*                                       written back in the order read
*             lDates        - Logical : .T. plain ISO dates are read as ;
*                                       Date / DateTime
*             lAnsiFiles    - Logical : .T. files are Windows-1252, .F. ;
*                                       ( default ) UTF-8
*      Usage: loYaml = CREATEOBJECT("YamlApplication")
*             loData = loYaml.Deserialize(lcYaml)
*             lcYaml = loYaml.Serialize(loData)
*             loData = loYaml.LoadFile("c:\data\site.yaml")
*      Notes: UI free ( no MESSAGEBOX ): the menu actions are in ;
*             yaml_main.prg. JSON <-> YAML conversion is planned later. ;
*             Each call uses a new parser or writer: the errors of a call ;
*             are in lError / cLastError of the application
*========================================================================
DEFINE CLASS YamlApplication AS jsApplication OLEPUBLIC

	lKeepKeyOrder = .T.
	lDates = .T.
	lAnsiFiles = .F.
	nErrorLine = 0

	*------------------------------------------------------------------------
	*  Function: Read a YAML text
	*    Params: tcYaml - the YAML text
	*   Returns: Variant - Empty object, Collection or scalar, .NULL. on ;
	*            error ( lError, cLastError, nErrorLine )
	*------------------------------------------------------------------------
	FUNCTION Deserialize(tcYaml)
		LOCAL loParser, lvValue
		loParser = THIS._MakeParser()
		lvValue = loParser.Parse(tcYaml)
		THIS._CopyError(loParser)
		RETURN lvValue
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Write a value as YAML text
	*    Params: tvValue - object, Collection, jsParseArray or scalar
	*   Returns: Character - the YAML text, "" on error
	*------------------------------------------------------------------------
	FUNCTION Serialize(tvValue)
		LOCAL loWriter, lcYaml
		loWriter = CREATEOBJECT("jsYamlStringify")
		lcYaml = loWriter.Stringify(tvValue)
		THIS._CopyError(loWriter)
		RETURN lcYaml
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Read a YAML file
	*    Params: tcFile - full path of the file
	*   Returns: Variant - see Deserialize
	*------------------------------------------------------------------------
	FUNCTION LoadFile(tcFile)
		LOCAL loParser, lvValue
		loParser = THIS._MakeParser()
		lvValue = loParser.ParseFile(tcFile, THIS.lAnsiFiles)
		THIS._CopyError(loParser)
		RETURN lvValue
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Write a YAML file
	*    Params: tvValue - value to write
	*            tcFile  - full path of the file
	*   Returns: Logical - .T. when written
	*------------------------------------------------------------------------
	FUNCTION SaveFile(tvValue, tcFile)
		LOCAL loWriter, llDone
		loWriter = CREATEOBJECT("jsYamlStringify")
		llDone = loWriter.StringifyToFile(tvValue, tcFile, THIS.lAnsiFiles)
		THIS._CopyError(loWriter)
		RETURN llDone
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Read a YAML text and write it back ( check of a file, test ;
	*            of the round trip )
	*    Params: tcYaml - the YAML text
	*   Returns: Character - the YAML written from the values read, "" on error
	*------------------------------------------------------------------------
	FUNCTION Normalize(tcYaml)
		LOCAL lvValue
		lvValue = THIS.Deserialize(tcYaml)
		IF THIS.lError
			RETURN ""
		ENDIF
		RETURN THIS.Serialize(lvValue)
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: New parser with the settings of the application
	*   Returns: Object - jsYamlParser
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _MakeParser()
		LOCAL loParser
		loParser = CREATEOBJECT("jsYamlParser")
		loParser.lKeepKeyOrder = THIS.lKeepKeyOrder
		loParser.lDates = THIS.lDates
		RETURN loParser
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Keep the error of the last parser or writer
	*    Params: toWorker - jsYamlParser or jsYamlStringify
	*   Returns: Logical - .T. when the call had no error
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _CopyError(toWorker)
		THIS.lError = toWorker.lError
		THIS.nErrorLine = IIF(PEMSTATUS(toWorker, "nErrorLine", 5), toWorker.nErrorLine, 0)
		* Cleared on success: no error text of a previous call ( 2026-12-14 )
		THIS.cLastError = IIF(toWorker.lError, toWorker.cLastError, "")
		RETURN !toWorker.lError
	ENDFUNC

ENDDEFINE
