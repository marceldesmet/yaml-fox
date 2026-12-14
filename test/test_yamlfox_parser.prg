*========================================================================
*      Class: Not a class but the parser test of the yaml-fox addon
*    Purpose: Checks jsYamlParser: scalars and their types, mappings, ;
*             sequences, flow collections, block scalars, escapes, JSON ;
*             input, key order and the errors with their line
* Attributes: tlBlockchain - .T. when run by the test runner (uses goDebugLog)
*      Usage: DO ("test\test_yamlfox_parser.prg")
*      Notes: Run from the repository root. The errors raised on purpose are ;
*             removed from goApp.oMsg at the end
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
LOCAL lcNL, lnStart, lnI, loParser, loData, lcYaml, loItem
LOCAL ARRAY laDummy[1]
lcNL = CHR(13) + CHR(10)
lnStart = goApp.oMsg.COUNT

? "--- Scalars and types"
lcYaml = "name: Fox" + lcNL + ;
	"count: 12" + lcNL + ;
	"price: -1.5" + lcNL + ;
	"active: true" + lcNL + ;
	"nothing: null" + lcNL + ;
	"tilde: ~" + lcNL + ;
	"zip: 0012" + lcNL + ;
	"day: 2026-12-12" + lcNL + ;
	"stamp: 2026-12-12T10:30:00" + lcNL + ;
	'quoted: "12"' + lcNL + ;
	"single: 'it''s'" + lcNL + ;
	"url: http://www.greenshop.be/a#b" + lcNL + ;
	"note: plain text # a comment" + lcNL + ;
	"# full line comment" + lcNL + ;
	"empty:" + lcNL
loParser = CREATEOBJECT("jsYamlParser")
loData = loParser.Parse(lcYaml)
loDebugLog.Assert(!loParser.lError .AND. VARTYPE(loData) == "O", "Mapping read without error " + loParser.cLastError)
IF VARTYPE(loData) == "O"
	loDebugLog.Assert(loData.name == "Fox", "plain string")
	loDebugLog.Assert(VARTYPE(loData.count) == "N" .AND. loData.count = 12, "integer")
	loDebugLog.Assert(VARTYPE(loData.price) == "N" .AND. loData.price = -1.5, "float")
	loDebugLog.Assert(VARTYPE(loData.active) == "L" .AND. loData.active, "true")
	loDebugLog.Assert(ISNULL(loData.nothing) .AND. ISNULL(loData.tilde) .AND. ISNULL(loData.empty), "null, ~ and no value")
	loDebugLog.Assert(loData.zip == "0012", "leading 0 stays a string")
	loDebugLog.Assert(VARTYPE(loData.day) == "D" .AND. loData.day = DATE(2026, 12, 12), "date")
	loDebugLog.Assert(VARTYPE(loData.stamp) == "T" .AND. loData.stamp = DATETIME(2026, 12, 12, 10, 30, 0), "datetime")
	loDebugLog.Assert(loData.quoted == "12", "quoted number stays a string")
	loDebugLog.Assert(loData.single == "it's", "single quoted with ''")
	loDebugLog.Assert(loData.url == "http://www.greenshop.be/a#b", "# without a space before is not a comment")
	loDebugLog.Assert(loData.note == "plain text", "comment at the end of a line removed")
ENDIF

? "--- Nested mappings and sequences"
lcYaml = "invoice:" + lcNL + ;
	"  number: 7C20LR30W83" + lcNL + ;
	"  lines:" + lcNL + ;
	"    - sku: A1" + lcNL + ;
	"      qty: 2" + lcNL + ;
	"    - sku: B2" + lcNL + ;
	"      qty: 1" + lcNL + ;
	"tags: [web, 'store', 3]" + lcNL + ;
	"point: {x: 1, y: two}" + lcNL + ;
	"empty_list: []" + lcNL + ;
	"empty_map: {}" + lcNL + ;
	"same_indent:" + lcNL + ;
	"- a" + lcNL + ;
	"- - b1" + lcNL + ;
	"  - b2" + lcNL + ;
	"last: end" + lcNL
