#INCLUDE js_package.h

*========================================================================
*      Class: jsYamlStringify
*    Purpose: Write VFP values as a YAML document: objects are mappings, ;
*             Collections and json-fox arrays ( jsParseArray ) are ;
*             sequences, scalars are typed or quoted when needed
* Attributes: nIndentStep  - Numeric : spaces per level ( 2 )
*             lQuoteYaml11 - Logical : .T. quote yes, no, on, off, y, n ;
*                                      ( booleans for YAML 1.1 readers like ;
*                                      Python PyYAML )
*      Usage: loWriter = CREATEOBJECT("jsYamlStringify")
*             lcYaml = loWriter.Stringify(loData)
*      Notes: Needs yaml_parser.prg ( jsYamlBase ). Key order: the order ;
*             kept by the parser ( lKeepKeyOrder ), else the order of ;
*             AMEMBERS ( alphabetical ), keys in lower case like json-fox. ;
*             A multi-line text with cLineBreak line breaks is a | block, ;
*             any other control character is a "double quoted" escape
*========================================================================
DEFINE CLASS jsYamlStringify AS jsYamlBase

	nIndentStep = 2
	lQuoteYaml11 = .T.
	nDepth = 0
	nMaxDepth = 64

	*------------------------------------------------------------------------
	*  Function: Write a value as a YAML document
	*    Params: tvValue - object, Collection, jsParseArray or scalar
	*   Returns: Character - the YAML text ( lines end with cLineBreak ), "" ;
	*            on error ( lError, cLastError )
	*     Usage: lcYaml = loWriter.Stringify(loData)
	*------------------------------------------------------------------------
	FUNCTION Stringify(tvValue)
		LOCAL lcYaml, lcPoint
		lcPoint = SET("POINT")
		SET POINT TO "."
		THIS.nDepth = 0
		IF THIS._IsBlockNode(tvValue)
			lcYaml = THIS._Render(tvValue, 0)
		ELSE
			lcYaml = THIS._ScalarLine("", tvValue, 0)
		ENDIF
		SET POINT TO (lcPoint)
		RETURN IIF(THIS.lError, "", lcYaml)
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Write a YAML file ( UTF-8 without BOM )
	*    Params: tvValue - value to write
	*            tcFile  - full path of the file
	*            tlAnsi  - .T. write Windows-1252 instead of UTF-8
	*   Returns: Logical - .T. when written
	*------------------------------------------------------------------------
	FUNCTION StringifyToFile(tvValue, tcFile, tlAnsi)
		LOCAL lcYaml, llDone, loException
		lcYaml = THIS.Stringify(tvValue)
		IF THIS.lError
			RETURN .F.
		ENDIF
		llDone = .F.
		TRY
			=STRTOFILE(IIF(tlAnsi, lcYaml, STRCONV(lcYaml, 9)), tcFile)
			llDone = .T.
		CATCH TO loException
			llDone = .F.
			THIS.lError = .T.
			THIS.cLastError = "StringifyToFile: " + loException.Message + " (" + TRANSFORM(tcFile) + ")"
		ENDTRY
		RETURN llDone
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Kind of a value
	*    Params: tvValue - value
	*   Returns: Character - "seq", "map" or "scalar"
	*------------------------------------------------------------------------
	FUNCTION Kind(tvValue)
		IF VARTYPE(tvValue) # "O"
			RETURN "scalar"
		ENDIF
		* IsA ( jsbases.prg, ACLASS ): an Empty object has no BaseClass and ;
		* jsParseArray hides it ( error 1734 ). jsParseArray is a jsArray
		IF IsA(tvValue, "Collection") .OR. IsA(tvValue, "jsArray")
			RETURN "seq"
		ENDIF
		RETURN "map"
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Items of a sequence
	*    Params: toValue - Collection or jsParseArray / jsArray
	*   Returns: Object - Collection of the items ( a 2 dimension array gives ;
	*            one Collection per row )
	*      Note: json-fox: an array with one empty item is an empty array ;
	*            ( jsArray.PUSH can not tell them apart )
	*------------------------------------------------------------------------
	FUNCTION SeqItems(toValue)
		LOCAL loItems, lnRows, lnCols, lnRow, lnCol, loRow, lvItem
		IF IsA(toValue, "Collection")
			RETURN toValue
		ENDIF
		loItems = CREATEOBJECT("Collection")
		lnRows = ALEN(toValue.ITEM, 1)
		lnCols = ALEN(toValue.ITEM, 2)
		IF lnRows = 1 .AND. lnCols <= 1
			lvItem = toValue.ITEM[1]
			IF VARTYPE(lvItem) # "O" .AND. EMPTY(lvItem)
				RETURN loItems
			ENDIF
		ENDIF
		FOR lnRow = 1 TO lnRows
			IF lnCols <= 1
				loItems.ADD(toValue.ITEM[lnRow])
			ELSE
				loRow = CREATEOBJECT("Collection")
				FOR lnCol = 1 TO lnCols
					loRow.ADD(toValue.ITEM[lnRow, lnCol])
				ENDFOR
				loItems.ADD(loRow)
			ENDIF
		ENDFOR
		RETURN loItems
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Keys of a mapping, in writing order
	*    Params: toObject - the object
	*   Returns: Object - Collection of the property names, key = the YAML key
	*------------------------------------------------------------------------
	FUNCTION MapKeys(toObject)
		LOCAL loKeys, lcKeys, lnCount, lnI, lcPair, lcKey, lcProp, lnMembers, llEmpty
		LOCAL ARRAY laPairs[1], laMembers[1]
		loKeys = CREATEOBJECT("Collection")
		* Order kept by the parser: key CHR(2) property CHR(1)
		IF PEMSTATUS(toObject, THIS.cKeysProperty, 5)
			lcKeys = GETPEM(toObject, THIS.cKeysProperty)
			IF VARTYPE(lcKeys) = "C"
				lnCount = ALINES(laPairs, lcKeys, 4, CHR(1))
				FOR lnI = 1 TO lnCount
					lcPair = laPairs[lnI]
					lcKey = GETWORDNUM(lcPair, 1, CHR(2))
					lcProp = GETWORDNUM(lcPair, 2, CHR(2))
					IF !EMPTY(lcProp) .AND. PEMSTATUS(toObject, lcProp, 5) .AND. loKeys.GETKEY(UPPER(lcProp)) = 0
						loKeys.ADD(lcKey, UPPER(lcProp))
					ENDIF
				ENDFOR
			ENDIF
		ENDIF
		* Other properties ( added after the parse, or no kept order )
		* An Empty object ( or SCATTER NAME ) has only its data; an other ;
		* object: its user defined properties
		llEmpty = IsA(toObject, "Empty")
		IF llEmpty
			lnMembers = AMEMBERS(laMembers, toObject, 0)
		ELSE
			lnMembers = AMEMBERS(laMembers, toObject, 1, "U")
		ENDIF
		FOR lnI = 1 TO lnMembers
			IF llEmpty
				lcProp = UPPER(laMembers[lnI])
			ELSE
				IF !(UPPER(laMembers[lnI, 2]) == "PROPERTY")
					LOOP
				ENDIF
				lcProp = UPPER(laMembers[lnI, 1])
			ENDIF
			IF !(lcProp == UPPER(THIS.cKeysProperty)) .AND. loKeys.GETKEY(lcProp) = 0
				loKeys.ADD(LOWER(lcProp), lcProp)
			ENDIF
		ENDFOR
		RETURN loKeys
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Is the value written as an indented block
	*    Params: tvValue - value
	*   Returns: Logical - .T. for a mapping or a sequence that is not empty
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _IsBlockNode(tvValue)
		LOCAL lcKind, loItems, loKeys
		lcKind = THIS.Kind(tvValue)
		DO CASE
			CASE lcKind == "seq"
				loItems = THIS.SeqItems(tvValue)
				RETURN loItems.COUNT > 0
			CASE lcKind == "map"
				loKeys = THIS.MapKeys(tvValue)
				RETURN loKeys.COUNT > 0
		ENDCASE
		RETURN .F.
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Write a mapping or a sequence
	*    Params: tvValue  - the value ( block node )
	*            tnIndent - indentation of its lines
	*   Returns: Character - the lines
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _Render(tvValue, tnIndent)
		LOCAL lcOut, loItems, lnI, lvItem, loKeys, lcKey, lcProp, lvValue, lcSub, lnArray
		lcOut = ""
		THIS.nDepth = THIS.nDepth + 1
		IF THIS.nDepth > THIS.nMaxDepth
			THIS.lError = .T.
			THIS.cLastError = "Stringify: nesting deeper than " + TRANSFORM(THIS.nMaxDepth) + " ( circular reference ? )"
			RETURN ""
		ENDIF
		IF THIS.Kind(tvValue) == "seq"
			loItems = THIS.SeqItems(tvValue)
			FOR lnI = 1 TO loItems.COUNT
				lvItem = loItems.ITEM(lnI)
				IF THIS._IsBlockNode(lvItem)
					* The item block is written one level deeper, its first line gets the "- "
					lcSub = THIS._Render(lvItem, tnIndent + THIS.nIndentStep)
					lcOut = lcOut + SPACE(tnIndent) + "- " + SUBSTR(lcSub, tnIndent + THIS.nIndentStep + 1)
				ELSE
					lcOut = lcOut + THIS._ScalarLine(SPACE(tnIndent) + "-", lvItem, tnIndent)
				ENDIF
				IF THIS.lError
					EXIT
				ENDIF
			ENDFOR
		ELSE
			loKeys = THIS.MapKeys(tvValue)
			FOR lnI = 1 TO loKeys.COUNT
				lcKey = loKeys.ITEM(lnI)
				lcProp = loKeys.GETKEY(lnI)
				lnArray = THIS._ArrayLength(tvValue, lcProp)
				IF lnArray > 0
					lvValue = THIS._ArrayToCollection(tvValue, lcProp, lnArray)
				ELSE
					lvValue = GETPEM(tvValue, lcProp)
				ENDIF
				IF THIS._IsBlockNode(lvValue)
					lcOut = lcOut + SPACE(tnIndent) + THIS.FormatKey(lcKey) + ":" + THIS.cLineBreak + ;
						THIS._Render(lvValue, tnIndent + THIS.nIndentStep)
				ELSE
					lcOut = lcOut + THIS._ScalarLine(SPACE(tnIndent) + THIS.FormatKey(lcKey) + ":", lvValue, tnIndent)
				ENDIF
				IF THIS.lError
					EXIT
				ENDIF
			ENDFOR
		ENDIF
		THIS.nDepth = THIS.nDepth - 1
		RETURN lcOut
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Length of an array property
	*    Params: toObject - object
	*            tcProp   - property name
	*   Returns: Numeric - number of elements, 0 when not an array
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _ArrayLength(toObject, tcProp)
		LOCAL lcExpr
		lcExpr = "toObject." + tcProp
		IF TYPE(lcExpr, 1) == "A"
			RETURN ALEN(toObject.&tcProp)
		ENDIF
		RETURN 0
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Copy an array property in a Collection
	*    Params: toObject - object
	*            tcProp   - property name
	*            tnCount  - number of elements
	*   Returns: Object - Collection of the elements
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _ArrayToCollection(toObject, tcProp, tnCount)
		LOCAL loItems, lnI
		loItems = CREATEOBJECT("Collection")
		FOR lnI = 1 TO tnCount
			loItems.ADD(EVALUATE("toObject." + tcProp + "[" + TRANSFORM(lnI) + "]"))
		ENDFOR
		RETURN loItems
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Write a scalar after its prefix ( "key:" or "-" )
	*    Params: tcPrefix - "key:", "-" or "" for the root
	*            tvValue  - the scalar ( or an empty mapping / sequence )
	*            tnIndent - indentation of the prefix
	*   Returns: Character - the line, or the | block lines
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _ScalarLine(tcPrefix, tvValue, tnIndent)
		LOCAL lcHeader, lcBody, lnTrailing, lnI, lnCount, lcOut, lcPad
		LOCAL ARRAY laLines[1]
		IF VARTYPE(tvValue) $ "CM" .AND. THIS._IsBlockText(tvValue)
			* | block: literal lines one level deeper
			lcBody = tvValue
			lnTrailing = 0
			DO WHILE RIGHT(lcBody, LEN(THIS.cLineBreak)) == THIS.cLineBreak
				lcBody = LEFT(lcBody, LEN(lcBody) - LEN(THIS.cLineBreak))
				lnTrailing = lnTrailing + 1
			ENDDO
			lcHeader = ICASE(lnTrailing = 0, "|-", lnTrailing = 1, "|", "|+")
			lcPad = SPACE(IIF(LEN(tcPrefix) = 0, THIS.nIndentStep, tnIndent + THIS.nIndentStep))
			lnCount = ALINES(laLines, STRTRAN(lcBody, THIS.cLineBreak, CHR(10)), 0, CHR(10))
			lcOut = IIF(LEN(tcPrefix) = 0, "", tcPrefix + " ") + lcHeader + THIS.cLineBreak
			FOR lnI = 1 TO lnCount
				lcOut = lcOut + IIF(LEN(laLines[lnI]) = 0, "", lcPad + laLines[lnI]) + THIS.cLineBreak
			ENDFOR
			IF lnTrailing > 1
				lcOut = lcOut + REPLICATE(THIS.cLineBreak, lnTrailing - 1)
			ENDIF
			RETURN lcOut
		ENDIF
		RETURN IIF(LEN(tcPrefix) = 0, "", tcPrefix + " ") + THIS.FormatScalar(tvValue) + THIS.cLineBreak
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Can a text be written as a | block
	*    Params: tcText - text
	*   Returns: Logical - .T. when it has line breaks, all equal to ;
	*            cLineBreak, no other control character but tab, and no ;
	*            space at the start of its first line
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _IsBlockText(tcText)
		LOCAL lcRest, lnI
		IF !(CHR(10) $ tcText) .OR. LEFT(tcText, 1) $ " " + CHR(9) .OR. LEFT(tcText, LEN(THIS.cLineBreak)) == THIS.cLineBreak
			RETURN .F.
		ENDIF
		lcRest = STRTRAN(tcText, THIS.cLineBreak, "")
		FOR lnI = 0 TO 31
			IF lnI # 9 .AND. CHR(lnI) $ lcRest
				RETURN .F.
			ENDIF
		ENDFOR
		RETURN .T.
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Write a key, quoted when needed
	*    Params: tcKey - key
	*   Returns: Character - the key text
	*------------------------------------------------------------------------
	FUNCTION FormatKey(tcKey)
		IF THIS._NeedsQuotes(tcKey)
			RETURN THIS.QuoteText(tcKey)
		ENDIF
		RETURN tcKey
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Write a scalar on one line
	*    Params: tvValue - value
	*   Returns: Character - YAML text of the value
	*------------------------------------------------------------------------
	FUNCTION FormatScalar(tvValue)
		LOCAL lcType, lcText
		IF ISNULL(tvValue)
			RETURN "null"
		ENDIF
		lcType = VARTYPE(tvValue)
		DO CASE
			CASE lcType == "L"
				RETURN IIF(tvValue, "true", "false")
			CASE lcType $ "NIBFY"
				RETURN THIS._FormatNumber(IIF(lcType == "Y", MTON(tvValue), tvValue))
			CASE lcType == "D"
				RETURN IIF(EMPTY(tvValue), "null", TRANSFORM(DTOS(tvValue), "@R 9999-99-99"))
			CASE lcType == "T"
				RETURN IIF(EMPTY(tvValue), "null", TTOC(tvValue, 3))
			CASE lcType $ "CM"
				IF THIS._NeedsQuotes(tvValue)
					RETURN THIS.QuoteText(tvValue)
				ENDIF
				RETURN tvValue
			CASE lcType == "O"
				RETURN IIF(THIS.Kind(tvValue) == "seq", "[]", "{}")
			CASE lcType $ "QWG"
				* Binary: base64 text
				RETURN THIS.QuoteText(STRCONV(tvValue, 13))
		ENDCASE
		RETURN "null"
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Write a number without thousand separator
	*    Params: tnValue - number
	*   Returns: Character - 12, -0.5, 1234.75
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _FormatNumber(tnValue)
		LOCAL lcText
		IF tnValue = INT(tnValue) .AND. ABS(tnValue) < 1E15
			RETURN ALLTRIM(STR(tnValue, 20, 0))
		ENDIF
		lcText = ALLTRIM(STR(tnValue, 30, 10))
		IF "." $ lcText
			lcText = RTRIM(RTRIM(lcText, 1, "0"), 1, ".")
		ENDIF
		RETURN lcText
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Does a text need quotes to stay a string
	*    Params: tcText - text
	*   Returns: Logical - .T. when the plain text would be read back as ;
	*            another value or would break the YAML syntax
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _NeedsQuotes(tcText)
		LOCAL lcFirst, lcLower, lnI, lcPoint
		IF LEN(tcText) = 0
			RETURN .T.
		ENDIF
		lcFirst = LEFT(tcText, 1)
		lcLower = LOWER(tcText)
		DO CASE
			CASE lcFirst $ " " + CHR(9) .OR. RIGHT(tcText, 1) $ " " + CHR(9)
				RETURN .T.
			CASE lcFirst $ ",[]{}#&*!|>%@`'" + '"'
				RETURN .T.
			CASE lcFirst $ "-?:" .AND. (LEN(tcText) = 1 .OR. SUBSTR(tcText, 2, 1) == " ")
				RETURN .T.
			CASE ": " $ tcText .OR. " #" $ tcText .OR. RIGHT(tcText, 1) == ":"
				RETURN .T.
			CASE tcText == "---" .OR. tcText == "..."
				RETURN .T.
			CASE THIS.lQuoteYaml11 .AND. ("," + lcLower + ",") $ ",yes,no,on,off,y,n,"  && not INLIST: with SET EXACT OFF "name" = "n"
				RETURN .T.
			CASE THIS.lQuoteYaml11 .AND. ":" $ tcText .AND. BETWEEN(lcFirst, "0", "9")
				* 12:30 is a number for YAML 1.1 readers
				RETURN .T.
		ENDCASE
		FOR lnI = 0 TO 31
			IF CHR(lnI) $ tcText
				RETURN .T.
			ENDIF
		ENDFOR
		IF CHR(127) $ tcText
			RETURN .T.
		ENDIF
		* Read back as null, logical, number or date: quoted
		RETURN VARTYPE(THIS.PlainScalar(tcText)) # "C" .OR. !(THIS.PlainScalar(tcText) == tcText)
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Write a "double quoted" text with escapes
	*    Params: tcText - text
	*   Returns: Character - the quoted text
	*------------------------------------------------------------------------
	FUNCTION QuoteText(tcText)
		LOCAL lcText, lnI
		lcText = STRTRAN(tcText, "\", "\\")
		lcText = STRTRAN(lcText, '"', '\"')
		lcText = STRTRAN(lcText, CHR(9), "\t")
		lcText = STRTRAN(lcText, CHR(10), "\n")
		lcText = STRTRAN(lcText, CHR(13), "\r")
		FOR lnI = 0 TO 31
			IF CHR(lnI) $ lcText
				lcText = STRTRAN(lcText, CHR(lnI), "\x" + RIGHT(TRANSFORM(lnI, "@0"), 2))
			ENDIF
		ENDFOR
		lcText = STRTRAN(lcText, CHR(127), "\x7F")
		RETURN '"' + lcText + '"'
	ENDFUNC

ENDDEFINE
