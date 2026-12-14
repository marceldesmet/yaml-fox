#INCLUDE js_package.h

* Used to save, set, and restore SELECT commands
DEFINE CLASS jsSelect AS jsCustom

	PROTECTED nselect

	PROTECTED PROCEDURE INIT(tcAlias)
		THIS.nselect = SELECT(0)
		IF USED(tcAlias)
			SELECT (tcAlias)
		ELSE
			RETURN .F.
		ENDIF
	ENDPROC

	PROTECTED PROCEDURE DESTROY
		SELECT (THIS.nselect)
		DODEFAULT()
	ENDPROC

ENDDEFINE

* Used to save, set, and restore SET commands.  Optional parameters:   uArgument1 [, uArgument2] [, lNoRestore]
DEFINE CLASS jsenv AS jscustom


	* The SET command name.
	PROTECTED csetcommand
	csetcommand = ""
	* The original setting of the SET command as SET(<command>).
	PROTECTED uoldvalue
	uoldvalue = .NULL.
	* The original setting of the SET command as SET(<command>,1).
	PROTECTED uoldvalue1
	uoldvalue1 = .NULL.
	* The original setting of the SET command as SET(<command>,2).
	PROTECTED uoldvalue2
	uoldvalue2 = .NULL.
	Name = "jsenv"

	* Specifies if the original SET values are restored when the object is released.
	PROTECTED lnorestore
	PROTECTED lerror
	HIDDEN picture
	HIDDEN height
	HIDDEN showwhatsthis
	HIDDEN whatsthishelpid
	HIDDEN width


	* Returns the SET command name.
	PROCEDURE getsetcommand
		RETURN this.cSetCommand
	ENDPROC


	* Restores the original SET settings.
	PROCEDURE restore
		LOCAL llResult,lcOldValue,lcOldValue1,lcOldValue2

		WITH THIS 

			llResult=.T.
			lcOldValue =.Get(0)
			lcOldValue1=.Get(-1)
			lcOldValue2=.Get(-2)

			IF (NOT lcOldValue1==SET(.cSetCommand,1) AND ;
				NOT .Set(lcOldValue,lcOldValue1)) OR ;
				(NOT lcOldValue2==SET(.cSetCommand,2) AND ;
				NOT .Set(lcOldValue,lcOldValue2))
				llResult=.F.
			ENDIF

			IF NOT lcOldValue==SET(.cSetCommand) AND ;
				NOT .Set(lcOldValue)
				llResult=.F.
			ENDIF

		ENDWITH 

		RETURN llResult
	ENDPROC


	* uArgument1 [, uArgument2] [, lNoRestore]
	PROCEDURE set
		LPARAMETERS tuArgument1, tuArgument2, tlDisableRestore

		LOCAL lnParameters,;
			lcSetCommand,;
			lcType1,;
			lcType2,;
			lcClauses


		WITH THIS 

			lnParameters=PCOUNT()

			.lError=.F.
			.cLastError = ""

			IF lnParameters=0
				.lError = .T.
				.cLastError = "Set: no SET argument"
				RETURN .F.
			ENDIF

			lcType1=VARTYPE(tuArgument1)
			lcType2=VARTYPE(tuArgument2)

			lcSetCommand=.cSetCommand

			IF ! INLIST(lcSetCommand,"EXCL","CPDI","EXAC","CONS","NEAR","SAFE","DELE")
				** Bug SET('EXAC',2) -> OFF 
				IF NOT ISNULL(tuArgument2) AND NOT lcType2==T_LOGICAL OR tuArgument2
					IF lcType2==T_CHARACTER
						lcClauses=' TO ['+tuArgument2+']'
					ELSE
						lcClauses=' TO '+ALLTRIM(STR(tuArgument2,9))
					ENDIF
					SET &lcSetCommand &lcClauses
				ENDIF
			ENDIF 

			IF NOT ISNULL(tuArgument1) AND NOT lcType1==T_LOGICAL OR tuArgument1
				IF lcType1==T_CHARACTER
					lcClauses=tuArgument1
					IF lcSetCommand=='CLASS' OR lcSetCommand=='COLL' OR ;
						lcSetCommand=='DATAB' OR lcSetCommand=='DATAS'OR ;
						lcSetCommand=='DEFA' OR ;
						lcSetCommand=='DEVI' OR lcSetCommand=='DISP' OR ;
						lcSetCommand=='FILT' OR lcSetCommand=='FORM' OR ;
						lcSetCommand=='INDE' OR lcSetCommand=='KEY' OR ;
						lcSetCommand=='KEYC' OR lcSetCommand=='LIBR' OR ;
						lcSetCommand=='MACK' OR lcSetCommand=='MARK' OR ;
						lcSetCommand=='MESS' OR lcSetCommand=='NOCP' OR ;
						lcSetCommand=='ORDE' OR lcSetCommand=='PATH' OR ;
						lcSetCommand=='PDSE' OR lcSetCommand=='POIN' OR ;
						lcSetCommand=='PROC' OR lcSetCommand=='RELA' OR ;
						lcSetCommand=='SEPA' OR lcSetCommand=='SKIP' OR ;
						lcSetCommand=='TOPI' OR lcSetCommand=='TYPE' OR ;
						lcSetCommand=='UDFP' OR lcSetCommand=='XCMD'
						lcClauses=' TO '+lcClauses
					ENDIF
				ELSE
					lcClauses=' TO '+ALLTRIM(STR(tuArgument1,9))
				ENDIF
				SET &lcSetCommand &lcClauses
			ENDIF

			IF .lError OR (tlDisableRestore AND NOT .DisableRestore())
				RETURN .F.
			ENDIF

		ENDWITH 
	ENDPROC


	* No parameter returns the current SET() value.  1 returns the current SET(,1) value.  2 returns the current SET(,2) value.  0 returns the original SET() value.  -1 returns the original SET(,1) value.  -2 returns the original SET(,2) value.
	PROCEDURE get
		LPARAMETERS tnArgument
		LOCAL lcValue

		WITH THIS 

			llAdjust=.F.

			DO CASE
				CASE VARTYPE(tnArgument)#T_NUMERIC
					lcValue=.CheckValue(SET(.cSetCommand))
				CASE tnArgument=0
					lcValue=.uOldValue
					llAdjust=.T.
				CASE tnArgument=1
					lcValue=SET(.cSetCommand,1)
				CASE tnArgument=2
					lcValue=SET(.cSetCommand,2)
				CASE tnArgument=-1
					lcValue=.uOldValue1
				CASE tnArgument=-2
					lcValue=.uOldValue2
				OTHERWISE
					RETURN .NULL.
			ENDCASE

		ENDWITH 

		RETURN lcValue
	ENDPROC


	* Disables the automatic restore of settings when in object release mode.
	PROCEDURE disablerestore
		this.lNoRestore=.T.
	ENDPROC


	* Returns the proper SET(<command>) value baesd on the SET command name.
	PROTECTED PROCEDURE checkvalue
		LPARAMETERS tcValue

		IF VARTYPE(tcValue)#T_CHARACTER
		  RETURN tcValue
		ENDIF
		IF THIS.cSetCommand=='DEFA'
		  RETURN tcValue+SYS(2003)
		ENDIF
		RETURN tcValue
	ENDPROC


	PROCEDURE Destroy
		IF NOT this.lNoRestore
		  RETURN this.Restore()
		ENDIF
	ENDPROC


	PROCEDURE Init
		LPARAMETERS tcSetCommand, tuArgument1, tuArgument2, tlDisableRestore

		LOCAL lnParameters

		WITH THIS 

			lnParameters=PCOUNT()

			.lError=.F.
			.cLastError = ""

			IF lnParameters=0 OR EMPTY(tcSetCommand) OR ISNULL(tcSetCommand) OR ;
				VARTYPE(tcSetCommand)# T_CHARACTER
				.lError = .T.
				.cLastError = "Init: SET command expected, got " + TRANSFORM(tcSetCommand)
				RETURN .F.
			ENDIF

			IF LEFT(UPPER(ALLTRIM(tcSetCommand)),4)#"DATA"
				tcSetCommand = UPPER(ALLTRIM(LEFT(tcSetCommand,4)))
			ELSE
				tcSetCommand = UPPER(ALLTRIM(LEFT(tcSetCommand,5)))
			ENDIF
			.cSetCommand = tcSetCommand
			.uOldValue   =.CheckValue(SET(tcSetCommand))

			IF .lError
				RETURN .F.
			ENDIF

			.uOldValue1=SET(tcSetCommand,1)
			.uOldValue2=SET(tcSetCommand,2)

			IF lnParameters>=2 AND ;
				NOT .Set(tuArgument1,tuArgument2,tlDisableRestore)
				RETURN .F.
			ENDIF

		ENDWITH 
	ENDPROC

ENDDEFINE