loParser = CREATEOBJECT("jsYamlParser")
loData = loParser.Parse(lcYaml)
loDebugLog.Assert(!loParser.lError .AND. VARTYPE(loData) == "O", "Nested document read without error " + loParser.cLastError)
IF VARTYPE(loData) == "O"
	loDebugLog.Assert(loData.invoice.number == "7C20LR30W83", "nested mapping")
	loDebugLog.Assert(LOWER(loData.invoice.lines.BaseClass) == "collection" .AND. loData.invoice.lines.COUNT = 2, "sequence is a Collection of 2")
	loItem = loData.invoice.lines.ITEM(2)
	loDebugLog.Assert(loItem.sku == "B2" .AND. loItem.qty = 1, "- key: value items are mappings")
	loDebugLog.Assert(loData.tags.COUNT = 3 .AND. loData.tags.ITEM(2) == "store" .AND. loData.tags.ITEM(3) = 3, "flow sequence")
	loDebugLog.Assert(loData.point.x = 1 .AND. loData.point.y == "two", "flow mapping")
	loDebugLog.Assert(loData.empty_list.COUNT = 0, "empty flow sequence")
	loDebugLog.Assert(VARTYPE(loData.empty_map) == "O" .AND. AMEMBERS(laDummy, loData.empty_map, 0) = 0, "empty flow mapping")
	loDebugLog.Assert(loData.same_indent.COUNT = 2 .AND. loData.same_indent.ITEM(2).COUNT = 2, "list at the key indentation and - - nested list")
	loDebugLog.Assert(loData.last == "end", "key after the list")
ENDIF

? "--- Block scalars"
lcYaml = "literal: |" + lcNL + ;
	"  line 1" + lcNL + ;
	"    indented" + lcNL + ;
	"" + lcNL + ;
	"  line 3" + lcNL + ;
	"folded: >" + lcNL + ;
	"  one" + lcNL + ;
	"  two" + lcNL + ;
	"" + lcNL + ;
	"  three" + lcNL + ;
	"strip: |-" + lcNL + ;
	"  no break" + lcNL + ;
	"items:" + lcNL + ;
	"  - |" + lcNL + ;
	"    in a list" + lcNL
loParser = CREATEOBJECT("jsYamlParser")
loData = loParser.Parse(lcYaml)
loDebugLog.Assert(!loParser.lError .AND. VARTYPE(loData) == "O", "Block scalars read without error " + loParser.cLastError)
IF VARTYPE(loData) == "O"
	loDebugLog.Assert(loData.literal == "line 1" + lcNL + "  indented" + lcNL + lcNL + "line 3" + lcNL, "| keeps the lines and one final break")
	loDebugLog.Assert(loData.folded == "one two" + lcNL + "three" + lcNL, "> folds the lines, an empty line is a break")
	loDebugLog.Assert(loData.strip == "no break", "|- strips the final break")
	loDebugLog.Assert(loData.items.ITEM(1) == "in a list" + lcNL, "| block as a list item")
ENDIF

