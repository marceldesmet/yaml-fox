#INCLUDE js_package.h

*========================================================================
*      Class: jsApplication
*    Purpose: Encapsulates application-level context and helpers. Provides
*             a simple place to put app-level factory, configuration and
*             utility methods used across the MVC stack.
* Attributes: cFactory - string: factory class used to create application models/objects
*             cProcessActions - string: action provider classes of the addon ;
*                               for its YAML processes ( comma list )
*             cProcessHost    - string: host of the runs ( desk, web, observer )
*             cProcessPath    - string: folder of the YAML processes ;
*                               ( cAppStartPath + "processes\" when empty )
*             oProcessEngine  - jsProcessEngine, created on first use
*      Usage: loApp = CREATEOBJECT('jsApplication') .or. as OLE server
*             loResult = oMain.RunProcess("pyimages_resize", '{"file":"a.png"}')
*      Notes: Lightweight container; not a full DI container. The process ;
*             methods need the process libraries: AppDependencies ;
*             lProcesses = .T. ( jsDependencies.GetLibraries adds them )
*========================================================================
DEFINE CLASS jsApplication AS jscustom   

	cModels = ""
	cView = ""
	cController = ""
	cMetaModels = ""
	cConfig = ""
	cappstartpath = ""
	oConfig = .NULL. 
	cProcessActions = ""
	cProcessHost = "desk"
	cProcessPath = ""
	oProcessEngine = .NULL.

		
	*------------------------------------------------------------------------
	*  Function: Store the application folder and set up the application
	*    Params: tcAppStart - folder of the addon (optional). When empty, ;
	*                         as for an OLE client, jsLoadApplication finds it
	*   Returns: Logical - result of the base Init
	*------------------------------------------------------------------------
	FUNCTION INIT(tcAppStart)
		LOCAL loLoad
		IF VARTYPE(tcAppStart)="C" .AND. !EMPTY(tcAppStart)
			THIS.cAppStartPath = tcAppStart
		ELSE
			* VFP cannot read a property on a function result: use a variable
			loLoad = CREATEOBJECT("jsLoadApplication")
			THIS.cAppStartPath = loLoad.cAppStartPath
		ENDIF
		THIS.SetupApplication()
		RETURN DODEFAULT()
	ENDFUNC

	FUNCTION SetupApplication
		IF !EMPTY(THIS.cConfig)
			THIS.oConfig = CREATEOBJECT(THIS.cConfig,THIS)
		ENDIF
		THIS._InitializeMVC()
		THIS._SetupEnv()
	ENDFUNC 
	
	*------------------------------------------------------------------------
	*  Function: Initialize MVC components
	*    Params: None
	*    Assume: Called during application bootstrap to prepare MVC objects
	*   Returns: None
	*     Usage: THIS.Initialize_MVC()
	*      Note: Releases previous MVC objects and creates public references for the session
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _InitializeMVC()

		PUBLIC oMetaModels, oModels, oView, oController
		IF !EMPTY(THIS.cModels)
			oModels = CREATEOBJECT(THIS.cModels)
		ENDIF
		IF !EMPTY(THIS.cView)
			oView = CREATEOBJECT(THIS.cView)
		ENDIF
		IF !EMPTY(THIS.cController)
			oController = CREATEOBJECT(THIS.cController)
		ENDIF
		IF !EMPTY(THIS.cMetaModels)
			oMetaModels = CREATEOBJECT(THIS.cMetaModels)
		ENDIF

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Engine of the YAML processes of the addon
	*    Params: None
	*   Returns: Object - jsProcessEngine, .NULL. when the process ;
	*            libraries are not loaded ( cLastError )
	*     Usage: loEngine = oMain.ProcessEngine()
	*      Note: Host cProcessHost, YAML files in cProcessPath, actions of ;
	*            cProcessActions added to the built-in ones
	*------------------------------------------------------------------------
	FUNCTION ProcessEngine()
		IF VARTYPE(THIS.oProcessEngine) = "O"
			RETURN THIS.oProcessEngine
		ENDIF
		IF !("JSTOOLS_PROCESS_RUNNER" $ UPPER(SET("PROCEDURE")))
			THIS.cLastError = "ProcessEngine: the process libraries are not loaded ( AppDependencies lProcesses = .T. )"
			RETURN .NULL.
		ENDIF
		THIS.oProcessEngine = CREATEOBJECT("jsProcessEngine", THIS.cProcessHost)
		THIS.oProcessEngine.cDefinitionsPath = IIF(EMPTY(THIS.cProcessPath), ADDBS(THIS.cAppStartPath) + "processes\", ADDBS(THIS.cProcessPath))
		IF !EMPTY(THIS.cProcessActions)
			THIS.oProcessEngine.AddActions(THIS.cProcessActions)
		ENDIF
		RETURN THIS.oProcessEngine
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Run an active YAML process and the processes its ;
	*            timeline starts without delay ( jsProcessLinearRunner )
	*    Params: tcCode   - process code
	*            tvInputs - inputs: Empty object or JSON text
	*   Returns: Object - result: ok, status, runid, message, steps, runs, ;
	*            chain...; .NULL. without the process libraries
	*     Usage: loResult = oMain.RunProcess("pyimages_resize", '{"file":"a.png"}')
	*------------------------------------------------------------------------
	FUNCTION RunProcess(tcCode, tvInputs)
		LOCAL loEngine, loRunner
		loEngine = THIS.ProcessEngine()
		IF ISNULL(loEngine)
			RETURN .NULL.
		ENDIF
		loRunner = CREATEOBJECT("jsProcessLinearRunner", loEngine)
		RETURN loRunner.Run(tcCode, tvInputs, THIS.CLASS)
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Compile the YAML file of a process ( stored as a draft )
	*    Params: tcCode - process code: file cProcessPath + code + .yaml
	*   Returns: Object - result: ok, code, version, status, message; ;
	*            .NULL. without the process libraries
	*     Usage: loResult = oMain.CompileProcess("pyimages_resize")
	*------------------------------------------------------------------------
	FUNCTION CompileProcess(tcCode)
		LOCAL loEngine
		loEngine = THIS.ProcessEngine()
		IF ISNULL(loEngine)
			RETURN .NULL.
		ENDIF
		RETURN loEngine.CompileFile(tcCode, THIS.CLASS)
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Activate a compiled draft ( the only version that runs )
	*    Params: tcCode    - process code
	*            tnVersion - version of the draft
	*   Returns: Object - result: ok, code, version, status, message; ;
	*            .NULL. without the process libraries
	*     Usage: loResult = oMain.ActivateProcess("pyimages_resize", 1)
	*------------------------------------------------------------------------
	FUNCTION ActivateProcess(tcCode, tnVersion)
		LOCAL loEngine
		loEngine = THIS.ProcessEngine()
		IF ISNULL(loEngine)
			RETURN .NULL.
		ENDIF
		RETURN loEngine.Activate(tcCode, tnVersion, THIS.CLASS)
	ENDFUNC

	FUNCTION Destroy()
		THIS.oProcessEngine = .NULL.
		RELEASE oMetaModels,oModels,oView,oController
	ENDFUNC 
	
	
    PROTECTED function _SetupEnv()

        * Save Environment we'll overwrite
        THIS.ADDOBJECT("oTalk","jsEnv","TALK","OFF")
        THIS.ADDOBJECT("oNotify","jsEnv","NOTIFY","OFF")
        THIS.ADDOBJECT("oExclusive","jsEnv","EXCLUSIVE","OFF")
        THIS.ADDOBJECT("oReprocess","jsEnv","REPROCESS",2)
        THIS.ADDOBJECT("oDeleted","jsEnv","DELETED","ON")
        THIS.ADDOBJECT("oSafety","jsEnv","SAFETY","OFF")
        THIS.ADDOBJECT("oExact","jsEnv","EXACT","OFF")
        THIS.ADDOBJECT("oCPDialog","jsEnv","CPDIALOG","OFF")
        
    endfunc 

ENDDEFINE

*========================================================================
*      Class: jsModels
*    Purpose: Models of the application: one model (table or view) per ;
*             alias, created once by a model factory then remembered. ;
*             Replaces goApp.oBizobj of the previous version
* Attributes: Items           - the models, keyed by alias in lower case
*             oFactories      - Collection: the model factories ;
*                               (jsModelFactory subclasses, as ;
*                               MetadataModelDatabase), keyed by class ;
*                               name in lower case
*             cDefaultFactory - factory used when GetModel names none ;
*                               (empty: the first one added)
*      Usage: Base class of the AppModels class of each addon main prg, ;
*             which adds its factories in Setup():
*             oModels = CREATEOBJECT("AppModels")
*             loModel = goApp.oModels.GetModel("Mails")
*             loModel = goApp.oModels.GetModel("Pages", "MetadataModelDatabase")
*             goApp.oModels.AddModel("cMails", loModel)
*      Notes: InitGlobalApplicationObject publishes oModels as goApp.oModels
*========================================================================
DEFINE CLASS jsModels AS jsCollection

	cName = "jsModels"
	oFactories = .NULL.
	cDefaultFactory = ""

	FUNCTION Init()
		THIS.oFactories = CREATEOBJECT("Collection")
		THIS.Setup()
		RETURN DODEFAULT()
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Add the model factories of the application
	*    Params: None
	*     Usage: Overridden in AppModels: THIS.AddFactory("MetadataModelDatabase")
	*------------------------------------------------------------------------
	PROTECTED FUNCTION Setup()
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Get the model of an alias, created once then remembered
	*    Params: tcAlias   - alias of the table or view (ex: "Mails")
	*            tcFactory - factory key (optional, see GetFactory). ;
	*                        Only used the first time
	*   Returns: Object - the model, .NULL. when it cannot be created
	*     Usage: loModel = goApp.oModels.GetModel("Mails","WebstoreModelDatabase")
	*------------------------------------------------------------------------
	FUNCTION GetModel(tcAlias, tcFactory) AS Object

		LOCAL loFactory, loModel

		IF VARTYPE(tcAlias) <> "C" .OR. EMPTY(tcAlias)
			RETURN .NULL.
		ENDIF
		IF THIS.HasModel(tcAlias)
			RETURN THIS.ITEM(LOWER(ALLTRIM(tcAlias)))
		ENDIF
		loFactory = THIS.GetFactory(tcFactory)
		IF VARTYPE(loFactory) <> "O"
			THIS.cLastError = "GetModel: no factory for " + tcAlias
			RETURN .NULL.
		ENDIF
		loModel = loFactory.CreateModel(ALLTRIM(tcAlias))
		IF VARTYPE(loModel) <> "O"
			THIS.cLastError = "GetModel: cannot create the model " + tcAlias
			RETURN .NULL.
		ENDIF
		THIS.AddModel(tcAlias, loModel)

		RETURN loModel

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Remember (or replace) the model of an alias
	*    Params: tcAlias - alias of the table or view
	*            toModel - model object
	*   Returns: Logical - .T. when remembered
	*     Usage: goApp.oModels.AddModel("cMails", loModel)
	*------------------------------------------------------------------------
	FUNCTION AddModel(tcAlias, toModel) AS Logical
		IF VARTYPE(tcAlias) <> "C" .OR. EMPTY(tcAlias) .OR. VARTYPE(toModel) <> "O"
			RETURN .F.
		ENDIF
		THIS.RemoveModel(tcAlias)
		THIS.ADD(toModel, LOWER(ALLTRIM(tcAlias)))
		RETURN .T.
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Is a model remembered for this alias
	*------------------------------------------------------------------------
	FUNCTION HasModel(tcAlias) AS Logical
		RETURN VARTYPE(tcAlias) = "C" .AND. !EMPTY(tcAlias) .AND. ;
			THIS.GETKEY(LOWER(ALLTRIM(tcAlias))) > 0
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Forget the model of an alias
	*   Returns: Logical - .T. when it was remembered
	*------------------------------------------------------------------------
	FUNCTION RemoveModel(tcAlias) AS Logical
		IF !THIS.HasModel(tcAlias)
			RETURN .F.
		ENDIF
		THIS.REMOVE(LOWER(ALLTRIM(tcAlias)))
		RETURN .T.
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Add a model factory
	*    Params: tvFactory - class name of a jsModelFactory subclass, ;
	*                        or the factory object itself
	*            tcKey     - key (optional, default its class in lower case)
	*   Returns: Object - the factory, .NULL. on error
	*     Usage: THIS.AddFactory("MetadataModelDatabase") in AppModels.Setup
	*      Note: Adding a key twice returns the factory already there
	*------------------------------------------------------------------------
	FUNCTION AddFactory(tvFactory, tcKey) AS Object

		LOCAL loFactory, lcKey, loException, lcError

		DO CASE
			CASE VARTYPE(tvFactory) = "O"
				loFactory = tvFactory
			CASE VARTYPE(tvFactory) = "C" .AND. !EMPTY(tvFactory)
				loFactory = .NULL.
			OTHERWISE
				THIS.cLastError = "AddFactory: class or object expected"
				RETURN .NULL.
		ENDCASE
		lcKey = LOWER(ALLTRIM(IIF(VARTYPE(tcKey) = "C" .AND. !EMPTY(tcKey), tcKey, ;
			IIF(VARTYPE(loFactory) = "O", loFactory.CLASS, tvFactory))))
		IF THIS.oFactories.GETKEY(lcKey) > 0
			RETURN THIS.oFactories.ITEM(lcKey)
		ENDIF
		IF VARTYPE(loFactory) <> "O"
			lcError = ""
			TRY
				loFactory = CREATEOBJECT(ALLTRIM(tvFactory))
			CATCH TO loException
				loFactory = .NULL.
				lcError = loException.MESSAGE
			ENDTRY
			IF VARTYPE(loFactory) <> "O"
				THIS.lError = .T.
				THIS.cLastError = "AddFactory: cannot create " + tvFactory + IIF(EMPTY(lcError), "", " : " + lcError)
				RETURN .NULL.
			ENDIF
		ENDIF
		THIS.oFactories.ADD(loFactory, lcKey)

		RETURN loFactory

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Get a model factory
	*    Params: tcFactory - factory key (optional: cDefaultFactory, ;
	*                        else the first one)
	*   Returns: Object - the factory, .NULL. when not found
	*------------------------------------------------------------------------
	FUNCTION GetFactory(tcFactory) AS Object

		LOCAL lcKey
		IF THIS.oFactories.COUNT = 0
			RETURN .NULL.
		ENDIF
		lcKey = LOWER(ALLTRIM(IIF(VARTYPE(tcFactory) = "C" .AND. !EMPTY(tcFactory), ;
			tcFactory, THIS.cDefaultFactory)))
		IF EMPTY(lcKey)
			RETURN THIS.oFactories.ITEM(1)
		ENDIF
		RETURN IIF(THIS.oFactories.GETKEY(lcKey) > 0, THIS.oFactories.ITEM(lcKey), .NULL.)

	ENDFUNC

	FUNCTION Destroy()
		THIS.REMOVE(-1)
		IF VARTYPE(THIS.oFactories) = "O"
			THIS.oFactories.REMOVE(-1)
		ENDIF
		THIS.oFactories = .NULL.
	ENDFUNC

ENDDEFINE

*========================================================================
*      Class: jsLogtoFile
*    Purpose: Fast log message for expected error conditions
* Attributes: cLogFile - log file used by WriteLine
*      Usage: loLog = CREATEOBJECT("jsLogtoFile")
*             loLog.WriteLine("message") .or. loLog.Logm("message", "other.log")
*========================================================================
DEFINE CLASS jsLogtoFile AS jscustom
	cLogFile = "Errors_anomaly_expected.log"

	FUNCTION Logm(tcMessage, tcLogFile)	
		STRTOFILE(TRANSFORM(DATETIME()) + " " + tcMessage + CRLF, tcLogFile, 1)
	ENDFUNC
	
	FUNCTION WriteLine(tcMessage)
		STRTOFILE(TRANSFORM(DATETIME()) + " " + tcMessage + CRLF,THIS.cLogFile,1)
	ENDFUNC

ENDDEFINE

*========================================================================
*      Class: jsLoadApplication
*    Purpose: Finds where the application runs: the VFP working directory ;
*             and the folder of the prg or exe that started it
* Attributes: cDevRunPath   - VFP working directory (FULLPATH(""))
*             cAppStartPath - folder of the prg or exe, uppercase with final backslash
*             cTestDirectory - subfolder of the tests, removed by AddonPath
*             cFormDirectory - subfolder of the forms, removed by AddonPath
*      Usage: loLoad = CREATEOBJECT("jsLoadApplication" [, tcTestDirectory, tcFormDirectory])
*      Notes: Handles VFP development, standalone EXE, EXE server and DLL server. ;
*             goApp.cTestAppStartPath, when set, replaces the start folder: ;
*             a global test (TestwebmoveApplication.RunTests) loads the ;
*             addon whose tests run, not the addon that started the suite
*========================================================================
DEFINE CLASS jsLoadApplication AS CUSTOM

	cAppStartPath = ""					&& Where the prg or exe starts
	cDevRunPath = ""					&& VFP working directory in dev mode
	cTestDirectory = "test\"			&& Subfolder of the tests
	cFormDirectory = "classes\desk\"	&& Subfolder of the forms

	*------------------------------------------------------------------------
	*  Function: Store the working directory and the application directory
	*    Params: tcTestDirectory - subfolder of the tests (optional, default cTestDirectory)
	*            tcFormDirectory - subfolder of the forms (optional, default cFormDirectory)
	*   Returns: Logical - result of the base Init
	*------------------------------------------------------------------------
	FUNCTION INIT(tcTestDirectory, tcFormDirectory)
		IF VARTYPE(tcTestDirectory)="C" .AND. !EMPTY(tcTestDirectory)
			THIS.cTestDirectory = tcTestDirectory
		ENDIF
		IF VARTYPE(tcFormDirectory)="C" .AND. !EMPTY(tcFormDirectory)
			THIS.cFormDirectory = tcFormDirectory
		ENDIF
		THIS.cDevRunPath = FULLPATH("")
		IF TYPE("goApp.cTestAppStartPath") = "C" .AND. !EMPTY(goApp.cTestAppStartPath)
			* Global test: SYS(16, 0) is the suite, not the addon whose tests run
			THIS.cAppStartPath = ADDBS(UPPER(FULLPATH(goApp.cTestAppStartPath)))
		ELSE
			THIS.cAppStartPath = THIS.AddonPath( THIS.GetAppDirectory())
		ENDIF
		RETURN DODEFAULT()
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Return the addon folder from the folder that started the program
	*    Params: tcPath - folder of the prg, form or exe that started the program
	*   Returns: String - addon folder, uppercase with final backslash
	*     Usage: THIS.cAppStartPath = THIS.AddonPath(THIS.GetAppDirectory())
	*      Note: Started from a test (cTestDirectory) or from the form ;
	*            (cFormDirectory), the subfolder is removed. Otherwise the ;
	*            folder is returned as is
	*------------------------------------------------------------------------
	FUNCTION AddonPath(tcPath) AS STRING

		LOCAL lcPath, lcSubDir, lnI
		LOCAL ARRAY laSubDirs[2]

		lcPath = ADDBS(UPPER(IIF(VARTYPE(tcPath)="C", tcPath, "")))

		laSubDirs[1] = UPPER(ADDBS(THIS.cTestDirectory))
		laSubDirs[2] = UPPER(ADDBS(THIS.cFormDirectory))

		FOR lnI = 1 TO ALEN(laSubDirs)
			lcSubDir = laSubDirs[lnI]
			* Backslash before the subfolder so a folder named MYTEST does not match TEST
			IF RIGHT(lcPath, LEN(lcSubDir) + 1) == "\" + lcSubDir
				RETURN LEFT(lcPath, LEN(lcPath) - LEN(lcSubDir))
			ENDIF
		ENDFOR

		RETURN lcPath

	ENDFUNC
	*------------------------------------------------------------------------
	*  Function: Return the file name from a SYS(16) or PROGRAM() result
	*    Params: tcProgram - string: SYS(16) result, either a file name or ;
	*                        "PROCEDURE <object.method> <file name>"
	*   Returns: String - the file name only
	*     Usage: lcFile = THIS.ProgramFile(SYS(16, 0))
	*      Note: Started from a form, SYS(16) returns for example ;
	*            PROCEDURE DOCMAKER.INIT C:\...\CLASSES\DESK\TEMPLATE.SCT ;
	*            The object.method part has no space, the file name may have some
	*------------------------------------------------------------------------
	PROTECTED FUNCTION ProgramFile(tcProgram) AS STRING

		LOCAL lcProgram
		lcProgram = ALLTRIM(IIF(VARTYPE(tcProgram)="C", tcProgram, ""))

		IF UPPER(LEFT(lcProgram, 10)) == "PROCEDURE " .AND. OCCURS(" ", lcProgram) >= 2
			* Keep what follows the second space: the file name
			lcProgram = SUBSTR(lcProgram, AT(" ", lcProgram, 2) + 1)
		ENDIF

		RETURN lcProgram

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: GetAppDirectory
	*    Params: None
	*    Assume: The application is running in a VFP context (SYS and Application object present)
	*   Returns: string - Uppercase path to the application directory, with trailing backslash
	*     Usage: lcAppDir = THIS.GetAppDirectory()
	*      Note: Handles different start modes: VFD, EXE server, development EXE
	*------------------------------------------------------------------------
	PROTECTED FUNCTION GetAppDirectory

		LOCAL lcProgram, ;
		lcPath, ;
		lcFilename, ;
		lnBytes

		lcProgram = THIS.ProgramFile(SYS(16, 0))
		DO CASE

				* In-process DLL server or Active Document.

			CASE ATC('.VFD',UPPER(lcProgram)) > 0 OR APPLICATION.STARTMODE = 3
				lcPath = HOME()

				* Out-of-process EXE server.

			CASE APPLICATION.STARTMODE = 2
				DECLARE INTEGER GetModuleFileName ;
				IN Win32API ;
				INTEGER hInst,;
				STRING @lpszFileName,;
				INTEGER @cbFileName
				lcFilename = SPACE(256)
				lnBytes    = 255
				GetModuleFileName(0, @lcFilename, @lnBytes)
				lnBytes    = AT(CHR(0), lcFilename)
				lcFilename = IIF(lnBytes > 1, SUBSTR(lcFilename, 1, lnBytes - 1), '')
				lcPath     = JUSTPATH(lcFilename)

				* Standalone EXE or VFP development.

			OTHERWISE

				lcPath = JUSTPATH(lcProgram)

		ENDCASE

		RETURN ADDBS(UPPER(lcPath))

	ENDFUNC

ENDDEFINE

*========================================================================
*      Class: jsDependencies
*    Purpose: Loads the libraries of the application and copies the ;
*             application with its libraries to the GitHub publication folder
* Attributes: cAppName      - application name: <cAppName>_application.prg, ;
*                             <cAppName>_main.prg, GitHub folder name
*             cGithubDistribRoot - root of the GitHub publication folder
*             cDevRunPath   - VFP working directory (deploy root in dev mode)
*             cAppStartPath - folder of the prg or exe that started the application
*             cDistribPath  - folder written by the last CopytoDistribute
*             cExcludeExt   - extensions never copied by CopytoDistribute
*             cExcludeFolders - folder names never copied by CopytoDistribute
*             cLastError    - error messages of the last call, empty when it succeeded
*             cLastWarning  - files in use that the last CopytoDistribute skipped, ;
*                             report of the last CheckProject
*      Usage: oDep = CREATEOBJECT("AppDependencies", lcDevRunPath, lcAppStartPath)
*      Notes: The library list is kept in one place (GetLibraries) so the files ;
*             loaded are exactly the files published. ;
*             Each application subclasses it in its main prg, sets cAppName ;
*             and cGithubDistribRoot, and adds its libraries in GetLibraries. ;
*             Inherits jsCustom: load jsbases.prg before creating it
*========================================================================
DEFINE CLASS jsDependencies AS jsCustom

	cAppName = ""									&& Set by the child class (APPLICATION_NAME)
	cGithubDistribRoot = ""							&& Set by the child class (ROOT_GITHUB_DISTRIB)
	cDevRunPath = ""								&& VFP working directory in dev mode
	cAppStartPath = ""								&& Where the prg or exe starts
	cLastWarning = ""								&& Non blocking messages (ex: files in use not copied)
	cCopyErrors = ""								&& Errors of the last CopytoDistribute ( detail, one a line )
	cDistribPath = ""								&& Last folder written by CopytoDistribute
	cExcludeExt = " FXP BAK ERR TMP LOG "			&& Compiled, backup and log files are not published
	cExcludeFolders = " .VENV .GIT __PYCACHE__ "	&& Python and git folders are not published
	nCopied = 0										&& Files copied by the last CopytoDistribute
	lProcesses = .F.								&& .T.: the YAML process libraries are added ( oMain.RunProcess )

	*------------------------------------------------------------------------
	*  Function: Get the root libraries shared by every application
	*    Params: None
	*   Returns: Collection - library paths relative to cDevRunPath
	*      Note: Applications add their own libraries in GetLibraries
	*------------------------------------------------------------------------
	FUNCTION LoadLibrarys()

		LOCAL loLibs
		loLibs = CREATEOBJECT("jsCollection")
			
		* Bases classes
		loLibs.ADD("classes\bases-v10\jsbases.prg")
		loLibs.ADD("classes\bases-v10\jsbases_application.prg")
		loLibs.ADD("classes\bases-v10\jsbases_env.prg")
		loLibs.ADD("classes\bases-v10\jsbases_factory.prg")
		loLibs.ADD("classes\bases-v10\jsbases_messages.prg")
		* jsStringify (WebMove jsbases_stringyfy.prg) is in toolboxes-v10\jstools_bin2text.prg:
		* an application that needs it adds it to its own GetLibraries

		loLibs.ADD("classes\collections-v10\jscollections_messages_queue.prg")

		* Toolboxes
		loLibs.ADD("classes\toolboxes-v10\jstools_files_repository.prg")

		RETURN loLibs

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Get the libraries used by the application
	*    Params: None
	*   Returns: Collection - library paths relative to cDevRunPath
	*     Usage: loLibs = THIS.GetLibraries()
	*      Note: Root libraries (LoadLibrarys) here; a child class calls ;
	*            DODEFAULT() and adds one line per library of the application. ;
	*            Used to load (GetDependencies) and to publish (CopytoDistribute)
	*------------------------------------------------------------------------
	FUNCTION GetLibraries() AS Collection

		LOCAL loLibs 
		loLibs = THIS.LoadLibrarys()
		IF THIS.lProcesses
			THIS.AddProcessLibraries(loLibs)
		ENDIF

		RETURN loLibs

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Add the libraries of the YAML processes
	*    Params: toLibs - Collection of the libraries
	*   Returns: Collection - toLibs
	*      Note: Called by GetLibraries when lProcesses is .T.: compiler, ;
	*            engine, linear runner, process tables ( systemdata ), ;
	*            yaml-fox parser and json-fox serializer. Same list as the ;
	*            fox observer ( foxobserver_main.prg )
	*------------------------------------------------------------------------
	FUNCTION AddProcessLibraries(toLibs) AS Collection
		LOCAL lcList, lnI
		lcList = "classes\bases-v10\data\jsbases_array.prg," + ;
			"classes\bases-v10\data\jsbases_datatransferobject_factory.prg," + ;
			"classes\bases-v10\data\jsbases_cursors.prg," + ;
			"classes\bases-v10\data\jsbases_data.prg," + ;
			"classes\bases-v10\jsbases_functions.prg," + ;
			"classes\models-v10\jsmodels_factory.prg," + ;
			"classes\models-v10\jsmodels_table.prg," + ;
			"classes\models-v10\jsmodels_cursors_object.prg," + ;
			"classes\models-v10\jsmodels_cursors_properties.prg," + ;
			"classes\models-v10\helpers\jsmodels_cursors_helper_find.prg," + ;
			"classes\models-v10\helpers\jsmodels_cursors_helper_navigation.prg," + ;
			"classes\models-v10\databases\jsmodels_cursors_properties_systemdata.prg," + ;
			"classes\models-v10\databases\jsmodels_cursors_properties_process.prg," + ;
			"addons\json-fox\classes\json\json_parser.prg," + ;
			"addons\json-fox\classes\json\json_stringify.prg," + ;
			"addons\json-fox\classes\json\json_faststring.prg," + ;
			"addons\json-fox\classes\json\json_tokenizer.prg," + ;
			"addons\json-fox\classes\json\json_translateunicode.prg," + ;
			"addons\yaml-fox\classes\yaml\yaml_parser.prg," + ;
			"classes\toolboxes-v10\process\jstools_process_expression.prg," + ;
			"classes\toolboxes-v10\process\jstools_process_actions.prg," + ;
			"classes\toolboxes-v10\process\jstools_process_compiler.prg," + ;
			"classes\toolboxes-v10\process\jstools_process_engine.prg," + ;
			"classes\toolboxes-v10\process\jstools_process_runner.prg"
		FOR lnI = 1 TO GETWORDCOUNT(lcList, ",")
			toLibs.ADD(GETWORDNUM(lcList, lnI, ","))
		ENDFOR
		RETURN toLibs
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Get the include files the libraries need outside the addon
	*    Params: None
	*   Returns: Collection - include file paths relative to cDevRunPath
	*     Usage: loIncludes = THIS.GetIncludeFiles()
	*      Note: js_package.h is not listed: the addon has its own one. ;
	*            classes\js_core-v10.h replaces WebMove j_constant.h
	*------------------------------------------------------------------------
	FUNCTION GetIncludeFiles() AS Collection

		LOCAL loIncludes
		loIncludes = CREATEOBJECT("collection")
		loIncludes.ADD("classes\js_core-v10.h")

		RETURN loIncludes

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Load the libraries and return the extra files to load
	*    Params: tlAddLocalMain - .T. to add the local main prg (debug)
	*   Returns: Collection - full paths of extra procedure files
	*     Usage: loFiles = THIS.GetDependencies(.T.)
	*------------------------------------------------------------------------
	FUNCTION GetDependencies(tlAddLocalMain)

		LOCAL loFiles, loLibs, lnI, lcLib

		* All dependencies of the project
		loFiles = CREATEOBJECT("collection")

		loLibs = THIS.GetLibraries()
		FOR lnI = 1 TO loLibs.COUNT
			lcLib = loLibs.ITEM(lnI)
			IF AT("vcx",LOWER(lcLib)) > 0
				SET CLASSLIB TO (THIS.cDevRunPath + lcLib) ADDITIVE
			ELSE 
				SET PROCEDURE TO (THIS.cDevRunPath + lcLib) ADDITIVE
			ENDIF 
		ENDFOR

		* The application layer and, for debug purpose, the local main
		IF !EMPTY(THIS.cAppName)
			SET PROCEDURE TO (THIS.cAppStartPath + THIS.cAppName + "_application.prg") ADDITIVE
			IF tlAddLocalMain
				loFiles.ADD(THIS.cAppStartPath + THIS.cAppName + '_main.prg')
			ENDIF
		ENDIF

		RETURN loFiles

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Run the test programs of the application
	*    Params: tvParm1 - test parameter
	*            tvParm2 - test parameter
	*            tvParm3 - test parameter
	*   Returns: None
	*      Note: Each test program loads its own dependencies (see test\test_template_load.prg)
	*------------------------------------------------------------------------
	FUNCTION TestProg(tvParm1,tvParm2,tvParm3)
		* Call global test object program's


	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Copy the application and its libraries to the GitHub ;
	*            publication folder, so the copy runs standalone
	*    Params: tcTarget - target folder (optional, default ;
	*                       cGithubDistribRoot + cAppName)
	*    Assume: Run from the deploy root (cDevRunPath); the target is not ;
	*            inside the application folder
	*   Returns: Numeric - number of files copied, errors in cLastError, ;
	*            files in use (not copied) in cLastWarning
	*     Usage: lnCopied = oDep.CopytoDistribute()
	*      Note: Copies the application folder (cAppStartPath) without the ;
	*            cExcludeExt files and cExcludeFolders, then GetLibraries and ;
	*            GetIncludeFiles keeping their relative path. Existing files ;
	*            are overwritten, nothing is deleted in the target. ;
	*            The copy is done by jsFilesRepository (jstools_files_repository.prg)
	*------------------------------------------------------------------------
	FUNCTION CopytoDistribute(tcTarget) AS Number

		LOCAL lcTarget, loRepo, loFiles, lnI

		=ResetError(THIS)
		THIS.cLastError = ""
		THIS.cLastWarning = ""
		THIS.cCopyErrors = ""
		THIS.nCopied = 0

		IF !(VARTYPE(tcTarget)="C" .AND. !EMPTY(tcTarget)) .AND. ;
				(EMPTY(THIS.cGithubDistribRoot) .OR. EMPTY(THIS.cAppName))
			THIS.cLastError = "CopytoDistribute: no target, set cGithubDistribRoot and cAppName"
			RETURN 0
		ENDIF

		lcTarget = IIF(VARTYPE(tcTarget)="C" .AND. !EMPTY(tcTarget), ;
			tcTarget, ADDBS(THIS.cGithubDistribRoot) + THIS.cAppName)
		lcTarget = ADDBS(FULLPATH(lcTarget))
		THIS.cDistribPath = lcTarget

		IF EMPTY(THIS.cAppStartPath) .OR. !DIRECTORY(THIS.cAppStartPath)
			THIS.cLastError = "CopytoDistribute: application folder not found " + THIS.cAppStartPath
			RETURN 0
		ENDIF

		IF UPPER(lcTarget) == UPPER(ADDBS(THIS.cAppStartPath))
			THIS.cLastError = "CopytoDistribute: the target is the application folder " + lcTarget
			RETURN 0
		ENDIF

		loRepo = CREATEOBJECT("jsFilesRepository")
		loRepo.cSkipExtensions = THIS.cExcludeExt
		loRepo.cSkipFolders = THIS.cExcludeFolders
		* Never copy the publication folder into itself
		loRepo.cSkipPath = lcTarget

		* The application folder
		loRepo.CopyFolder(THIS.cAppStartPath, lcTarget)

		* The libraries and include files, same relative path as in the deploy root
		loFiles = THIS.GetLibraries()
		FOR lnI = 1 TO loFiles.COUNT
			loRepo.CopyFile(THIS.cDevRunPath + loFiles.ITEM(lnI), lcTarget + loFiles.ITEM(lnI))
		ENDFOR

		loFiles = THIS.GetIncludeFiles()
		FOR lnI = 1 TO loFiles.COUNT
			loRepo.CopyFile(THIS.cDevRunPath + loFiles.ITEM(lnI), lcTarget + loFiles.ITEM(lnI))
		ENDFOR

		THIS.nCopied = loRepo.nCopied
		* loRepo already added its errors to goApp.oMsg: keep the detail in cCopyErrors,
		* cLastError only gets a summary ( no duplicate in the log )
		THIS.cCopyErrors = loRepo.cLastError
		IF !EMPTY(loRepo.cLastError)
			THIS.lError = .T.
			THIS.cLastError = "CopytoDistribute: copy errors, see cCopyErrors"
		ENDIF
		THIS.cLastWarning = loRepo.cLastWarning

		RETURN THIS.nCopied

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Sync the project files with the libraries of GetLibraries
	*    Params: tlAdd     - .T. adds the missing files to the project
	*            tcProject - pjx file (optional): default the active project, ;
	*                        otherwise cAppStartPath + cAppName + ".pjx"
	*   Returns: Numeric - number of files missing in the project, -1 when ;
	*            no project; the report is in cLastWarning and on screen: ;
	*            MISSING / ADDED ( in GetLibraries, not in the project ), ;
	*            NOT ON DISK, NOT IN LIBS ( program of the project that ;
	*            GetLibraries does not load: never removed, check by hand )
	*     Usage: lnMissing = oDep.CheckProject()       && report only
	*            lnMissing = oDep.CheckProject(.T.)    && report and add
	*      Note: The libraries are loaded with SET PROCEDURE TO (variable): ;
	*            the project build cannot see them, so a missing one is only ;
	*            found when the exe runs. Dev mode only ( _VFP.Projects )
	*------------------------------------------------------------------------
	FUNCTION CheckProject(tlAdd, tcProject) AS Number

		LOCAL loProject, loLibs, loFiles, loFile, lnI, lcFile, lcInProject, ;
			lnMissing, lcReport, lcLine, loErr, lcInLibs

		=ResetError(THIS)
		THIS.cLastError = ""
		THIS.cLastWarning = ""
		lnMissing = 0
		lcReport = ""

		loProject = THIS._GetProject(tcProject)
		IF VARTYPE(loProject) # "O"
			THIS.cLastError = "CheckProject: no project open or found"
			? THIS.cLastError
			RETURN -1
		ENDIF

		* Full paths: libraries ( relative to cDevRunPath ) and application layer
		loFiles = CREATEOBJECT("Collection")
		loLibs = THIS.GetLibraries()
		FOR lnI = 1 TO loLibs.COUNT
			loFiles.ADD(FULLPATH(THIS.cDevRunPath + loLibs.ITEM(lnI)))
		ENDFOR
		IF !EMPTY(THIS.cAppName)
			loFiles.ADD(FULLPATH(THIS.cAppStartPath + THIS.cAppName + "_application.prg"))
		ENDIF

		* Files of the project, one per line
		lcInProject = CHR(13)
		FOR EACH loFile IN loProject.Files
			lcInProject = lcInProject + UPPER(loFile.NAME) + CHR(13)
		ENDFOR

		FOR lnI = 1 TO loFiles.COUNT
			lcFile = loFiles.ITEM(lnI)
			DO CASE
				CASE !FILE(lcFile)
					lnMissing = lnMissing + 1
					lcLine = "NOT ON DISK : " + lcFile
				CASE CHR(13) + UPPER(lcFile) + CHR(13) $ lcInProject
					LOOP
				CASE tlAdd
					lnMissing = lnMissing + 1
					lcLine = "ADDED       : " + lcFile
					TRY
						loProject.Files.ADD(lcFile)
					CATCH TO loErr
						lcLine = "ADD FAILED  : " + lcFile + " ( " + loErr.MESSAGE + " )"
						THIS.lError = .T.
						THIS.cLastError = "CheckProject: add failed " + lcFile + " : " + loErr.MESSAGE
					ENDTRY
				OTHERWISE
					lnMissing = lnMissing + 1
					lcLine = "MISSING     : " + lcFile
			ENDCASE
			lcReport = lcReport + lcLine + CHR(13) + CHR(10)
			? lcLine
		ENDFOR

		* Programs of the project that GetLibraries does not load ( info only )
		lcInLibs = CHR(13)
		FOR lnI = 1 TO loFiles.COUNT
			lcInLibs = lcInLibs + UPPER(loFiles.ITEM(lnI)) + CHR(13)
		ENDFOR
		FOR EACH loFile IN loProject.Files
			IF loFile.TYPE = "P" .AND. !(UPPER(loFile.NAME) == UPPER(loProject.MAINFILE)) .AND. ;
					!(CHR(13) + UPPER(loFile.NAME) + CHR(13) $ lcInLibs)
				lcLine = "NOT IN LIBS : " + loFile.NAME
				lcReport = lcReport + lcLine + CHR(13) + CHR(10)
				? lcLine
			ENDIF
		ENDFOR

		lcLine = TRANSFORM(loFiles.COUNT) + " libraries checked, " + ;
			TRANSFORM(lnMissing) + " missing in " + loProject.NAME
		? lcLine
		THIS.cLastWarning = lcReport + lcLine

		RETURN lnMissing

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Get the project to check
	*    Params: tcProject - pjx file (optional)
	*   Returns: Object - the project, .NULL. when none
	*      Note: No tcProject: the active project, otherwise ;
	*            cAppStartPath + cAppName + ".pjx" opened with NOSHOW
	*------------------------------------------------------------------------
	PROTECTED FUNCTION _GetProject(tcProject) AS Object

		LOCAL loProject, loItem, lcPjx

		loProject = .NULL.

		IF !(VARTYPE(tcProject) = "C" .AND. !EMPTY(tcProject)) .AND. _VFP.Projects.COUNT > 0
			RETURN _VFP.ActiveProject
		ENDIF

		lcPjx = IIF(VARTYPE(tcProject) = "C" .AND. !EMPTY(tcProject), tcProject, ;
			THIS.cAppStartPath + THIS.cAppName + ".pjx")
		lcPjx = UPPER(FULLPATH(FORCEEXT(lcPjx, "pjx")))

		FOR EACH loItem IN _VFP.Projects
			IF UPPER(loItem.NAME) == lcPjx
				loProject = loItem
				EXIT
			ENDIF
		ENDFOR

		IF ISNULL(loProject) .AND. FILE(lcPjx)
			TRY
				MODIFY PROJECT (lcPjx) NOWAIT NOSHOW
				loProject = _VFP.ActiveProject
			CATCH
				loProject = .NULL.
			ENDTRY
		ENDIF

		RETURN loProject

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Store the paths and load the dependencies
	*    Params: tcDevRunPath   - VFP working directory
	*            tcAppstartPath - folder of the prg or exe that started the application
	*   Returns: None
	*------------------------------------------------------------------------
	FUNCTION INIT(tcDevRunPath,tcAppstartPath)

		THIS.cDevRunPath = IIF(VARTYPE(tcDevRunPath)="C",tcDevRunPath,"")
		THIS.cAppStartPath = IIF(VARTYPE(tcAppstartPath)="C",tcAppstartPath,"")

		* Root and application libraries (GetLibraries), then the project files
		LOCAL loDependencies, lnI, lcFile
		loDependencies = THIS.GetDependencies(.T.)
		FOR lnI = 1 TO loDependencies.COUNT
			lcFile = loDependencies.ITEM(lnI)
			SET PROCEDURE TO (lcFile) ADDITIVE
		ENDFOR

	ENDFUNC

ENDDEFINE

*========================================================================
*      Class: jsMenu
*    Purpose: Attaches the application menu to a Top-Level form and runs ;
*             the menu commands (ON SELECTION BAR goApp.oMenu.<method>)
* Attributes: cAppStartPath  - folder of the addon
*             cMenuFile     - menu program of the addon (ex: "template.mpr")
*             cMenuDirectory - folder of the menu in the addon
*             cMenuName     - name of the menu built by the MPR
*             oForm         - form of the menu ( access method: no reference ;
*                             is kept, its window handle nFormHWnd only )
*      Usage: Base class of the AppMenu class of each addon main prg: ;
*             oMenu = CREATEOBJECT("AppMenu", lcAppStartPath) ;
*             goApp.oMenu.Do(THISFORM) in the form Init
*      Notes: The form must have ShowWindow = 2 (jappform has it)
*========================================================================
DEFINE CLASS jsMenu AS jsCustom 

	cAppStartPath = ""
	cMenuFile = ""
	cMenuDirectory = "classes\menu\"
	cMenuName = ""
	nFormHWnd = 0
	oForm = .NULL.

	FUNCTION Init(tcAppStartPath, tcMenuFile, tcMenuDirectory)
		THIS.cAppStartPath = IIF(VARTYPE(tcAppStartPath)="C",tcAppStartPath,"")
		* A subclass (AppMenu) sets cMenuFile: parameters only override it
		IF VARTYPE(tcMenuFile)="C" .AND. !EMPTY(tcMenuFile)
			THIS.cMenuFile = tcMenuFile
		ENDIF
		IF VARTYPE(tcMenuDirectory)="C" .AND. !EMPTY(tcMenuDirectory)
			THIS.cMenuDirectory = ADDBS(tcMenuDirectory)
		ENDIF
		RETURN DODEFAULT()
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Build the menu of the form
	*    Params: toForm - Top-Level form (THISFORM)
	*   Returns: Logical - .T. when the menu is built
	*     Usage: goApp.oMenu.Do(THISFORM)
	*      Note: An empty variable as 2nd parameter: the MPR returns the menu ;
	*            name in it. THISFORM.Name as 2nd parameter is only for ;
	*            Append menus that add pads to an existing form menu
	*------------------------------------------------------------------------
	FUNCTION Do(toForm)
		LOCAL lcMenuName, lcMenu
		IF VARTYPE(toForm) <> "O"
			RETURN .F.
		ENDIF
		lcMenu = THIS.GetMenuFile(toForm)
		IF EMPTY(lcMenu)
			THIS.SetError("Menu not found: " + THIS.cMenuFile + " (" + THIS.cAppStartPath + THIS.cMenuDirectory + ")")
			RETURN .F.
		ENDIF
		lcMenuName = ""
		DO (lcMenu) WITH toForm, lcMenuName
		THIS.cMenuName = lcMenuName
		THIS.oForm = toForm
		IF !EMPTY(lcMenuName)
			* The menu bar takes its height from the form: give it back
			toForm.Height = toForm.Height + SYSMETRIC(20)
		ENDIF
		RETURN !EMPTY(lcMenuName)
	ENDFUNC 

	*------------------------------------------------------------------------
	*  Function: oForm gives the form of the menu without keeping a reference: ;
	*            a reference to the form keeps it open when it is closed
	*------------------------------------------------------------------------
	FUNCTION oForm_Access() AS Object
		RETURN THIS.GetForm()
	ENDFUNC

	FUNCTION oForm_Assign(toForm)
		THIS.nFormHWnd = IIF(VARTYPE(toForm) = "O" .AND. PEMSTATUS(toForm, "HWnd", 5), toForm.HWnd, 0)
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Form of the menu, found in _SCREEN.Forms by its window handle
	*   Returns: Object - the form, .NULL. when it is closed
	*------------------------------------------------------------------------
	FUNCTION GetForm() AS Object
		LOCAL loForm
		IF THIS.nFormHWnd # 0
			FOR EACH loForm IN _SCREEN.Forms
				IF PEMSTATUS(loForm, "HWnd", 5) .AND. loForm.HWnd = THIS.nFormHWnd
					RETURN loForm
				ENDIF
			ENDFOR
		ENDIF
		RETURN .NULL.
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Get the menu program of the form
	*    Params: toForm - Top-Level form
	*   Returns: String - full path of cMenuFile, empty when not found
	*      Note: The addon folder of the form first (<addon>\classes\desk\ ;
	*            <name>.scx, SYS(1271)): right also when the form runs from ;
	*            the designer. Then cAppStartPath
	*------------------------------------------------------------------------
	FUNCTION GetMenuFile(toForm) AS String
		LOCAL lcForm, lcMenu
		IF EMPTY(THIS.cMenuFile)
			RETURN ""
		ENDIF
		lcForm = SYS(1271, toForm)
		IF !EMPTY(lcForm)
			lcMenu = ADDBS(JUSTPATH(JUSTPATH(JUSTPATH(lcForm)))) + THIS.cMenuDirectory + THIS.cMenuFile
			IF FILE(lcMenu)
				RETURN lcMenu
			ENDIF
		ENDIF
		lcMenu = THIS.cAppStartPath + THIS.cMenuDirectory + THIS.cMenuFile
		RETURN IIF(FILE(lcMenu), lcMenu, "")
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Remove the menu of the form
	*    Params: None
	*     Usage: goApp.oMenu.ReleaseMenu() in the form Destroy
	*------------------------------------------------------------------------
	FUNCTION ReleaseMenu()
		IF !EMPTY(THIS.cMenuName)
			RELEASE MENU (THIS.cMenuName) EXTENDED
			THIS.cMenuName = ""
		ENDIF
		THIS.oForm = .NULL.
	ENDFUNC

	* Menu Fichiers - Ouvrir
	FUNCTION OpenDocument()

	ENDFUNC

	* Menu Fichiers - Quitter
	*      Note: Release() alone skips QueryUnload (close question and ;
	*            release of the references to the form): call it first
	FUNCTION CloseApp()
		LOCAL loForm
		IF VARTYPE(THIS.oForm) = "O"
			loForm = THIS.oForm
			IF loForm.QueryUnload()
				loForm.Release()
			ENDIF
		ENDIF
	ENDFUNC

	FUNCTION Find()
	
	ENDFUNC 

ENDDEFINE 
