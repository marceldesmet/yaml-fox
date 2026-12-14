#INCLUDE js_package.h

*========================================================================
*      File: yaml_parser.prg
*   Purpose: YAML reader of the yaml-fox addon: jsYamlBase ( scalar rules ;
*            shared with the writer ) and jsYamlParser
*     Notes: Same output as json-fox: Empty objects for the mappings. The ;
*            sequences are VFP Collections ( not jsParseArray: no lost ;
*            empty value ). JSON is a YAML flow document: the parser also ;
*            reads JSON ( used for the compiled process plans )
*========================================================================

*========================================================================
*      Class: jsYamlBase
*    Purpose: Rules shared by the YAML reader and writer: type of a plain ;
*             scalar ( null, true, number, date ), property names
* Attributes: lDates     - Logical   : .T. a plain 2026-12-12 is a date, ;
*                                      2026-12-12T10:30:00 a datetime
*             cLineBreak - Character : line break of the block scalars ( | > )
*             cKeysProperty - Character : property that keeps the key order ;
*                                      of a mapping ( lKeepKeyOrder )
*      Usage: Base class only ( jsYamlParser, jsYamlStringify )
*========================================================================
DEFINE CLASS jsYamlBase AS jsCustom

	lDates = .T.
	cLineBreak = CHR(13) + CHR(10)
	cKeysProperty = "_yamlkeys"

	*------------------------------------------------------------------------
	*  Function: Type a plain ( not quoted ) scalar
	*    Params: tcText - text of the scalar
	*   Returns: Variant - .NULL., logical, number, date, datetime or the ;
	*            text itself
	*      Note: YAML 1.2 core schema: null ~ true false ( any case of the ;
	*            first letter or all ). A number with a leading 0 ( 0012 ) ;
	*            or more than 15 digits stays a string ( zip codes, ;
	*            invoice numbers )
	*------------------------------------------------------------------------
	FUNCTION PlainScalar(tcText)
		LOCAL lcText, lcLower, lvValue
		lcText = ALLTRIM(tcText, 1, " ", CHR(9))
		lcLower = LOWER(lcText)
		DO CASE
			CASE LEN(lcText) = 0 .OR. lcLower == "null" .OR. lcText == "~"
				lvValue = .NULL.
			CASE lcLower == "true"
				lvValue = .T.
			CASE lcLower == "false"
				lvValue = .F.
			CASE THIS.IsInteger(lcText)
				lvValue = INT(VAL(lcText))
			CASE THIS.IsFloat(lcText)
				lvValue = VAL(lcText)
			CASE THIS.lDates .AND. THIS.IsDateText(lcText)
				lvValue = THIS.TextToDate(lcText)
			OTHERWISE
				lvValue = lcText
		ENDCASE
		RETURN lvValue
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Is the text a YAML integer kept as a number
	*    Params: tcText - text
	*   Returns: Logical - .T. for [-+]digits, no leading 0, at most 15 digits
	*------------------------------------------------------------------------
	FUNCTION IsInteger(tcText)
		LOCAL lcDigits
		lcDigits = tcText
		IF LEFT(lcDigits, 1) $ "+-" .AND. LEN(lcDigits) > 1
			lcDigits = SUBSTR(lcDigits, 2)
		ENDIF
		IF LEN(lcDigits) = 0 .OR. LEN(lcDigits) > 15 .OR. LEN(CHRTRAN(lcDigits, "0123456789", "")) > 0
			RETURN .F.
		ENDIF
		RETURN !(LEFT(lcDigits, 1) == "0" .AND. LEN(lcDigits) > 1)
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Is the text a YAML float
	*    Params: tcText - text
	*   Returns: Logical - .T. for 1.5, -0.25, .5, 1e3, 2.5E-4
	*------------------------------------------------------------------------
	FUNCTION IsFloat(tcText)
		LOCAL lcText, lcMantissa, lcExponent, lnE, lnDot
		lcText = tcText
		IF LEFT(lcText, 1) $ "+-" .AND. LEN(lcText) > 1
			lcText = SUBSTR(lcText, 2)
		ENDIF
		lnE = AT("E", UPPER(lcText))
		IF lnE > 0
			lcMantissa = LEFT(lcText, lnE - 1)
			lcExponent = SUBSTR(lcText, lnE + 1)
			IF LEFT(lcExponent, 1) $ "+-" .AND. LEN(lcExponent) > 1
				lcExponent = SUBSTR(lcExponent, 2)
			ENDIF
			IF LEN(lcExponent) = 0 .OR. LEN(CHRTRAN(lcExponent, "0123456789", "")) > 0
				RETURN .F.
			ENDIF
		ELSE
			lcMantissa = lcText
		ENDIF
		lnDot = OCCURS(".", lcMantissa)
		IF lnDot > 1 .OR. (lnDot = 0 .AND. lnE = 0)
			RETURN .F.
		ENDIF
		IF LEN(CHRTRAN(lcMantissa, ".", "")) = 0 .OR. LEN(CHRTRAN(lcMantissa, "0123456789.", "")) > 0
			RETURN .F.
		ENDIF
		RETURN LEN(lcMantissa) <= 20
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Is the text an ISO date or datetime
	*    Params: tcText - text
	*   Returns: Logical - .T. for YYYY-MM-DD or YYYY-MM-DD[T ]HH:MM[:SS] ;
	*            ( fraction and time zone are accepted and ignored )
	*------------------------------------------------------------------------
	FUNCTION IsDateText(tcText)
		LOCAL lcMask
		IF LEN(tcText) < 10
			RETURN .F.
		ENDIF
		* 9 for a digit, the separators as they are
		lcMask = CHRTRAN(LEFT(tcText, 10), "0123456789", "9999999999")
		IF !(lcMask == "9999-99-99")
			RETURN .F.
		ENDIF
		IF LEN(tcText) = 10
			RETURN !ISNULL(THIS.TextToDate(tcText))
		ENDIF
		IF !(SUBSTR(tcText, 11, 1) $ "Tt ") .OR. LEN(tcText) < 16
			RETURN .F.
		ENDIF
		lcMask = CHRTRAN(SUBSTR(tcText, 12, 5), "0123456789", "9999999999")
		IF !(lcMask == "99:99")
			RETURN .F.
		ENDIF
		RETURN !ISNULL(THIS.TextToDate(tcText))
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Convert an ISO date or datetime text
	*    Params: tcText - YYYY-MM-DD or YYYY-MM-DD[T ]HH:MM[:SS]
	*   Returns: Date, Datetime or .NULL. when the date does not exist
	*------------------------------------------------------------------------
	FUNCTION TextToDate(tcText)
		LOCAL lnYear, lnMonth, lnDay, lnHour, lnMinute, lnSecond, ldDate
		lnYear = VAL(SUBSTR(tcText, 1, 4))
		lnMonth = VAL(SUBSTR(tcText, 6, 2))
		lnDay = VAL(SUBSTR(tcText, 9, 2))
		IF !BETWEEN(lnYear, 100, 9999) .OR. !BETWEEN(lnMonth, 1, 12) .OR. !BETWEEN(lnDay, 1, 31)
			RETURN .NULL.
		ENDIF
		ldDate = DATE(lnYear, lnMonth, 1) + lnDay - 1
		IF MONTH(ldDate) <> lnMonth
			RETURN .NULL.
		ENDIF
		IF LEN(tcText) <= 10
			RETURN ldDate
		ENDIF
		lnHour = VAL(SUBSTR(tcText, 12, 2))
		lnMinute = VAL(SUBSTR(tcText, 15, 2))
		lnSecond = IIF(SUBSTR(tcText, 17, 1) == ":", VAL(SUBSTR(tcText, 18, 2)), 0)
		IF lnHour > 23 .OR. lnMinute > 59 .OR. lnSecond > 59
			RETURN .NULL.
		ENDIF
		RETURN DATETIME(lnYear, lnMonth, lnDay, lnHour, lnMinute, lnSecond)
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Make a VFP property name from a YAML key
	*    Params: tcKey - key of the mapping
	*   Returns: Character - letters, digits and _ only, "_" in front of a ;
	*            leading digit ( same rule as the json-fox parser )
	*------------------------------------------------------------------------
	FUNCTION PropertyName(tcKey)
		LOCAL lcName, lnI, lcChar
		lcName = ""
		FOR lnI = 1 TO LEN(tcKey)
			lcChar = SUBSTR(tcKey, lnI, 1)
			IF BETWEEN(lcChar, "a", "z") .OR. BETWEEN(lcChar, "A", "Z") .OR. BETWEEN(lcChar, "0", "9") .OR. lcChar == "_"
				lcName = lcName + lcChar
			ELSE
				lcName = lcName + "_"
			ENDIF
		ENDFOR
		IF BETWEEN(LEFT(lcName, 1), "0", "9")
			lcName = "_" + lcName
		ENDIF
		RETURN LEFT(lcName, 128)
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Character of a \u or \x escape
	*    Params: tnCode - Unicode code point
	*   Returns: Character - the Windows-1252 character, "?" when it has none
	*------------------------------------------------------------------------
	FUNCTION UnicodeChar(tnCode)
		LOCAL lcChar, loException
		IF tnCode < 128
			RETURN CHR(tnCode)
		ENDIF
		IF tnCode > 65535
			RETURN "?"
		ENDIF
		lcChar = "?"
		TRY
			lcChar = STRCONV(CHR(BITAND(tnCode, 255)) + CHR(BITRSHIFT(tnCode, 8)), 6, 1252, 1)
		CATCH TO loException
			lcChar = "?"
		ENDTRY
		RETURN IIF(LEN(lcChar) = 1, lcChar, "?")
	ENDFUNC

