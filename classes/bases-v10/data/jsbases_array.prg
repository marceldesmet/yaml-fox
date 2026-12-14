#INCLUDE js_package.h


* Version 1.3.4
*========================================================================
*      Class: jsArray
*    Purpose: Lightweight two-dimensional array wrapper with push/pop and
*             per-column push levels to help build nested structures.
* Attributes: item - array : [nRows,nCols] underlying storage
*             nRow - numeric : current row index
*             nCol - numeric : current column index
*             aPushLevel - array : per-column push depth to support recursion
*      Usage: lo = CREATEOBJECT('jsArray')\n        lo.add('value')\n        lo.ncol = 3
*      Notes: Designed for simple data serialization and nested column handling
*========================================================================
DEFINE CLASS jsArray AS jscustom

	NAME = "jsArray"

	DIMENSION ITEM[1,1]
	ITEM[1,1] = .F.

	nRow = 1
	nCol = 1

	COUNT = 0
	nItemCount = 0

	* The current push row level in a column
	* To handle recursion and nested structures correctly, the size of the aPushLevel array should match the number of columns in the main array. This ensures
	* that each column can track its own depth level independently.
	DIMENSION aPushLevel[1]
	aPushLevel[1] = 1

	*  col1 [ row1 row2 row3 ]
	*  col2 [ row1 row2 row3 ]
	*  col3 [ row1 row2 row3 ]

	*------------------------------------------------------------------------
	*  Function: IsArray
	*    Params: None
	*    Assume: `item` underlying array is present
	*   Returns: Logical .T. if the underlying storage is an array, .F. otherwise
	*     Usage: IF THIS.IsArray() ...
	*      Note: Uses TYPE() to detect the presence of a array element
	*------------------------------------------------------------------------
	PROCEDURE IsArray()
		RETURN TYPE("This.item[1]") != T_UNDEFINED
	ENDPROC

	*------------------------------------------------------------------------
	*  Function: pushpair of value like for python  dic
	*    Params: tcKey - any: value to insert at current push position
	* 		     tvValue - any: value to insert at current push position
	*     Usage: THIS.pushpair(key,value)
	*------------------------------------------------------------------------
	FUNCTION PUSHPAIR(tcKey, tvValue)

		IF ALEN(THIS.ITEM) = 1
			* First time, dimension to 2 columns
			DIMENSION THIS.ITEM[1,2]
			THIS.ITEM[1,1] = tcKey
			THIS.ITEM[1,2] = tvValue
		ELSE
			lnRow = ALEN(THIS.ITEM,1) + 1
			DIMENSION THIS.ITEM[lnRow,2]
			THIS.ITEM[lnRow,1] = tcKey
			THIS.ITEM[lnRow,2] = tvValue
		ENDIF

	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: GetPairValue
	*    Params: tcKey - any: key to look up in the array
	*   Returns: Value associated with the key, or .NULL. if not found
	*     Usage: lnValue = THIS.GetPairValue(key)
	*------------------------------------------------------------------------
	FUNCTION GetPairValue(tcKey)
		LOCAL lnRow, lnRows
		lnRows = ALEN(THIS.ITEM,1)
		FOR lnRow = 1 TO lnRows
			IF THIS.ITEM[lnRow,1] = tcKey
				RETURN THIS.ITEM[lnRow,2]
			ENDIF
		ENDFOR
		RETURN .NULL.
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: push
	*    Params: tvItem - any: value or object to insert at current push position
	*    Assume: `nCol` is set to the desired column, `item` is dimensioned
	*   Returns: None
	*      Note: Respects per-column `aPushLevel` to handle nested push depth
	*------------------------------------------------------------------------
	FUNCTION PUSH(tvItem)
		THIS.nItemCount = THIS.nItemCount + 1
		* Set the current row to the last row in the column
		THIS.nRow = THIS.aPushLevel[THIS.nCol]
		IF VARTYPE(THIS.ITEM[THIS.nRow,THIS.nCol])=T_OBJECT
			THIS.nRow = THIS.nRow + 1
		ENDIF
		IF EMPTY(THIS.ITEM[THIS.nRow,THIS.nCol])
			THIS.ITEM[THIS.nRow,THIS.nCol] = tvItem
			THIS.aPushLevel[THIS.nCol] = THIS.nRow
			RETURN
		ENDIF
		THIS.nRow = THIS.nRow + 1
		THIS.ITEM[THIS.nRow,THIS.nCol] = tvItem
		THIS.aPushLevel[THIS.nCol] = THIS.nRow
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: nRow_assign (assign)
	*    Params: tnRow - numeric: new row index to set
	*    Assume: `item` array is present and may be re-dimensioned to fit
	*   Returns: None
	*     Usage: THIS.nRow = 5
	*      Note: Will re-dimension the array if tnRow > current number of rows
	*------------------------------------------------------------------------
	FUNCTION nRow_assign(tnRow)
		LOCAL lnRows,lnCols
		lnRows = ALEN(THIS.ITEM,1)
		IF tnRow > lnRows
			lnCols = ALEN(THIS.ITEM,2)
			DIMENSION THIS.ITEM[ tnRow, lnCols]
		ENDIF
		THIS.nRow = tnRow
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: GetArray
	*    Params: roArray - object: target array wrapper receiving the copy
	*    Assume: roArray has `item` property compatible with `acopy`
	*   Returns: None
	*     Usage: THIS.GetArray(loOther)
	*      Note: Copies internal `item` to another object's `item`
	*------------------------------------------------------------------------
	FUNCTION GetArray(roArray)
		ACOPY(THIS.ITEM,roArray.ITEM)
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: SetArray
	*    Params: roArray - object: source array wrapper giving the data
	*    Assume: roArray is a native array
	*   Returns: None
	*     Usage: THIS.SetArray(@laArray) passed as reference
	*      Note: Copies external array another to item
	*------------------------------------------------------------------------
	FUNCTION SetArray(roArray)
		EXTERNAL ARRAY roArray
		ACOPY(roArray,THIS.ITEM)
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: add
	*    Params: tvItem - any: value to add
	*    Assume: Wrapper around push for convenience
	*   Returns: None
	*     Usage: THIS.add('value')
	*      Note: Alias for `push()` to mimic collection API
	*------------------------------------------------------------------------
	FUNCTION ADD(tvItem)
		THIS.PUSH(tvItem)
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: ncol_assign (assign)
	*    Params: tnCol - numeric: new column index (target total columns)
	*    Assume: tnCol > 0
	*   Returns: None (adjusts array dimensions and push level tracking)
	*     Usage: THIS.nCol = 10
	*      Note: Only expands array; non-incremental values will re-dimension
	*------------------------------------------------------------------------
	FUNCTION ncol_assign(tnCol)

		* Check for valid parameters
		ASSERT PCOUNT() = 1 AND tnCol > 0

		* Only incremental
		IF tnCol > THIS.nCol

			LOCAL lnNewCols,lnI,lnII,laTemp,lnRows,lnCols

			lnRows = ALEN(THIS.ITEM,1)
			lnCols = ALEN(THIS.ITEM,2)

			DIMENSION laTemp[ lnRows, lnCols]

			* Copy the current array to laTemp[]
			= ACOPY( THIS.ITEM, laTemp )

			* Re-dimension our array
			DIMENSION THIS.ITEM[ lnRows, tnCol]

			* Initialize new columns to .NULL.
			FOR lnI = 1 TO lnRows
				FOR lnII = lnCols + 1 TO tnCol
					THIS.ITEM[lnI, lnII] = .F.			&& Foxpro don't ccept null value in arrays
				ENDFOR
			ENDFOR

			* Copy everything from the temporary array into the new array
			FOR lnI = 1 TO lnRows
				FOR lnII = 1 TO lnCols
					THIS.ITEM[lnI, lnII] = laTemp[lnI, lnII]
				ENDFOR
			ENDFOR

			* Set colum to the current / new column count
			THIS.nCol = ALEN(THIS.ITEM,2)
			THIS.nRow = 1
			DIMENSION THIS.aPushLevel[tnCol]
			THIS.aPushLevel[tnCol] = 1
		ELSE
			THIS.nCol = tnCol
		ENDIF
	ENDPROC


	*------------------------------------------------------------------------
	*  Function: Convert array to text
	*    Params: None
	*    Assume: `item` is a 2D array with stringable entries
	*   Returns: String - a CSV-like text representation of the array (rows separated by CRLF)
	*     Usage: lc = THIS.ArrayToText()
	*      Note: Uses TRANSFORM() to convert values before joining with commas
	*------------------------------------------------------------------------
	FUNCTION ArrayToText()
		LOCAL lcText, lnRows, lnCols, lnI, lnII, lcRow
		lcText = ""
		lnRows = ALEN(THIS.ITEM, 1)
		lnCols = ALEN(THIS.ITEM, 2)

		FOR lnI = 1 TO lnRows
			lcRow = ""
			FOR lnII = 1 TO lnCols
				lcRow = lcRow + TRANSFORM(THIS.ITEM[lnI, lnII])
				IF lnII < lnCols
					lcRow = lcRow + ","
				ENDIF
			ENDFOR
			lcText = lcText + lcRow + CRLF
		ENDFOR

		RETURN lcText
	ENDFUNC

	*------------------------------------------------------------------------
	*  Function: Count the number of elements in the array
	*    Params: None
	*   Returns: Integer - the total number of elements in the array
	*     Usage: lnCount = THIS.Count
	*------------------------------------------------------------------------
	FUNCTION Count_access
		RETURN ALEN(THIS.ITEM)
	ENDFUNC

	PROCEDURE paramlisttoarray(tcList,tcSeparator,raArray,tnColumn,tnRow)

		LOCAL 	lnCount,;
			lnArrayCol,;
			lnPos

		EXTERNAL ARRAY raArray

		lnCount = 0

		* Number of columns
		lnArrayCol = ALEN(raArray,2)
		lnArrayCol = IIF(VARTYPE(lnArrayCol)=="N" .AND. lnArrayCol > 0 ,lnArrayCol,1)

		* Columns to populate
		tnColumn = IIF(VARTYPE(tnColumn)#"N" .OR. tnColumn < 1 .OR. ;
			tnColumn > lnArrayCol,1,tnColumn)

		* Row to populate
		tnRow    = IIF(VARTYPE(tnRow)#"N" .OR. tnRow < 1 .OR. ;
			tnRow > ALEN(raArray,1),-1,tnRow)

		IF VARTYPE(tcSeparator) # "C" .OR. EMPTY(tcSeparator)
			tcSeparator = ","
		ENDIF

		IF VARTYPE(tcList)== "C" .AND. EMPTY(tcList)
			RETURN .F.
		ELSE
			IF ALLTRIM(tcList) == tcSeparator
				DIMENSION raArray[2,lnArrayCol]
				raArray[1,lnArrayCol]=""
				raArray[2,lnArrayCol]=""
				RETURN .F.
			ENDIF
		ENDIF

		DO WHILE !EMPTY(tcList)
			IF tcSeparator $ tcList
				lnCount = lnCount + 1
				IF tnRow = -1
					IF ALEN(raArray,2)>0
						DIMENSION raArray[lnCount,ALEN(raArray,2)]
					ELSE
						DIMENSION raArray[lnCount,1]
					ENDIF
					IF AT(tcSeparator, tcList) > 1
						raArray[lnCount,tnColumn] = LEFT(tcList, AT(tcSeparator, tcList) - 1)
					ELSE
						raArray[lnCount,tnColumn] = ""
					ENDIF
				ELSE
					IF ALEN(raArray,1)>0
						IF lnCount > ALEN(raArray,2)
							DIMENSION raArray[ALEN(raArray,1),lnCount]
						ENDIF
					ELSE
						IF lnCount > ALEN(raArray,2)
							DIMENSION raArray[1,lnCount]
						ENDIF
					ENDIF
					IF AT(tcSeparator, tcList) > 1
						raArray[tnRow,lnCount] = LEFT(tcList, AT(tcSeparator, tcList) - 1)
					ELSE
						raArray[tnRow,lnCount] = ""
					ENDIF
				ENDIF
				lnPos = AT(tcSeparator, tcList) + LEN(tcSeparator)
				IF lnPos <= LEN(tcList)
					tcList = SUBSTR(tcList,lnPos)
				ELSE
					tcList = ""
				ENDIF
			ELSE
				IF !EMPTY( tcList)
					llNoEnd = .F.
					lnCount = lnCount + 1
					IF tnRow = -1
						IF ALEN(raArray,2)>0
							DIMENSION raArray[lnCount,ALEN(raArray,2)]
						ELSE
							DIMENSION raArray[lnCount,1]
						ENDIF
						raArray[lnCount,tnColumn] = ALLTRIM(tcList)
						tcList=""
					ELSE
						IF ALEN(raArray,1)>0
							DIMENSION raArray[ALEN(raArray,1),lnCount]
						ELSE
							DIMENSION raArray[1,lnCount]
						ENDIF
						raArray[tnRow,lnCount] = ALLTRIM(tcList)
						tcList=""
					ENDIF
				ENDIF
			ENDIF
		ENDDO

		RETURN .T.
	ENDPROC


