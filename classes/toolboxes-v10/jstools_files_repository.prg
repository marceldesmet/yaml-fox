#INCLUDE js_package.h

#DEFINE FREPO_CRLF        CHR(13) + CHR(10)

*========================================================================
*      Class: jsFilesRepository
*    Purpose: Copies folders and files, creates and removes folders, lists ;
*             files and replaces names inside copied code (text files and ;
*             form or class library methods)
* Attributes: cSkipExtensions - extensions never copied, ex " FXP BAK "
*             cSkipFolders    - folder names never copied, ex " .VENV .GIT "
*             cSkipFiles      - file names never copied, ex "|COPY_TEMPLATE.PRG|"
*             cSkipPath       - full folder path never entered (ex: the target ;
*                               folder when it is inside the source)
*             nCopied         - files copied since the last ResetCounters
*             cLastWarning    - files in use that were not copied
*             cLastError      - errors, empty when every call succeeded
*      Usage: loRepo = CREATEOBJECT("jsFilesRepository")
*             loRepo.cSkipExtensions = " FXP BAK "
*             lnCopied = loRepo.CopyFolder("addons\template\", "C:\Public Github\template\")
*      Notes: Uses Scripting.FileSystemObject: copied names keep the case ;
*             given (MKDIR and COPY FILE may change it). Errors and files in ;
*             use do not stop a folder copy; they are added to cLastError ;
*             and cLastWarning. To rename files while copying, subclass and ;
*             override GetTargetName, and AfterCopyFile for extra work per file
*========================================================================
DEFINE CLASS jsFilesRepository AS jsCustom

	cSkipExtensions = ""		&& Extensions never copied, with spaces: " FXP BAK "
	cSkipFolders    = ""		&& Folder names never copied, with spaces: " .VENV .GIT "
	cSkipFiles      = ""		&& File names never copied, with pipes: "|A.PRG|B.MD|"
	cSkipPath       = ""		&& Full folder path never entered
	nCopied         = 0			&& Files copied since the last ResetCounters
	cLastWarning    = ""		&& Non blocking messages (files in use)
	oFso            = .NULL.	&& Scripting.FileSystemObject
	oReplacements   = .NULL.	&& Collection of {find, replace} pairs for ReplaceText

	*------------------------------------------------------------------------
	*  Function: Create the file system object and the replacement list
	*    Params: None
	*   Returns: Logical - result of the base Init
	*------------------------------------------------------------------------
	FUNCTION INIT

		THIS.oFso = CREATEOBJECT("Scripting.FileSystemObject")
		THIS.oReplacements = CREATEOBJECT("Collection")
		RETURN DODEFAULT()

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Clear the counter and the messages of the previous calls
	*    Params: None
	*   Returns: None
	*------------------------------------------------------------------------
	FUNCTION ResetCounters

		THIS.nCopied = 0
		THIS.cLastError = ""
		THIS.cLastWarning = ""

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Copy a folder and its subfolders
	*    Params: tcSource - folder to copy
	*            tcTarget - destination folder, created when missing
	*   Returns: Numeric - number of files copied by this call
	*     Usage: lnCopied = loRepo.CopyFolder(lcAddonDir, lcTarget)
	*      Note: Skips cSkipExtensions, cSkipFolders, cSkipFiles and cSkipPath. ;
	*            Target names come from GetTargetName (same name by default). ;
	*            Existing files are overwritten, nothing is deleted in the target
	*------------------------------------------------------------------------
	FUNCTION CopyFolder(tcSource, tcTarget) AS Number

		LOCAL lcSource, lcTarget, lnCount, lnI, lcName, lcNewName, lnStart
		LOCAL ARRAY laFiles[1]

		lcSource = ADDBS(tcSource)
		lcTarget = ADDBS(tcTarget)
		lnStart = THIS.nCopied

		* Never enter the skipped path (ex: copy into a subfolder of the source)
		IF !EMPTY(THIS.cSkipPath) .AND. UPPER(lcSource) == UPPER(ADDBS(THIS.cSkipPath))
			RETURN 0
		ENDIF

		IF !DIRECTORY(lcSource)
			THIS.cLastError = THIS.cLastError + "CopyFolder: folder not found " + lcSource + FREPO_CRLF
			RETURN 0
		ENDIF

		IF !THIS.CreateFolder(lcTarget)
			RETURN 0
		ENDIF

		lnCount = ADIR(laFiles, lcSource + "*.*", "DHS", 1)  && 1: names in their original case
		FOR lnI = 1 TO lnCount
			lcName = laFiles[lnI, 1]
			DO CASE
				CASE lcName == "." .OR. lcName == ".."
				CASE "D" $ laFiles[lnI, 5]
					IF !THIS.IsSkippedFolder(lcName)
						lcNewName = THIS.GetTargetName(lcSource, lcName, .T.)
						IF !EMPTY(lcNewName)
							THIS.CopyFolder(lcSource + lcName, lcTarget + lcNewName)
						ENDIF
					ENDIF
				CASE THIS.IsSkippedFile(lcName)
				OTHERWISE
					lcNewName = THIS.GetTargetName(lcSource, lcName, .F.)
					IF !EMPTY(lcNewName) .AND. THIS.CopyFile(lcSource + lcName, lcTarget + lcNewName)
						THIS.AfterCopyFile(lcSource + lcName, lcTarget + lcNewName)
					ENDIF
			ENDCASE
		ENDFOR

		RETURN THIS.nCopied - lnStart

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Copy one file, creating its folder when needed
	*    Params: tcFrom - source file
	*            tcTo   - destination file, overwritten when it exists
	*   Returns: Logical - .T. when copied
	*      Note: A file in use (ex: a project open in VFP) is skipped and ;
	*            added to cLastWarning, other failures to cLastError
	*------------------------------------------------------------------------
	FUNCTION CopyFile(tcFrom, tcTo) AS Logical

		LOCAL loException, llCopied
		llCopied = .F.

		IF !THIS.oFso.FileExists(FULLPATH(tcFrom))
			THIS.cLastError = THIS.cLastError + "CopyFile: file not found " + tcFrom + FREPO_CRLF
			RETURN .F.
		ENDIF

		IF !THIS.CreateFolder(JUSTPATH(tcTo))
			RETURN .F.
		ENDIF

		TRY
			THIS.oFso.CopyFile(tcFrom, tcTo, .T.)
			THIS.nCopied = THIS.nCopied + 1
			llCopied = .T.
		CATCH TO loException
			* "Permission denied" is error 70, also reported as OLE error 0x800A0046
			IF "PERMISSION DENIED" $ UPPER(loException.MESSAGE) .OR. "800A0046" $ UPPER(loException.MESSAGE)
				* File open in another program (ex: the project open in VFP): skipped, not an error
				THIS.cLastWarning = THIS.cLastWarning + "CopyFile: skipped, file in use " + tcFrom + FREPO_CRLF
			ELSE
				THIS.cLastError = THIS.cLastError + "CopyFile: " + tcFrom + " : " + loException.MESSAGE + FREPO_CRLF
			ENDIF
		ENDTRY

		RETURN llCopied

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Create a folder and its missing parent folders
	*    Params: tcFolder - folder to create
	*   Returns: Logical - .T. when the folder exists
	*      Note: The folder name keeps the case given
	*------------------------------------------------------------------------
	FUNCTION CreateFolder(tcFolder) AS Logical

		LOCAL lcFolder, loException

		lcFolder = tcFolder
		IF RIGHT(lcFolder, 1) = "\"
			lcFolder = LEFT(lcFolder, LEN(lcFolder) - 1)
		ENDIF

		IF EMPTY(lcFolder) .OR. DIRECTORY(lcFolder)
			RETURN .T.
		ENDIF

		IF !THIS.CreateFolder(JUSTPATH(lcFolder))
			RETURN .F.
		ENDIF

		TRY
			THIS.oFso.CreateFolder(lcFolder)
		CATCH TO loException
			THIS.cLastError = THIS.cLastError + "CreateFolder: " + lcFolder + " : " + loException.MESSAGE + FREPO_CRLF
		ENDTRY

		RETURN DIRECTORY(lcFolder)

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Delete a folder with its files and subfolders
	*    Params: tcFolder - folder to delete
	*   Returns: Logical - .T. when the folder no longer exists
	*      Note: Read-only files are deleted too. Use with care
	*------------------------------------------------------------------------
	FUNCTION RemoveFolder(tcFolder) AS Logical

		LOCAL lcFolder, loException

		lcFolder = tcFolder
		IF RIGHT(lcFolder, 1) = "\"
			lcFolder = LEFT(lcFolder, LEN(lcFolder) - 1)
		ENDIF

		IF EMPTY(lcFolder) .OR. !DIRECTORY(lcFolder)
			RETURN .T.
		ENDIF

		TRY
			THIS.oFso.DeleteFolder(lcFolder, .T.)
		CATCH TO loException
			THIS.cLastError = THIS.cLastError + "RemoveFolder: " + lcFolder + " : " + loException.MESSAGE + FREPO_CRLF
		ENDTRY

		RETURN !DIRECTORY(lcFolder)

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Get the files of a folder and its subfolders
	*    Params: tcFolder     - folder to search
	*            tcExtensions - extensions with spaces, ex " PRG H " ;
	*                           (optional, all files when empty)
	*            toFiles      - collection to fill (internal, for the recursion)
	*   Returns: Collection - full paths of the files found
	*     Usage: loFiles = loRepo.GetFiles(lcTarget, " FXP BAK ")
	*      Note: Skips cSkipFolders
	*------------------------------------------------------------------------
	FUNCTION GetFiles(tcFolder, tcExtensions, toFiles) AS Collection

		LOCAL lcFolder, lnCount, lnI, lcName, lcExtensions
		LOCAL ARRAY laFiles[1]

		IF VARTYPE(toFiles) <> "O"
			toFiles = CREATEOBJECT("Collection")
		ENDIF
		lcFolder = ADDBS(tcFolder)
		lcExtensions = IIF(VARTYPE(tcExtensions) = "C", UPPER(tcExtensions), "")

		lnCount = ADIR(laFiles, lcFolder + "*.*", "DHS", 1)
		FOR lnI = 1 TO lnCount
			lcName = laFiles[lnI, 1]
			DO CASE
				CASE lcName == "." .OR. lcName == ".."
				CASE "D" $ laFiles[lnI, 5]
					IF !THIS.IsSkippedFolder(lcName)
						THIS.GetFiles(lcFolder + lcName, lcExtensions, toFiles)
					ENDIF
				CASE EMPTY(lcExtensions) .OR. " " + UPPER(JUSTEXT(lcName)) + " " $ lcExtensions
					toFiles.ADD(lcFolder + lcName)
			ENDCASE
		ENDFOR

		RETURN toFiles

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Add a text to replace in ReplaceText (case insensitive)
	*    Params: tcFind    - text to find
	*            tcReplace - replacement text
	*   Returns: None
	*     Usage: loRepo.AddReplacement("addons\template\", "addons\webai\")
	*      Note: Replacements run in the order they were added
	*------------------------------------------------------------------------
	FUNCTION AddReplacement(tcFind, tcReplace)

		LOCAL loPair
		loPair = CREATEOBJECT("Empty")
		ADDPROPERTY(loPair, "cFind", tcFind)
		ADDPROPERTY(loPair, "cReplace", tcReplace)
		THIS.oReplacements.ADD(loPair)

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Apply the replacements added with AddReplacement to a text
	*    Params: tcText - text or code
	*   Returns: String - the text with every replacement applied
	*------------------------------------------------------------------------
	FUNCTION ReplaceText(tcText) AS String

		LOCAL lcText, loPair
		lcText = tcText
		FOR EACH loPair IN THIS.oReplacements
			lcText = STRTRAN(lcText, loPair.cFind, loPair.cReplace, 1, -1, 1)
		ENDFOR
		RETURN lcText

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Apply the replacements to a text file (prg, h, md...)
	*    Params: tcFile - file to update
	*   Returns: Logical - .T. when the file was changed
	*------------------------------------------------------------------------
	FUNCTION ReplaceInFile(tcFile) AS Logical

		LOCAL lcText, lcNew, loException, llChanged

		TRY
			lcText = FILETOSTR(tcFile)
			lcNew = THIS.ReplaceText(lcText)
			IF !(lcNew == lcText)
				STRTOFILE(lcNew, tcFile)
				llChanged = .T.
			ENDIF
		CATCH TO loException
			THIS.cLastError = THIS.cLastError + "ReplaceInFile: " + tcFile + " : " + loException.MESSAGE + FREPO_CRLF
		ENDTRY

		RETURN llChanged

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Apply the replacements to the method code of a form or ;
	*            class library
	*    Params: tcFile  - scx or vcx file
	*            tcField - memo field to update (optional, default "methods")
	*   Returns: Numeric - number of objects changed, -1 on error
	*      Note: Opens the table exclusively: the form must be closed. ;
	*            Recompile the form (or rebuild the project) afterwards
	*------------------------------------------------------------------------
	FUNCTION ReplaceInTable(tcFile, tcField) AS Number

		LOCAL lnSelect, lnChanged, lcField, lcNew, loException
		lnSelect = SELECT()
		lnChanged = 0
		lcField = IIF(VARTYPE(tcField) = "C" .AND. !EMPTY(tcField), tcField, "methods")

		TRY
			USE (tcFile) IN 0 ALIAS _frepo EXCLUSIVE
			SELECT _frepo
			SCAN
				lcNew = THIS.ReplaceText(EVALUATE(lcField))
				IF !(lcNew == EVALUATE(lcField))
					REPLACE (lcField) WITH lcNew
					lnChanged = lnChanged + 1
				ENDIF
			ENDSCAN
		CATCH TO loException
			THIS.cLastError = THIS.cLastError + "ReplaceInTable: " + tcFile + " : " + loException.MESSAGE + FREPO_CRLF
			lnChanged = -1
		ENDTRY

		IF USED("_frepo")
			USE IN _frepo
		ENDIF
		SELECT (lnSelect)

		RETURN lnChanged

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Get the target name of a file or folder copied by CopyFolder
	*    Params: tcSourceFolder - folder of the source, with ending backslash
	*            tcName         - file or folder name without path
	*            tlFolder       - .T. for a folder
	*   Returns: String - target name, empty to skip the file or folder
	*      Note: Same name by default. Override it in a subclass to rename
	*------------------------------------------------------------------------
	FUNCTION GetTargetName(tcSourceFolder, tcName, tlFolder) AS String

		RETURN tcName

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Hook called by CopyFolder after each file copied
	*    Params: tcFrom - source file
	*            tcTo   - copied file
	*   Returns: None
	*      Note: Empty by default. Override it in a subclass
	*------------------------------------------------------------------------
	FUNCTION AfterCopyFile(tcFrom, tcTo)

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Check if a folder name is in cSkipFolders
	*    Params: tcName - folder name without path
	*   Returns: Logical - .T. when the folder is not copied
	*------------------------------------------------------------------------
	FUNCTION IsSkippedFolder(tcName) AS Logical

		RETURN " " + UPPER(tcName) + " " $ UPPER(THIS.cSkipFolders)

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Check if a file is in cSkipExtensions or cSkipFiles
	*    Params: tcName - file name without path
	*   Returns: Logical - .T. when the file is not copied
	*------------------------------------------------------------------------
	FUNCTION IsSkippedFile(tcName) AS Logical

		RETURN " " + UPPER(JUSTEXT(tcName)) + " " $ UPPER(THIS.cSkipExtensions) .OR. ;
			"|" + UPPER(tcName) + "|" $ UPPER(THIS.cSkipFiles)

	ENDFUNC

	FUNCTION GetTemporyName(tcExt,tlPath,tcFileName)
		
		tcFileName = IIF(!EMPTY(tcFileName),tcFileName,SYS(2015))

		IF tlPath
			RETURN ADDBS(SYS(2023))+ tcFileName+"."+tcExt
		ELSE
			RETURN tcFileName+"."+tcExt
		ENDIF 
	
	ENDFUNC

	* Backward compatibility
	PROCEDURE IsDir(tcDir)
		RETURN DIRECTORY(tcDir)
	ENDPROC

	* Backward compatibility
	PROCEDURE MkDir(tcDir)
		RETURN CreateFolder(tcDir)
	ENDPROC

	FUNCTION OpenDocument(tcFile,tcRun)
		
		IF FILE(tcFile)
			DECLARE INTEGER ShellExecute ;
					IN SHELL32.DLL ;
					INTEGER nWinHandle,;
					STRING cOperation,;   
					STRING cFileName,;
					STRING cParameters,;
					STRING cDirectory,;
					INTEGER nShowWindow
			IF !EMPTY(tcRun)
				RETURN ShellExecute(0,"open",tcRun,tcFile,"",1) 
				*-* Run /n &lcRun. &lcFileName.
			ELSE 
				RETURN ShellExecute(0,"Open",tcFile,"","",1)
			ENDIF 
		ELSE 
			THIS.cErrorMsg = ALLTRIM(tcFile) + " File not found"
			RETURN .F.
		ENDIF 
	
	ENDFUNC

ENDDEFINE
