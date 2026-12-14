*========================================================================
*      Class: Not a class but the sample files test of the yaml-fox addon
*    Purpose: Reads every file of test\samples\: a good sample is read ;
*             without error, written back and read again ( the second ;
*             writing is the same text ); a bad_*.yaml sample must fail ;
*             at the line given by its first line "# error line N: ..."
* Attributes: tlBlockchain - .T. when run by the test runner (uses goDebugLog)
*      Usage: DO ("test\test_yamlfox_samples.prg")
*      Notes: Run from the repository root. The samples are UTF-8 files. ;
*             The errors raised on purpose are removed from goApp.oMsg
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
LOCAL lcNL, lnStart, lnI, lnCount, lcFolder, lcFile, lcName, loYaml, loData, lcFirst, lcSecond
LOCAL lnExpected, lcText, loPayment
LOCAL ARRAY laFiles[1]
lcNL = CHR(13) + CHR(10)
lnStart = goApp.oMsg.COUNT
lcFolder = "test\samples\"
loYaml = CREATEOBJECT("YamlApplication")

lnCount = ADIR(laFiles, lcFolder + "*.yaml")
loDebugLog.Assert(lnCount >= 10, "Sample files found: " + TRANSFORM(lnCount))
=ASORT(laFiles, 1)

FOR lnI = 1 TO lnCount
	lcName = LOWER(laFiles[lnI, 1])
	lcFile = lcFolder + lcName
	IF LEFT(lcName, 4) == "bad_"
		* "# error line N: why" on the first line
		lcText = FILETOSTR(lcFile)
		lcFirst = LEFT(lcText, AT(CHR(13), lcText + CHR(13)) - 1)
		lnExpected = VAL(STREXTRACT(lcFirst, "line ", ":"))
		loData = loYaml.LoadFile(FULLPATH(lcFile))
		loDebugLog.Assert(loYaml.lError .AND. loYaml.nErrorLine = lnExpected, ;
			lcName + " fails at line " + TRANSFORM(lnExpected) + " ( " + TRANSFORM(loYaml.nErrorLine) + " ) " + loYaml.cLastError)
	ELSE
		loData = loYaml.LoadFile(FULLPATH(lcFile))
		loDebugLog.Assert(!loYaml.lError .AND. VARTYPE(loData) == "O", lcName + " read without error " + loYaml.cLastError)
		IF !loYaml.lError
			lcFirst = loYaml.Serialize(loData)
			lcSecond = loYaml.Normalize(lcFirst)
			loDebugLog.Assert(!loYaml.lError .AND. lcFirst == lcSecond, lcName + " written, read and written again: same text" + lcNL + lcFirst)
		ENDIF
	ENDIF
ENDFOR

? "--- Values of the samples"
loData = loYaml.LoadFile(FULLPATH(lcFolder + "site_config.yaml"))
IF !loYaml.lError
	loDebugLog.Assert(loData.site.name == "Green shop" .AND. loData.site.port = 8080 .AND. loData.site.secure, "site_config: text, integer, boolean")
	loDebugLog.Assert(loData.site.url == "https://www.example.com/shop", "site_config: URL with ':' and a comment after it")
	loDebugLog.Assert(loData.site.opened == DATE(2026, 12, 12) .AND. loData.site.last_build == DATETIME(2026, 12, 12, 18, 30, 0), "site_config: date and datetime")
	loDebugLog.Assert(loData.site.zip == "0012" .AND. ISNULL(loData.site.maintenance), "site_config: quoted number and null")
	loPayment = loData.payments.ITEM(2)
	loDebugLog.Assert(loData.languages.COUNT = 3 .AND. loPayment.brands.ITEM(1) == "visa", "site_config: flow list and list of mappings")
ENDIF

loData = loYaml.LoadFile(FULLPATH(lcFolder + "invoice.yaml"))
IF !loYaml.lError
	loDebugLog.Assert(loData.invoice.customer.country == "BE" .AND. loData.invoice.lines.COUNT = 2, "invoice: flow mapping and lines")
	loDebugLog.Assert(loData.invoice.note == "Thank you for your order." + lcNL + "Delivery in 3 days." + lcNL, "invoice: | block keeps the line breaks")
	loDebugLog.Assert(loData.invoice.terms == "Payment within 30 days, no discount.", "invoice: >- block folded, no last line break")
	loDebugLog.Assert(ISNULL(loData.invoice.tracking), "invoice: ~ is null")
ENDIF

loData = loYaml.LoadFile(FULLPATH(lcFolder + "strings.yaml"))
IF !loYaml.lError
	loDebugLog.Assert(loData.plain == "Caf" + CHR(233) + " cr" + CHR(232) + "me", "strings: UTF-8 accents read as Windows-1252")
	loDebugLog.Assert(loData.single_quoted == "it's a test" .AND. loData.yes_text == "yes" .AND. loData.number_text == "12", "strings: single quotes, quoted yes and number")
	loDebugLog.Assert(loData.double_quoted == "tab" + CHR(9) + "here, new" + CHR(10) + 'line, quote " and backslash \', "strings: escapes")
	loDebugLog.Assert(loData.unicode == CHR(233) + "t" + CHR(233) .AND. loData.hash == "not # a comment", "strings: \u escape and # in quotes")
ENDIF

loData = loYaml.LoadFile(FULLPATH(lcFolder + "json_as_yaml.yaml"))
IF !loYaml.lError
	loDebugLog.Assert(loData.inputs.out = 3 .AND. loData.tags.COUNT = 2 .AND. loData.active .AND. ISNULL(loData.parent_id), "json_as_yaml: JSON read as YAML flow")
ENDIF

*========================================================================
* Errors raised on purpose: out of goApp.oMsg
FOR lnI = goApp.oMsg.COUNT TO lnStart + 1 STEP -1
	goApp.oMsg.REMOVE(lnI)
ENDFOR

IF !tlBlockChain
	loDebugLog.SUMMARY()
ENDIF
RETURN