ENDDEFINE

*========================================================================
* jsCleanArray is array wrapepr for json-fox
* It is used to store data in array format
* and then convert it to json
* There are a lot of hidden properties and methods
* because the serialization is done by json-fox
* See "+GA" in json-fox stringify method
* jsCleanArray is a specialized version of jsParseArray that hides certain methods and 
* properties to provide a cleaner interface for array in debuger ( not used yet ).
*========================================================================
DEFINE CLASS jsCleanArray AS jsParseArray
	HIDDEN ADD

	HIDDEN PUSH
	HIDDEN nRow
	HIDDEN nCol
	HIDDEN aPushLevel

ENDDEFINE

DEFINE CLASS jsParseArray AS jsArray

	* exposed property
	DIMENSION ITEM[1,1]

	PROTECTED PUSH
	PROTECTED nRow
	PROTECTED aPushLevel

	* hidden properties
	HIDDEN NAME
	HIDDEN CLASSLIBRARY
	HIDDEN ADDOBJECT
	HIDDEN BASECLASS
	HIDDEN CLASS
	HIDDEN ADDPROPERTY
	HIDDEN WRITEMETHOD
	HIDDEN WRITEEXPRESSION
	HIDDEN WIDTH
	HIDDEN WHATSTHISHELPID
	HIDDEN TAG
	HIDDEN SHOWWHATSTHIS
	HIDDEN SAVEASCLASS
	HIDDEN RESETTODEFAULT
	HIDDEN REMOVEOBJECT
	HIDDEN READMETHOD
	HIDDEN READEXPRESSION
	HIDDEN PICTURE
	HIDDEN PARENTCLASS
	HIDDEN PARENT
	HIDDEN OBJECTS
	HIDDEN NEWOBJECT
	HIDDEN INIT
	HIDDEN HELPCONTEXTID
	HIDDEN HEIGHT
	HIDDEN ERROR
	HIDDEN DESTROY
	HIDDEN CONTROLS
	HIDDEN CONTROLCOUNT
	HIDDEN COMMENT
	HIDDEN CLONEOBJECT
	HIDDEN TOP
	HIDDEN LEFT
	HIDDEN lSendError
	HIDDEN oObserver
	HIDDEN nError
	HIDDEN lError
	HIDDEN cErrorMsg
	HIDDEN cErrorMethod
	HIDDEN getarray
	HIDDEN isarray
	HIDDEN cName

ENDDEFINE