? "--- Escapes"
lcYaml = 'text: "tab\there\nnew \"q\" é \\"'
loParser = CREATEOBJECT("jsYamlParser")
loData = loParser.Parse(lcYaml)
loDebugLog.Assert(!loParser.lError .AND. VARTYPE(loData) == "O", "Escapes read without error " + loParser.cLastError)
IF VARTYPE(loData) == "O"
	loDebugLog.Assert(loData.text == "tab" + CHR(9) + "here" + CHR(10) + 'new "q" ' + CHR(233) + " \", "tab, new line, quote, accent and backslash escapes")
ENDIF

? "--- JSON is read as YAML flow"
lcYaml = '{"code":"invoice_status_update","version":1,"steps":[{"id":"load","with":{"invno":"$invno"}},' + ;
	'{"id":"log","when":"update == \"Sended\""}],"flag":false,"none":null,"s":""}'
loParser = CREATEOBJECT("jsYamlParser")
loParser.lDates = .F.
loData = loParser.Parse(lcYaml)
loDebugLog.Assert(!loParser.lError .AND. VARTYPE(loData) == "O", "JSON read without error " + loParser.cLastError)
IF VARTYPE(loData) == "O"
	loDebugLog.Assert(loData.code == "invoice_status_update" .AND. loData.version = 1, "JSON strings and numbers")
	loDebugLog.Assert(loData.steps.COUNT = 2 .AND. GETPEM(GETPEM(loData.steps.ITEM(1), "with"), "invno") == "$invno", "JSON array of objects")
	loDebugLog.Assert(GETPEM(loData.steps.ITEM(2), "when") == [update == "Sended"], "JSON escaped quotes")
	loDebugLog.Assert(!loData.flag .AND. ISNULL(loData.none) .AND. loData.s == "", "JSON false, null and empty string")
ENDIF

? "--- Multi-line JSON ( beautified )"
lcYaml = "{" + lcNL + '    "a": [' + lcNL + "        1," + lcNL + "        2" + lcNL + "    ]," + lcNL + '    "b": "x"' + lcNL + "}"
loParser = CREATEOBJECT("jsYamlParser")
loData = loParser.Parse(lcYaml)
loDebugLog.Assert(!loParser.lError .AND. VARTYPE(loData) == "O" .AND. loData.a.COUNT = 2 .AND. loData.b == "x", ;
	"JSON on several lines " + loParser.cLastError)

? "--- Key order"
loParser = CREATEOBJECT("jsYamlParser")
loParser.lKeepKeyOrder = .T.
loData = loParser.Parse("zeta: 1" + lcNL + "alpha: 2" + lcNL + "My-Key: 3" + lcNL)
loDebugLog.Assert(VARTYPE(loData) == "O" .AND. PEMSTATUS(loData, "_yamlkeys", 5), "lKeepKeyOrder adds _yamlkeys")
IF VARTYPE(loData) == "O" .AND. PEMSTATUS(loData, "_yamlkeys", 5)
	loDebugLog.Assert(loData._yamlkeys == "zeta" + CHR(2) + "zeta" + CHR(1) + "alpha" + CHR(2) + "alpha" + CHR(1) + "My-Key" + CHR(2) + "My_Key" + CHR(1), ;
		"keys in order, with their property name")
	loDebugLog.Assert(loData.my_key = 3, "My-Key is the property My_Key")
ENDIF

? "--- No code errors in the valid documents"
loDebugLog.Assert(goApp.oMsg.COUNT = lnStart, "No error added to goApp.oMsg [" + TRANSFORM(goApp.oMsg.COUNT - lnStart) + " new]")

? "--- Errors with their line"
=CheckYamlError(loDebugLog, "a: 1" + lcNL + "a: 2", 2, "duplicate key")
=CheckYamlError(loDebugLog, "a: 1" + lcNL + CHR(9) + "b: 2", 2, "tab in the indentation")
=CheckYamlError(loDebugLog, "a: &x 1", 1, "anchors")
=CheckYamlError(loDebugLog, 'a: "not closed', 1, "quote or bracket not closed")
=CheckYamlError(loDebugLog, "a:" + lcNL + "    b: 1" + lcNL + "  c: 2", 3, "bad indentation")
=CheckYamlError(loDebugLog, "a: text" + lcNL + "  b: 1", 2, "both a text and nested keys")
=CheckYamlError(loDebugLog, "a: 1" + lcNL + "- b", 2, "list item where a key is expected")

*========================================================================
* Errors raised on purpose: out of goApp.oMsg
FOR lnI = goApp.oMsg.COUNT TO lnStart + 1 STEP -1
	goApp.oMsg.REMOVE(lnI)
ENDFOR

IF !tlBlockChain
	loDebugLog.SUMMARY()
ENDIF
RETURN

*------------------------------------------------------------------------
*  Function: Check that a YAML text gives an error on a line
*    Params: toLog    - ClipConsoleLog
*            tcYaml   - the YAML text
*            tnLine   - line expected
*            tcText   - part of the message expected
*   Returns: Logical - .T. when the error is as expected
*------------------------------------------------------------------------
FUNCTION CheckYamlError(toLog, tcYaml, tnLine, tcText)
	LOCAL loParser, lvValue, llOk
	loParser = CREATEOBJECT("jsYamlParser")
	lvValue = loParser.Parse(tcYaml)
	llOk = loParser.lError .AND. ISNULL(lvValue) .AND. loParser.nErrorLine = tnLine .AND. LOWER(tcText) $ LOWER(loParser.cLastError)
	toLog.Assert(llOk, "Error expected on line " + TRANSFORM(tnLine) + " ( " + tcText + " ): " + loParser.cLastError)
	RETURN llOk
ENDFUNC
