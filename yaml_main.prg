#INCLUDE js_package.h
#DEFINE APPLICATION_NAME     "yaml"
#DEFINE ROOT_GITHUB_DISTRIB  "C:\Public Github\"
#DEFINE TEST_DIRECTORY       "test\"
#DEFINE FORM_DIRECTORY       "classes\desk\"
#DEFINE MENU_DIRECTORY       "classes\menu\"

*========================================================================
*      Class: Not a class but the main program of the yaml-fox addon
*    Purpose: Starts yaml-fox in one of its roles: view a YAML file ;
*             ( main ), libraries loading, tests or GitHub publication
* Attributes: tcRole  - string: main (default), loaddep, debug, test, ;
*                       distrib, project ( creates yaml.pjx when missing )
*             tvParm1 - main: YAML file to view ( optional, asked when empty ) ;
*                       loaddep/debug: .T. for debug mode ;
*                       distrib: target folder (optional)
*             tvParm2 - test parameter
*             tvParm3 - test parameter
*      Usage: DO yaml_main.prg WITH "loaddep"
*             DO yaml_main.prg WITH "main", "c:\data\site.yaml"
*      Notes: Run from the repository root ( VFP working directory = ;
*             cDevRunPath = cAppStartPath ). No form yet: main shows the file read and ;
*             written back ( round trip ) in an edit window. ;
*             The application class is YamlApplication ( yaml_application.prg )
*========================================================================
LPARAMETERS tcRole,tvParm1,tvParm2,tvParm3

tcRole = IIF(VARTYPE(tcRole)="C",tcRole,"main")

PUBLIC oDep,oMsg,oMain,oFac,oFiles,oMenu,oModels

* jsbases.prg first: jsDependencies inherits jsCustom
SET PROCEDURE TO classes\bases-v10\jsbases.prg ADDITIVE
SET PROCEDURE TO classes\bases-v10\jsbases_application.prg ADDITIVE
SET PROCEDURE TO classes\bases-v10\jsbases_messages.prg ADDITIVE
SET PROCEDURE TO classes\toolboxes-v10\jstools_files_repository.prg ADDITIVE

LOCAL loLoad, lcAddonPath
loLoad = CREATEOBJECT("jsLoadApplication", TEST_DIRECTORY, FORM_DIRECTORY)

* jsLoadApplication takes the folder of the first program ( SYS(16, 0) ). ;
* Started from a test or from elsewhere it is not the repository root: ;
* then the folder of this program is the root
IF !FILE(ADDBS(loLoad.cAppStartPath) + APPLICATION_NAME + "_application.prg")
	lcAddonPath = ADDBS(JUSTPATH(SYS(16)))
	IF !FILE(lcAddonPath + APPLICATION_NAME + "_application.prg")
		lcAddonPath = ADDBS(loLoad.cDevRunPath)
	ENDIF
	loLoad.cAppStartPath = UPPER(lcAddonPath)
ENDIF

oDep = CREATEOBJECT("AppDependencies",loLoad.cDevRunPath,loLoad.cAppStartPath)
IF LOWER(tcRole) # "loaddep"
	oMain = CREATEOBJECT(APPLICATION_NAME + "application",loLoad.cAppStartPath)
ENDIF
oFiles = CREATEOBJECT("jsFilesRepository")
oFac = CREATEOBJECT("jsfactory")
oMsg = CREATEOBJECT("jsMessageQueue")

oMenu = CREATEOBJECT("AppMenu",loLoad.cAppStartPath)
oModels = CREATEOBJECT("AppModels")

* Send to Ui message observer activity log
oMsg.lActivityLogMode = .T.

DO CASE

	CASE LOWER(tcRole) = "test"
		* Load libs is done in test procedure
		* to indentify using of each prg
		RETURN oDep.TestProg(tvParm1,tvParm2,tvParm3)
	CASE LOWER(tcRole) = "distrib"
		* Copy to the GitHub publication folder when new release
		LOCAL lnCopied
		lnCopied = oDep.CopytoDistribute(tvParm1)
		? TRANSFORM(lnCopied) + " files copied to " + oDep.cDistribPath
		IF !EMPTY(oDep.cLastError)
			? oDep.cLastError
			? oDep.cCopyErrors
		ENDIF
		IF !EMPTY(oDep.cLastWarning)
			? oDep.cLastWarning
		ENDIF
		RETURN lnCopied
	CASE LOWER(tcRole) = "debug" .OR. LOWER(tcRole) = "loaddep"
		=InitGlobalApplicationObject(tvParm1)
	CASE LOWER(tcRole) = "main"
		=InitGlobalApplicationObject(IIF(TYPE("goApp.lDebugMode") = "L", goApp.lDebugMode, .F.))
		RETURN ViewYamlFile(IIF(VARTYPE(tvParm1) = "C", tvParm1, ""))
	CASE LOWER(tcRole) = "project"
		=InitGlobalApplicationObject(.F.)
		RETURN CreateYamlProject()
	OTHERWISE
		RETURN

ENDCASE

