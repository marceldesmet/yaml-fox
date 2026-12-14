*========================================================================
*      Class: Not a class but the writer test of the yaml-fox addon
*    Purpose: Checks jsYamlStringify: scalars and quotes, nested mappings ;
*             and sequences, | blocks, json-fox arrays and the round trip ;
*             read -> write -> read with the key order kept
* Attributes: tlBlockchain - .T. when run by the test runner (uses goDebugLog)
*      Usage: DO ("test\test_yamlfox_stringify.prg")
*      Notes: Run from the repository root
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
LOCAL lcNL, lnStart, loWriter, loParser, loData, lcYaml, lcOut, loList, loArray, loYaml, loBack
lcNL = CHR(13) + CHR(10)
lnStart = goApp.oMsg.COUNT

? "--- Scalars"
loWriter = CREATEOBJECT("jsYamlStringify")
loDebugLog.Assert(loWriter.FormatScalar("Fox") == "Fox", "plain text without quotes")
loDebugLog.Assert(loWriter.FormatScalar("12") == '"12"', "text that looks like a number is quoted")
loDebugLog.Assert(loWriter.FormatScalar("yes") == '"yes"', "yes is quoted ( YAML 1.1 readers )")
loDebugLog.Assert(loWriter.FormatScalar("a: b") == '"a: b"', "': ' is quoted")
loDebugLog.Assert(loWriter.FormatScalar("") == '""', "empty text is quoted")
loDebugLog.Assert(loWriter.FormatScalar("- x") == '"- x"', "leading '- ' is quoted")
loDebugLog.Assert(loWriter.FormatScalar('say "hi"' + CHR(9)) == '"say \"hi\"\t"', "escapes in double quotes")
loDebugLog.Assert(loWriter.FormatScalar(12) == "12" .AND. loWriter.FormatScalar(-1.25) == "-1.25", "numbers")
loDebugLog.Assert(loWriter.FormatScalar(.T.) == "true" .AND. loWriter.FormatScalar(.NULL.) == "null", "true and null")
loDebugLog.Assert(loWriter.FormatScalar(DATE(2026, 12, 12)) == "2026-12-12", "date")
loDebugLog.Assert(loWriter.FormatScalar(DATETIME(2026, 12, 12, 10, 30, 0)) == "2026-12-12T10:30:00", "datetime")
loDebugLog.Assert(loWriter.FormatScalar({}) == "null", "empty date is null")

? "--- Objects, Collections and blocks"
loData = CREATEOBJECT("Empty")
ADDPROPERTY(loData, "name", "Fox")
loList = CREATEOBJECT("Collection")
loList.ADD("a")
loList.ADD(CREATEOBJECT("Empty"))
ADDPROPERTY(loList.ITEM(2), "sku", "B2")
ADDPROPERTY(loList.ITEM(2), "qty", 1)
ADDPROPERTY(loData, "items", loList)
ADDPROPERTY(loData, "text", "line 1" + lcNL + "line 2" + lcNL)
ADDPROPERTY(loData, "none", CREATEOBJECT("Collection"))
lcOut = loWriter.Stringify(loData)
lcYaml = "items:" + lcNL + ;
	"  - a" + lcNL + ;
	"  - qty: 1" + lcNL + ;
	"    sku: B2" + lcNL + ;
	"name: Fox" + lcNL + ;
	"none: []" + lcNL + ;
	"text: |" + lcNL + ;
	"  line 1" + lcNL + ;
	"  line 2" + lcNL
loDebugLog.Assert(lcOut == lcYaml, "Object written in AMEMBERS order with a | block:" + lcNL + lcOut)

? "--- Base class array ( jsArray, parent of the json-fox jsParseArray )"
loArray = CREATEOBJECT("jsArray")
loArray.PUSH("x")
loArray.PUSH("z")  && not "y": a YAML 1.1 boolean, written quoted
lcOut = loWriter.Stringify(loArray)
loDebugLog.Assert(lcOut == "- x" + lcNL + "- z" + lcNL, "jsArray written as a sequence: " + lcOut)

? "--- Round trip with the key order kept"
lcYaml = "process: invoice_status_update" + lcNL + ;
	"version: 1" + lcNL + ;
	"inputs:" + lcNL + ;
	"  invno: {type: string, required: true}" + lcNL + ;
	"steps:" + lcNL + ;
	"  - id: load" + lcNL + ;
	"    action: invoice_load" + lcNL + ;
	"    with:" + lcNL + ;
	"      invno: $invno" + lcNL + ;
	"  - id: log" + lcNL + ;
	'    when: update == "Sended"' + lcNL + ;
	"    action: log" + lcNL + ;
	"note: |-" + lcNL + ;
	"  two" + lcNL + ;
	"  lines" + lcNL
loYaml = CREATEOBJECT("YamlApplication")
lcOut = loYaml.Normalize(lcYaml)
loDebugLog.Assert(!loYaml.lError, "Normalize without error " + loYaml.cLastError)
* Expected: same text, the flow mapping written as a block
lcYaml = "process: invoice_status_update" + lcNL + ;
	"version: 1" + lcNL + ;
	"inputs:" + lcNL + ;
	"  invno:" + lcNL + ;
	"    type: string" + lcNL + ;
	"    required: true" + lcNL + ;
	"steps:" + lcNL + ;
	"  - id: load" + lcNL + ;
	"    action: invoice_load" + lcNL + ;
	"    with:" + lcNL + ;
	"      invno: $invno" + lcNL + ;
	"  - id: log" + lcNL + ;
	"    when: " + [update == "Sended"] + lcNL + ;
	"    action: log" + lcNL + ;
	"note: |-" + lcNL + ;
	"  two" + lcNL + ;
	"  lines" + lcNL
loDebugLog.Assert(lcOut == lcYaml, "Round trip keeps the key order:" + lcNL + lcOut)
loBack = loYaml.Deserialize(lcOut)
loDebugLog.Assert(!loYaml.lError .AND. GETPEM(loBack.steps.ITEM(2), "when") == [update == "Sended"] .AND. loBack.note == "two" + lcNL + "lines", ;
	"The written text is read back with the same values")

? "--- No code errors"
loDebugLog.Assert(goApp.oMsg.COUNT = lnStart, "No error added to goApp.oMsg [" + TRANSFORM(goApp.oMsg.COUNT - lnStart) + " new]")

*========================================================================
IF !tlBlockChain
	loDebugLog.SUMMARY()
ENDIF
RETURN