ENDDEFINE

*========================================================================
*      Class: jsYamlParser
*    Purpose: Read a YAML document into VFP values: mappings are Empty ;
*             objects, sequences are Collections, scalars are typed
* Attributes: lKeepKeyOrder - Logical : .T. each mapping gets the property ;
*                                       cKeysProperty with its keys in order ;
*                                       ( used by jsYamlStringify )
*             nMaxDepth    - Numeric : deepest nesting accepted
*             nErrorLine   - Numeric : line of the last error
*             lStop        - Logical : .T. once an error stops the parse
*      Usage: loParser = CREATEOBJECT("jsYamlParser")
*             loData = loParser.Parse(lcYaml)
*             IF loParser.lError ... loParser.cLastError ( with the line )
*      Notes: Supported: block mappings and sequences, "- key: value" items, ;
*             flow [ ] and { } ( JSON ), plain, 'single' and "double" quoted ;
*             scalars with escapes, | and > block scalars ( chomping - + ), ;
*             comments, --- and ... ( first document only ). ;
*             Not supported ( error with the line ): anchors &, aliases *, ;
*             tags !, complex keys ?. Duplicate keys are an error. ;
*             Tabs are not allowed in the indentation
*========================================================================
DEFINE CLASS jsYamlParser AS jsYamlBase

	lKeepKeyOrder = .F.
	nMaxDepth = 64
	nErrorLine = 0
	lStop = .F.
	nLines = 0
	nLine = 0
	nDepth = 0
	DIMENSION aRaw[1]
	DIMENSION aIndent[1]
	DIMENSION aContent[1]

	*------------------------------------------------------------------------
	*  Function: Read a YAML ( or JSON ) text
	*    Params: tcYaml - the text ( Windows-1252, see ParseFile for UTF-8 )
	*   Returns: Variant - Empty object, Collection or scalar; .NULL. on ;
	*            error ( lError, cLastError ) or for an empty document
	*     Usage: loData = loParser.Parse("name: Fox" + CHR(13) + CHR(10) + "tags: [a, b]")
	*------------------------------------------------------------------------
	FUNCTION Parse(tcYaml)
		LOCAL lvResult, lcPoint
		lvResult = .NULL.
		THIS.lStop = .F.
		THIS.nErrorLine = 0
		IF VARTYPE(tcYaml) # "C"
			THIS._Fail("Parse: the YAML text is not a string", 0)
			RETURN .NULL.
		ENDIF
		lcPoint = SET("POINT")
		SET POINT TO "."
		THIS._SplitLines(tcYaml)
		THIS.nLine = 1
		THIS.nDepth = 0
		THIS._SkipBlank()
		IF !THIS.lStop .AND. THIS.nLine <= THIS.nLines
			lvResult = THIS._ParseNode(-1)
			THIS._SkipBlank()
			IF !THIS.lStop .AND. THIS.nLine <= THIS.nLines
				THIS._Fail("unexpected content, check the indentation", THIS.nLine)
			ENDIF
		ENDIF
		SET POINT TO (lcPoint)
		IF THIS.lStop
			lvResult = .NULL.
		ENDIF
		RETURN lvResult
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Read a YAML file
	*    Params: tcFile  - full path of the file
	*            tlAnsi  - .T. the file is Windows-1252, .F. ( default ) UTF-8
	*   Returns: Variant - see Parse; .NULL. when the file can not be read
	*      Note: A UTF-8 BOM is removed. UTF-8 is converted to Windows-1252
	*------------------------------------------------------------------------
	FUNCTION ParseFile(tcFile, tlAnsi)
		LOCAL lcText, loException
		lcText = .NULL.
		TRY
			lcText = FILETOSTR(tcFile)
		CATCH TO loException
			lcText = .NULL.
			THIS.lError = .T.
			THIS.cLastError = "ParseFile: " + loException.Message + " (" + TRANSFORM(tcFile) + ")"
		ENDTRY
		IF ISNULL(lcText)
			THIS.lStop = .T.
			RETURN .NULL.
		ENDIF
		IF LEFT(lcText, 3) == CHR(239) + CHR(187) + CHR(191)
			lcText = SUBSTR(lcText, 4)
			tlAnsi = .F.
		ENDIF
		IF !tlAnsi
			lcText = STRCONV(lcText, 11)
		ENDIF
		RETURN THIS.Parse(lcText)
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Stop the parse with an error
	*    Params: tcMessage - message
	*            tnLine    - line of the document ( 0: none )
	*   Returns: Logical - .F.
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _Fail(tcMessage, tnLine)
		IF THIS.lStop
			RETURN .F.
		ENDIF
		THIS.lStop = .T.
		THIS.nErrorLine = IIF(VARTYPE(tnLine) = "N", tnLine, 0)
		THIS.lError = .T.
		IF LEFT(tcMessage, 6) == "Parse:"
			THIS.cLastError = tcMessage
		ELSE
			THIS.cLastError = "Parse: line " + TRANSFORM(THIS.nErrorLine) + ": " + tcMessage
		ENDIF
		RETURN .F.
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Split the text in lines: raw text, indentation and content ;
	*            without comment
	*    Params: tcYaml - the text
	*   Returns: Numeric - number of lines
	*      Note: Directives ( % ) and the --- of the first document are ;
	*            blank lines. A second --- or ... ends the document
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _SplitLines(tcYaml)
		LOCAL lcText, lnCount, lnI, lcLine, lcTrim, lnIndent, llStarted, llEnded
		LOCAL ARRAY laLines[1]
		lcText = STRTRAN(tcYaml, CHR(13) + CHR(10), CHR(10))
		lcText = STRTRAN(lcText, CHR(13), CHR(10))
		IF LEFT(lcText, 3) == CHR(239) + CHR(187) + CHR(191)
			lcText = SUBSTR(lcText, 4)
		ENDIF
		lnCount = ALINES(laLines, lcText, 0, CHR(10))
		lnCount = MAX(lnCount, 1)
		DIMENSION THIS.aRaw[lnCount], THIS.aIndent[lnCount], THIS.aContent[lnCount]
		llStarted = .F.
		llEnded = .F.
		FOR lnI = 1 TO lnCount
			lcLine = IIF(VARTYPE(laLines[lnI]) = "C", laLines[lnI], "")
			THIS.aRaw[lnI] = lcLine
			THIS.aIndent[lnI] = 0
			THIS.aContent[lnI] = ""
			IF llEnded
				LOOP
			ENDIF
			lcTrim = ALLTRIM(lcLine, 1, " ", CHR(9))
			DO CASE
				CASE !llStarted .AND. LEFT(lcTrim, 1) == "%"
					* Directive ( %YAML 1.2 ): nothing to read
				CASE LEFT(lcLine, 3) == "---" .AND. (LEN(lcLine) = 3 .OR. SUBSTR(lcLine, 4, 1) $ " " + CHR(9))
					IF llStarted
						llEnded = .T.
					ELSE
						llStarted = .T.
						THIS.aContent[lnI] = THIS._StripComment(ALLTRIM(SUBSTR(lcLine, 4), 1, " ", CHR(9)))
					ENDIF
				CASE LEFT(lcLine, 3) == "..." .AND. LEN(RTRIM(lcLine)) = 3
					llEnded = .T.
				OTHERWISE
					lnIndent = LEN(lcLine) - LEN(LTRIM(lcLine))
					THIS.aIndent[lnI] = lnIndent
					THIS.aContent[lnI] = RTRIM(THIS._StripComment(SUBSTR(lcLine, lnIndent + 1)), 1, " ", CHR(9))
					IF LEFT(THIS.aContent[lnI], 1) == CHR(9)
						IF LEN(ALLTRIM(THIS.aContent[lnI], 1, " ", CHR(9))) > 0
							THIS._Fail("tab in the indentation, use spaces", lnI)
						ENDIF
						THIS.aContent[lnI] = ""
					ENDIF
					IF LEN(THIS.aContent[lnI]) > 0
						llStarted = .T.
					ENDIF
			ENDCASE
		ENDFOR
		THIS.nLines = lnCount
		RETURN lnCount
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Remove the comment at the end of a line
	*    Params: tcText - line without its indentation
	*   Returns: Character - the line without the comment
	*      Note: # starts a comment at the start or after a space, outside ;
	*            the quotes
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _StripComment(tcText)
		LOCAL lnI, lnLen, lcChar, lcQuote, lcPrevious
		IF !("#" $ tcText)
			RETURN tcText
		ENDIF
		lcQuote = ""
		lcPrevious = " "
		lnLen = LEN(tcText)
		lnI = 1
		DO WHILE lnI <= lnLen
			lcChar = SUBSTR(tcText, lnI, 1)
			DO CASE
				CASE lcQuote == '"'
					IF lcChar == "\"
						lnI = lnI + 1
					ELSE
						IF lcChar == '"'
							lcQuote = ""
						ENDIF
					ENDIF
				CASE lcQuote == "'"
					IF lcChar == "'"
						IF SUBSTR(tcText, lnI + 1, 1) == "'"
							lnI = lnI + 1
						ELSE
							lcQuote = ""
						ENDIF
					ENDIF
				CASE lcChar $ ["'] .AND. lcPrevious $ " [{,:-" + CHR(9)
					lcQuote = lcChar
				CASE lcChar == "#" .AND. lcPrevious $ " " + CHR(9)
					RETURN LEFT(tcText, lnI - 1)
			ENDCASE
			lcPrevious = lcChar
			lnI = lnI + 1
		ENDDO
		RETURN tcText
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Move to the next line with content
	*   Returns: Logical - .T. when a line with content is found
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _SkipBlank()
		DO WHILE THIS.nLine <= THIS.nLines
			IF LEN(THIS.aContent[THIS.nLine]) > 0
				RETURN .T.
			ENDIF
			THIS.nLine = THIS.nLine + 1
		ENDDO
		RETURN .F.
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Is the content a sequence item ( "- value" or "-" )
	*    Params: tcContent - content of a line
	*   Returns: Logical - .T. for a sequence item
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _IsSeqItem(tcContent)
		RETURN tcContent == "-" .OR. LEFT(tcContent, 2) == "- " .OR. LEFT(tcContent, 2) == "-" + CHR(9)
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Position after the closing quote of a quoted scalar
	*    Params: tcText - text starting with the quote
	*   Returns: Numeric - position after the closing quote, 0 when not closed
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _QuotedEnd(tcText)
		LOCAL lcQuote, lnI, lnLen, lcChar
		lcQuote = LEFT(tcText, 1)
		lnLen = LEN(tcText)
		lnI = 2
		DO WHILE lnI <= lnLen
			lcChar = SUBSTR(tcText, lnI, 1)
			DO CASE
				CASE lcQuote == '"' .AND. lcChar == "\"
					lnI = lnI + 1
				CASE lcChar == lcQuote .AND. lcQuote == "'" .AND. SUBSTR(tcText, lnI + 1, 1) == "'"
					lnI = lnI + 1
				CASE lcChar == lcQuote
					RETURN lnI + 1
			ENDCASE
			lnI = lnI + 1
		ENDDO
		RETURN 0
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Split a mapping entry "key: value"
	*    Params: tcContent - content of the line
	*            rcKey     - ( by reference ) the key
	*            rcRest    - ( by reference ) the value text, "" when on the ;
	*                        next lines
	*   Returns: Logical - .T. when the line is a mapping entry
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _SplitKey(tcContent, rcKey, rcRest)
		LOCAL lcFirst, lnEnd, lcAfter, lnI, lnLen
		lcFirst = LEFT(tcContent, 1)
		IF LEN(tcContent) = 0 .OR. lcFirst $ "[{#" .OR. THIS._IsSeqItem(tcContent)
			RETURN .F.
		ENDIF
		IF lcFirst == "?" .AND. (LEN(tcContent) = 1 .OR. SUBSTR(tcContent, 2, 1) == " ")
			THIS._Fail("complex keys ( ? ) are not supported", THIS.nLine)
			RETURN .F.
		ENDIF
		IF lcFirst $ ["']
			lnEnd = THIS._QuotedEnd(tcContent)
			IF lnEnd = 0
				RETURN .F.
			ENDIF
			lcAfter = LTRIM(SUBSTR(tcContent, lnEnd))
			IF !(LEFT(lcAfter, 1) == ":") .OR. !(LEN(lcAfter) = 1 .OR. SUBSTR(lcAfter, 2, 1) $ " " + CHR(9))
				RETURN .F.
			ENDIF
			lnI = 1
			rcKey = THIS._ParseQuoted(LEFT(tcContent, lnEnd - 1), @lnI)
			rcRest = ALLTRIM(SUBSTR(lcAfter, 2), 1, " ", CHR(9))
			RETURN !THIS.lStop
		ENDIF
		lnLen = LEN(tcContent)
		FOR lnI = 1 TO lnLen
			IF SUBSTR(tcContent, lnI, 1) == ":" .AND. (lnI = lnLen .OR. SUBSTR(tcContent, lnI + 1, 1) $ " " + CHR(9))
				rcKey = RTRIM(LEFT(tcContent, lnI - 1), 1, " ", CHR(9))
				rcRest = ALLTRIM(SUBSTR(tcContent, lnI + 1), 1, " ", CHR(9))
				RETURN LEN(rcKey) > 0
			ENDIF
		ENDFOR
		RETURN .F.
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Read the node that starts on the current line
	*    Params: tnParentIndent - indentation of the parent ( -1: root )
	*   Returns: Variant - mapping, sequence or scalar
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _ParseNode(tnParentIndent)
		LOCAL lcContent, lvValue, lcKey, lcRest
		lvValue = .NULL.
		IF THIS.lStop
			RETURN .NULL.
		ENDIF
		THIS.nDepth = THIS.nDepth + 1
		IF THIS.nDepth > THIS.nMaxDepth
			THIS._Fail("nesting deeper than " + TRANSFORM(THIS.nMaxDepth), THIS.nLine)
			RETURN .NULL.
		ENDIF
		lcContent = THIS.aContent[THIS.nLine]
		lcKey = ""
		lcRest = ""
		DO CASE
			CASE THIS._IsSeqItem(lcContent)
				lvValue = THIS._ParseSequence(THIS.aIndent[THIS.nLine])
			CASE THIS._SplitKey(lcContent, @lcKey, @lcRest)
				lvValue = THIS._ParseMapping(THIS.aIndent[THIS.nLine])
			CASE !THIS.lStop
				THIS.nLine = THIS.nLine + 1
				lvValue = THIS._ParseValue(lcContent, tnParentIndent, .F.)
		ENDCASE
		THIS.nDepth = THIS.nDepth - 1
		RETURN lvValue
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Read a block mapping
	*    Params: tnIndent - indentation of its keys
	*   Returns: Object - Empty object, one property per key
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _ParseMapping(tnIndent)
		LOCAL loObject, lcContent, lcKey, lcRest, lcProp, lvValue, lcKeys, lnLine
		loObject = CREATEOBJECT("Empty")
		lcKeys = ""
		DO WHILE !THIS.lStop
			IF !THIS._SkipBlank() .OR. THIS.aIndent[THIS.nLine] < tnIndent
				EXIT
			ENDIF
			lnLine = THIS.nLine
			lcContent = THIS.aContent[lnLine]
			IF THIS.aIndent[lnLine] > tnIndent
				THIS._Fail("bad indentation", lnLine)
				EXIT
			ENDIF
			IF THIS._IsSeqItem(lcContent)
				THIS._Fail("a list item where a key is expected", lnLine)
				EXIT
			ENDIF
			lcKey = ""
			lcRest = ""
			IF !THIS._SplitKey(lcContent, @lcKey, @lcRest)
				THIS._Fail("a key ( name: value ) is expected", lnLine)
				EXIT
			ENDIF
			THIS.nLine = lnLine + 1
			lvValue = THIS._ParseValue(lcRest, tnIndent, .T.)
			IF THIS.lStop
				EXIT
			ENDIF
			lcProp = THIS.PropertyName(lcKey)
			IF PEMSTATUS(loObject, lcProp, 5)
				THIS._Fail("duplicate key " + lcKey, lnLine)
				EXIT
			ENDIF
			ADDPROPERTY(loObject, lcProp, lvValue)
			IF THIS.lKeepKeyOrder
				lcKeys = lcKeys + lcKey + CHR(2) + lcProp + CHR(1)
			ENDIF
		ENDDO
		IF THIS.lKeepKeyOrder .AND. !THIS.lStop
			ADDPROPERTY(loObject, THIS.cKeysProperty, lcKeys)
		ENDIF
		RETURN loObject
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Read a block sequence
	*    Params: tnIndent - indentation of its "-"
	*   Returns: Object - Collection of the items
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _ParseSequence(tnIndent)
		LOCAL loList, lcContent, lcRest, lnItemIndent, lvValue, lcKey, lcValue
		loList = CREATEOBJECT("Collection")
		DO WHILE !THIS.lStop
			IF !THIS._SkipBlank() .OR. THIS.aIndent[THIS.nLine] < tnIndent
				EXIT
			ENDIF
			IF THIS.aIndent[THIS.nLine] > tnIndent
				THIS._Fail("bad indentation in the list", THIS.nLine)
				EXIT
			ENDIF
			lcContent = THIS.aContent[THIS.nLine]
			IF !THIS._IsSeqItem(lcContent)
				* The next key of the parent mapping ( list at the indentation of the keys )
				EXIT
			ENDIF
			lcRest = SUBSTR(lcContent, 2)
			lnItemIndent = tnIndent + 1 + LEN(lcRest) - LEN(LTRIM(lcRest))
			lcRest = ALLTRIM(lcRest, 1, " ", CHR(9))
			lcKey = ""
			lcValue = ""
			DO CASE
				CASE LEN(lcRest) = 0
					THIS.nLine = THIS.nLine + 1
					lvValue = THIS._ParseValue("", tnIndent, .F.)
				CASE THIS._IsSeqItem(lcRest) .OR. THIS._SplitKey(lcRest, @lcKey, @lcValue)
					* "- key: value" or "- - item": the line is read again at the item indentation
					THIS.aIndent[THIS.nLine] = lnItemIndent
					THIS.aContent[THIS.nLine] = lcRest
					lvValue = THIS._ParseNode(tnIndent)
				OTHERWISE
					THIS.nLine = THIS.nLine + 1
					lvValue = THIS._ParseValue(lcRest, tnIndent, .F.)
			ENDCASE
			IF THIS.lStop
				EXIT
			ENDIF
			loList.ADD(lvValue)
		ENDDO
		RETURN loList
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Read the value of a key or of a list item
	*    Params: tcRest      - text after "key:" or "-"
	*            tnIndent    - indentation of the key or of the "-"
	*            tlInMapping - .T. for a key: a list may start at the same ;
	*                          indentation on the next line
	*   Returns: Variant - the value
	*      Note: The current line is the line after the key
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _ParseValue(tcRest, tnIndent, tlInMapping)
		LOCAL lcFirst
		lcFirst = LEFT(tcRest, 1)
		DO CASE
			CASE LEN(tcRest) = 0
				IF THIS._SkipBlank()
					DO CASE
						CASE THIS.aIndent[THIS.nLine] > tnIndent
							RETURN THIS._ParseNode(tnIndent)
						CASE tlInMapping .AND. THIS.aIndent[THIS.nLine] = tnIndent .AND. THIS._IsSeqItem(THIS.aContent[THIS.nLine])
							RETURN THIS._ParseSequence(tnIndent)
					ENDCASE
				ENDIF
				RETURN .NULL.
			CASE lcFirst $ "|>"
				RETURN THIS._ParseBlockScalar(tcRest, tnIndent)
			CASE lcFirst $ "&*!"
				THIS._Fail("anchors ( & ), aliases ( * ) and tags ( ! ) are not supported", THIS.nLine - 1)
				RETURN .NULL.
		ENDCASE
		RETURN THIS._ParseInline(tcRest, tnIndent)
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Read a value written on the line: flow [ ] { }, quoted or ;
	*            plain scalar ( with its continuation lines )
	*    Params: tcText   - the value text
	*            tnIndent - indentation of the owner key or "-"
	*   Returns: Variant - the value
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _ParseInline(tcText, tnIndent)
		LOCAL lcText, lnPos, lvValue, lnLine, lcKey, lcRest
		lcText = tcText
		lnLine = THIS.nLine - 1
		* A flow collection or a quoted scalar can go on on the next lines
		DO WHILE !THIS._IsComplete(lcText) .AND. THIS.nLine <= THIS.nLines
			lcText = lcText + " " + ALLTRIM(THIS.aRaw[THIS.nLine], 1, " ", CHR(9))
			THIS.nLine = THIS.nLine + 1
		ENDDO
		IF !THIS._IsComplete(lcText)
			THIS._Fail("quote or bracket not closed", lnLine)
			RETURN .NULL.
		ENDIF
		IF LEN(lcText) > 0 .AND. LEFT(lcText, 1) $ "'[{" + '"'
			lnPos = 1
			lvValue = THIS._ParseFlow(lcText, @lnPos, .F.)
			IF !THIS.lStop .AND. LEN(ALLTRIM(SUBSTR(lcText, lnPos), 1, " ", CHR(9))) > 0
				THIS._Fail("unexpected text after the value: " + LEFT(ALLTRIM(SUBSTR(lcText, lnPos)), 30), lnLine)
			ENDIF
			RETURN lvValue
		ENDIF
		* Plain scalar: the more indented lines go on ( folded with a space )
		DO WHILE THIS._SkipBlank() .AND. THIS.aIndent[THIS.nLine] > tnIndent
			lcKey = ""
			lcRest = ""
			IF THIS._IsSeqItem(THIS.aContent[THIS.nLine]) .OR. THIS._SplitKey(THIS.aContent[THIS.nLine], @lcKey, @lcRest)
				THIS._Fail("a value can not have both a text and nested keys or items", THIS.nLine)
				RETURN .NULL.
			ENDIF
			lcText = lcText + " " + THIS.aContent[THIS.nLine]
			THIS.nLine = THIS.nLine + 1
		ENDDO
		RETURN THIS.PlainScalar(lcText)
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Are the quotes and brackets of a value closed
	*    Params: tcText - value text
	*   Returns: Logical - .T. when closed ( always for a plain scalar )
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _IsComplete(tcText)
		LOCAL lnI, lnLen, lcChar, lcQuote, lnDepth, lcPrevious
		IF LEN(tcText) = 0 .OR. !(LEFT(tcText, 1) $ "'[{" + '"')
			RETURN .T.
		ENDIF
		lcQuote = ""
		lnDepth = 0
		lcPrevious = " "
		lnLen = LEN(tcText)
		lnI = 1
		DO WHILE lnI <= lnLen
			lcChar = SUBSTR(tcText, lnI, 1)
			DO CASE
				CASE lcQuote == '"'
					IF lcChar == "\"
						lnI = lnI + 1
					ELSE
						IF lcChar == '"'
							lcQuote = ""
						ENDIF
					ENDIF
				CASE lcQuote == "'"
					IF lcChar == "'"
						IF SUBSTR(tcText, lnI + 1, 1) == "'"
							lnI = lnI + 1
						ELSE
							lcQuote = ""
						ENDIF
					ENDIF
				CASE lcChar $ ["'] .AND. lcPrevious $ " [{,:" + CHR(9)
					lcQuote = lcChar
				CASE lcChar $ "[{"
					lnDepth = lnDepth + 1
				CASE lcChar $ "]}"
					lnDepth = lnDepth - 1
			ENDCASE
			IF lnI > 1 .AND. LEN(lcQuote) = 0 .AND. !(LEFT(tcText, 1) $ "[{")
				* The quoted scalar is closed
				RETURN .T.
			ENDIF
			lcPrevious = lcChar
			lnI = lnI + 1
		ENDDO
		RETURN LEN(lcQuote) = 0 .AND. lnDepth <= 0
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Read a flow value: [ list ], { map }, quoted or plain scalar
	*    Params: tcText  - the whole value text
	*            rnPos   - ( by reference ) position, moved after the value
	*            tlInFlow - .T. inside [ ] or { }: a plain scalar ends at , ] }
	*   Returns: Variant - the value
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _ParseFlow(tcText, rnPos, tlInFlow)
		LOCAL lcChar, lvValue, loList, loObject, lcKey, lcProp, lnStart, lnLen, llKeyEnd, lcKeys
		lnLen = LEN(tcText)
		rnPos = THIS._SkipSpaces(tcText, rnPos)
		lcChar = SUBSTR(tcText, rnPos, 1)
		DO CASE
			CASE THIS.lStop
				RETURN .NULL.

			CASE LEN(lcChar) = 0
				RETURN .NULL.

			CASE lcChar == "["
				loList = CREATEOBJECT("Collection")
				rnPos = rnPos + 1
				DO WHILE !THIS.lStop
					rnPos = THIS._SkipSpaces(tcText, rnPos)
					lcChar = SUBSTR(tcText, rnPos, 1)
					IF lcChar == "]"
						rnPos = rnPos + 1
						EXIT
					ENDIF
					IF rnPos > lnLen
						THIS._Fail("] expected", THIS.nLine - 1)
						EXIT
					ENDIF
					lvValue = THIS._ParseFlow(tcText, @rnPos, .T.)
					IF THIS.lStop
						EXIT
					ENDIF
					loList.ADD(lvValue)
					rnPos = THIS._SkipSpaces(tcText, rnPos)
					lcChar = SUBSTR(tcText, rnPos, 1)
					DO CASE
						CASE lcChar == ","
							rnPos = rnPos + 1
						CASE lcChar == "]"
							rnPos = rnPos + 1
							EXIT
						OTHERWISE
							THIS._Fail(", or ] expected in the list", THIS.nLine - 1)
					ENDCASE
				ENDDO
				RETURN loList

			CASE lcChar == "{"
				loObject = CREATEOBJECT("Empty")
				lcKeys = ""
				rnPos = rnPos + 1
				DO WHILE !THIS.lStop
					rnPos = THIS._SkipSpaces(tcText, rnPos)
					lcChar = SUBSTR(tcText, rnPos, 1)
					IF lcChar == "}"
						rnPos = rnPos + 1
						EXIT
					ENDIF
					IF rnPos > lnLen
						THIS._Fail("} expected", THIS.nLine - 1)
						EXIT
					ENDIF
					* Key: quoted, or plain up to ":" followed by a space , } or the end
					IF lcChar $ ["']
						lcKey = THIS._ParseQuoted(tcText, @rnPos)
					ELSE
						lnStart = rnPos
						llKeyEnd = .F.
						DO WHILE rnPos <= lnLen .AND. !llKeyEnd
							lcChar = SUBSTR(tcText, rnPos, 1)
							DO CASE
								CASE lcChar == ":" .AND. (rnPos = lnLen .OR. SUBSTR(tcText, rnPos + 1, 1) $ " ,}" + CHR(9))
									llKeyEnd = .T.
								CASE lcChar $ ",}"
									llKeyEnd = .T.
								OTHERWISE
									rnPos = rnPos + 1
							ENDCASE
						ENDDO
						lcKey = ALLTRIM(SUBSTR(tcText, lnStart, rnPos - lnStart), 1, " ", CHR(9))
					ENDIF
					IF THIS.lStop
						EXIT
					ENDIF
					rnPos = THIS._SkipSpaces(tcText, rnPos)
					lvValue = .NULL.
					IF SUBSTR(tcText, rnPos, 1) == ":"
						rnPos = THIS._SkipSpaces(tcText, rnPos + 1)
						IF !(SUBSTR(tcText, rnPos, 1) $ ",}")
							lvValue = THIS._ParseFlow(tcText, @rnPos, .T.)
						ENDIF
					ENDIF
					IF THIS.lStop
						EXIT
					ENDIF
					lcProp = THIS.PropertyName(lcKey)
					IF LEN(lcProp) = 0 .OR. PEMSTATUS(loObject, lcProp, 5)
						THIS._Fail("empty or duplicate key " + lcKey, THIS.nLine - 1)
						EXIT
					ENDIF
					ADDPROPERTY(loObject, lcProp, lvValue)
					IF THIS.lKeepKeyOrder
						lcKeys = lcKeys + lcKey + CHR(2) + lcProp + CHR(1)
					ENDIF
					rnPos = THIS._SkipSpaces(tcText, rnPos)
					lcChar = SUBSTR(tcText, rnPos, 1)
					DO CASE
						CASE lcChar == ","
							rnPos = rnPos + 1
						CASE lcChar == "}"
							rnPos = rnPos + 1
							EXIT
						OTHERWISE
							THIS._Fail(", or } expected in the mapping", THIS.nLine - 1)
					ENDCASE
				ENDDO
				IF THIS.lKeepKeyOrder .AND. !THIS.lStop
					ADDPROPERTY(loObject, THIS.cKeysProperty, lcKeys)
				ENDIF
				RETURN loObject

			CASE lcChar $ ["']
				RETURN THIS._ParseQuoted(tcText, @rnPos)

			CASE lcChar $ "&*!"
				THIS._Fail("anchors ( & ), aliases ( * ) and tags ( ! ) are not supported", THIS.nLine - 1)
				RETURN .NULL.
		ENDCASE

		* Plain scalar
		lnStart = rnPos
		IF tlInFlow
			DO WHILE rnPos <= lnLen .AND. !(SUBSTR(tcText, rnPos, 1) $ ",]}")
				rnPos = rnPos + 1
			ENDDO
		ELSE
			rnPos = lnLen + 1
		ENDIF
		RETURN THIS.PlainScalar(SUBSTR(tcText, lnStart, rnPos - lnStart))
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Skip the spaces and tabs
	*    Params: tcText - text
	*            tnPos  - start position
	*   Returns: Numeric - position of the next other character
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _SkipSpaces(tcText, tnPos)
		LOCAL lnPos
		lnPos = tnPos
		DO WHILE lnPos <= LEN(tcText) .AND. SUBSTR(tcText, lnPos, 1) $ " " + CHR(9)
			lnPos = lnPos + 1
		ENDDO
		RETURN lnPos
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Read a 'single' or "double" quoted scalar
	*    Params: tcText - text
	*            rnPos  - ( by reference ) position of the quote, moved after ;
	*                     the closing quote
	*   Returns: Character - the string ( a quoted scalar is never typed )
	*      Note: Double quoted escapes: \\ \" \/ \0 \a \b \t \n \v \f \r \e ;
	*            \_ ( no-break space ) \xHH \uHHHH. Single quoted: '' is '
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _ParseQuoted(tcText, rnPos)
		LOCAL lcQuote, lcResult, lnLen, lcChar, lcNext, lnCode, lnSize
		lcQuote = SUBSTR(tcText, rnPos, 1)
		lcResult = ""
		lnLen = LEN(tcText)
		rnPos = rnPos + 1
		DO WHILE rnPos <= lnLen
			lcChar = SUBSTR(tcText, rnPos, 1)
			IF lcQuote == "'"
				IF lcChar == "'"
					IF SUBSTR(tcText, rnPos + 1, 1) == "'"
						lcResult = lcResult + "'"
						rnPos = rnPos + 2
						LOOP
					ENDIF
					rnPos = rnPos + 1
					RETURN lcResult
				ENDIF
				lcResult = lcResult + lcChar
				rnPos = rnPos + 1
				LOOP
			ENDIF
			DO CASE
				CASE lcChar == '"'
					rnPos = rnPos + 1
					RETURN lcResult
				CASE lcChar == "\"
					lcNext = SUBSTR(tcText, rnPos + 1, 1)
					rnPos = rnPos + 2
					DO CASE
						CASE LEN(lcNext) = 0
							THIS._Fail("escape \ at the end of the text", THIS.nLine - 1)
							RETURN lcResult
						CASE lcNext == "n"
							lcResult = lcResult + CHR(10)
						CASE lcNext == "r"
							lcResult = lcResult + CHR(13)
						CASE lcNext == "t" .OR. lcNext == CHR(9)
							lcResult = lcResult + CHR(9)
						CASE lcNext $ ["\/ ]
							lcResult = lcResult + lcNext
						CASE lcNext == "0"
							lcResult = lcResult + CHR(0)
						CASE lcNext == "a"
							lcResult = lcResult + CHR(7)
						CASE lcNext == "b"
							lcResult = lcResult + CHR(8)
						CASE lcNext == "v"
							lcResult = lcResult + CHR(11)
						CASE lcNext == "f"
							lcResult = lcResult + CHR(12)
						CASE lcNext == "e"
							lcResult = lcResult + CHR(27)
						CASE lcNext == "_"
							lcResult = lcResult + CHR(160)
						CASE lcNext $ "xuU"
							lnSize = ICASE(lcNext == "x", 2, lcNext == "u", 4, 8)
							lnCode = THIS._HexValue(SUBSTR(tcText, rnPos, lnSize))
							IF lnCode < 0
								THIS._Fail("bad \" + lcNext + " escape", THIS.nLine - 1)
								RETURN lcResult
							ENDIF
							lcResult = lcResult + IIF(lcNext == "x", CHR(MIN(lnCode, 255)), THIS.UnicodeChar(lnCode))
							rnPos = rnPos + lnSize
						OTHERWISE
							THIS._Fail("unknown escape \" + lcNext, THIS.nLine - 1)
							RETURN lcResult
					ENDCASE
				OTHERWISE
					lcResult = lcResult + lcChar
					rnPos = rnPos + 1
			ENDCASE
		ENDDO
		THIS._Fail("quote not closed", THIS.nLine - 1)
		RETURN lcResult
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Value of a hexadecimal text
	*    Params: tcHex - hexadecimal digits
	*   Returns: Numeric - the value, -1 when the text is not hexadecimal
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _HexValue(tcHex)
		LOCAL lnValue, lnI, lnDigit
		IF LEN(tcHex) = 0
			RETURN -1
		ENDIF
		lnValue = 0
		FOR lnI = 1 TO LEN(tcHex)
			lnDigit = AT(UPPER(SUBSTR(tcHex, lnI, 1)), "0123456789ABCDEF") - 1
			IF lnDigit < 0
				RETURN -1
			ENDIF
			lnValue = lnValue * 16 + lnDigit
		ENDFOR
		RETURN lnValue
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Read a block scalar ( | literal, > folded )
	*    Params: tcHeader - header: | or > with optional - + and indent digit
	*            tnIndent - indentation of the owner key or "-"
	*   Returns: Character - the text, lines joined with cLineBreak
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _ParseBlockScalar(tcHeader, tnIndent)
		LOCAL lcStyle, lcChomp, lnExplicit, lnI, lcChar, lnBlockIndent, lcRaw, lnLineIndent
		LOCAL loLines, lnLast, lnTrailing, lcText, llPrevText, lcLine
		lcStyle = LEFT(tcHeader, 1)
		lcChomp = ""
		lnExplicit = 0
		FOR lnI = 2 TO LEN(tcHeader)
			lcChar = SUBSTR(tcHeader, lnI, 1)
			DO CASE
				CASE lcChar $ "-+"
					lcChomp = lcChar
				CASE BETWEEN(lcChar, "1", "9")
					lnExplicit = VAL(lcChar)
				CASE lcChar $ " " + CHR(9)
				OTHERWISE
					THIS._Fail("bad block scalar header " + tcHeader, THIS.nLine - 1)
					RETURN ""
			ENDCASE
		ENDFOR
		loLines = CREATEOBJECT("Collection")
		lnBlockIndent = IIF(lnExplicit > 0, MAX(tnIndent, 0) + lnExplicit, 0)
		DO WHILE THIS.nLine <= THIS.nLines
			lcRaw = THIS.aRaw[THIS.nLine]
			IF LEN(ALLTRIM(lcRaw, 1, " ", CHR(9))) = 0
				loLines.ADD(IIF(lnBlockIndent > 0, SUBSTR(lcRaw, lnBlockIndent + 1), ""))
				THIS.nLine = THIS.nLine + 1
				LOOP
			ENDIF
			lnLineIndent = LEN(lcRaw) - LEN(LTRIM(lcRaw))
			IF lnBlockIndent = 0
				lnBlockIndent = lnLineIndent
			ENDIF
			IF lnLineIndent < lnBlockIndent .OR. lnBlockIndent <= tnIndent
				EXIT
			ENDIF
			loLines.ADD(SUBSTR(lcRaw, lnBlockIndent + 1))
			THIS.nLine = THIS.nLine + 1
		ENDDO
		* Trailing empty lines: only kept with +
		lnLast = loLines.COUNT
		DO WHILE lnLast > 0 .AND. LEN(ALLTRIM(loLines.ITEM(lnLast), 1, " ", CHR(9))) = 0
			lnLast = lnLast - 1
		ENDDO
		lnTrailing = loLines.COUNT - lnLast
		lcText = ""
		llPrevText = .F.
		FOR lnI = 1 TO lnLast
			lcLine = loLines.ITEM(lnI)
			DO CASE
				CASE lcStyle == "|"
					lcText = lcText + IIF(lnI > 1, THIS.cLineBreak, "") + lcLine
				CASE LEN(lcLine) = 0
					lcText = lcText + THIS.cLineBreak
					llPrevText = .F.
				CASE llPrevText .AND. !(LEFT(lcLine, 1) $ " " + CHR(9))
					lcText = lcText + " " + lcLine
				CASE llPrevText
					lcText = lcText + THIS.cLineBreak + lcLine
				OTHERWISE
					lcText = lcText + lcLine
					llPrevText = .T.
			ENDCASE
			IF lcStyle == ">" .AND. LEN(lcLine) > 0
				llPrevText = .T.
			ENDIF
		ENDFOR
		IF lnLast > 0
			DO CASE
				CASE lcChomp == "-"
				CASE lcChomp == "+"
					lcText = lcText + REPLICATE(THIS.cLineBreak, lnTrailing + 1)
				OTHERWISE
					lcText = lcText + THIS.cLineBreak
			ENDCASE
		ENDIF
		RETURN lcText
	ENDFUNC

ENDDEFINE