*------------------------------------------------------------------------
*  Function: Create the project yaml.pjx when it is missing
*    Params: None
*   Returns: String - the project file, empty on error
*      Note: Main yaml_main.prg and yaml_application.prg, then the ;
*            libraries of GetLibraries added by oDep.CheckProject(.T.) ;
*            ( jsbases_application.prg ), like the template copier
*------------------------------------------------------------------------
FUNCTION CreateYamlProject() AS String
	LOCAL lcProject, lcMain, loProject, lnMissing, loException
	lcProject = oDep.cAppStartPath + "yaml.pjx"
	lcMain = oDep.cAppStartPath + APPLICATION_NAME + "_main.prg"
	IF FILE(lcProject)
		RETURN lcProject
	ENDIF
	TRY
		CREATE PROJECT (lcProject) NOWAIT NOSHOW
		loProject = _VFP.ActiveProject
		loProject.FILES.ADD(lcMain)
		loProject.FILES.ADD(oDep.cAppStartPath + APPLICATION_NAME + "_application.prg")
		loProject.SetMain(lcMain)
	CATCH TO loException
		? "FAIL project " + lcProject + " : " + loException.MESSAGE
		lcProject = ""
	ENDTRY
	IF !EMPTY(lcProject)
		lnMissing = oDep.CheckProject(.T., lcProject)
		? lcProject + " created, " + TRANSFORM(lnMissing) + " libraries added"
		loProject = _VFP.ActiveProject
		loProject.CLOSE()
	ENDIF
	RETURN lcProject
ENDFUNC

*------------------------------------------------------------------------
*  Function: Show a YAML file read and written back by yaml-fox
*    Params: tcFile - file to view ( asked when empty )
*   Returns: Logical - .T. when the file was read without error
*      Note: The result is a temporary file in an edit window: the ;
*            original file is never changed. A parse error is shown with ;
*            its line
*------------------------------------------------------------------------
FUNCTION ViewYamlFile(tcFile)
	LOCAL lcFile, lvValue, lcOut, lcTemp
	lcFile = tcFile
	IF EMPTY(lcFile)
		lcFile = GETFILE("yaml;yml", "YAML file", "Open", 0, "yaml-fox")
	ENDIF
	IF EMPTY(lcFile)
		RETURN .F.
	ENDIF
	lvValue = oMain.LoadFile(lcFile)
	IF oMain.lError
		MESSAGEBOX(oMain.cLastError, 48, "yaml-fox")
		RETURN .F.
	ENDIF
	lcOut = "# yaml-fox: " + lcFile + " read and written back" + CHR(13) + CHR(10) + ;
		"# Original file not changed" + CHR(13) + CHR(10) + CHR(13) + CHR(10) + oMain.Serialize(lvValue)
	lcTemp = ADDBS(SYS(2023)) + "yamlfox_" + JUSTSTEM(lcFile) + ".yaml"
	=STRTOFILE(lcOut, lcTemp)
	MODIFY FILE (lcTemp) NOWAIT
	RETURN .T.
ENDFUNC

*========================================================================
*      Class: AppDependencies
*    Purpose: Dependencies of yaml-fox: name, GitHub folder and the ;
*             libraries added to the root ones of jsDependencies
* Attributes: cAppName           - APPLICATION_NAME
*             cGithubDistribRoot - ROOT_GITHUB_DISTRIB
*      Usage: oDep = CREATEOBJECT("AppDependencies", lcDevRunPath, lcAppStartPath)
*      Notes: Everything else is in jsDependencies (jsbases_application.prg)
*========================================================================
DEFINE CLASS AppDependencies AS jsDependencies

	cAppName = APPLICATION_NAME
	cGithubDistribRoot = ROOT_GITHUB_DISTRIB

	*------------------------------------------------------------------------
	*  Function: Get the libraries used by the application
	*    Params: None
	*   Returns: Collection - library paths relative to cDevRunPath
	*     Usage: loLibs = THIS.GetLibraries()
	*      Note: The root libraries come from jsDependencies
	*------------------------------------------------------------------------
	FUNCTION GetLibraries() AS Collection

		LOCAL loLibs
		loLibs = DODEFAULT()

		loLibs.ADD("classes\bases-v10\jsbases_factory.prg")
		loLibs.ADD("classes\bases-v10\data\jsbases_array.prg")
		loLibs.ADD("classes\collections-v10\jscollections_messages_queue.prg")

		* YAML reader ( jsYamlBase, jsYamlParser ) and writer
		loLibs.ADD("classes\yaml\yaml_parser.prg")
		loLibs.ADD("classes\yaml\yaml_stringify.prg")

		RETURN loLibs

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Run the test programs of yaml-fox
	*    Params: tvParm1 - test parameter
	*            tvParm2 - test parameter
	*            tvParm3 - test parameter
	*   Returns: None
	*------------------------------------------------------------------------
	FUNCTION TestProg(tvParm1,tvParm2,tvParm3)
		DO test\test_yamlfox_load.prg
		DO test\test_yamlfox_parser.prg
		DO test\test_yamlfox_stringify.prg
		DO test\test_yamlfox_samples.prg
	ENDFUNC

ENDDEFINE

*========================================================================
*      Class: AppMenu
*    Purpose: Menu of yaml-fox ( no form menu yet )
* Attributes: cMenuDirectory - MENU_DIRECTORY
*      Usage: oMenu = CREATEOBJECT("AppMenu", lcAppStartPath)
*========================================================================
DEFINE CLASS AppMenu AS jsMenu

	cMenuFile = ""
	cMenuDirectory = MENU_DIRECTORY

	*------------------------------------------------------------------------
	*  Function: Open a YAML file in the viewer
	*   Returns: Logical - .T. when the file was read
	*------------------------------------------------------------------------
	FUNCTION OpenDocument()
		RETURN ViewYamlFile("")
	ENDFUNC

ENDDEFINE

*========================================================================
*      Class: AppModels
*    Purpose: Models of yaml-fox ( none )
* Attributes: See jsModels (jsbases_application.prg)
*      Usage: oModels = CREATEOBJECT("AppModels")
*========================================================================
DEFINE CLASS AppModels AS jsModels

	*------------------------------------------------------------------------
	*  Function: Model factories of yaml-fox ( none )
	*   Returns: None
	*------------------------------------------------------------------------
	PROTECTED FUNCTION Setup()
	ENDFUNC

ENDDEFINE
