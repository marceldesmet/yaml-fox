#INCLUDE js_package.h

* Version 1.3.2

*========================================================================
*      Class: jsfactory
*    Purpose: A simple factory that creates model/other objects and optionally
*             stores them in the factory collection for reuse.
* Attributes: lAddObjecttoCollection - (.T./.F.) add created objects to factory
*      Usage: loFactory = CREATEOBJECT('jsfactory')\n        loUser = loFactory.Make('users','jUserModel')
*      Notes: Minimal convenience wrapper around CREATEOBJECT with optional collection
*             Sub classes could use more specific method naming  MakeModel CreateModel
*             but purpose is the same				
*========================================================================
DEFINE CLASS jsfactory AS jscollection

	lAddObjecttoCollection = .T.

	*------------------------------------------------------------------------
	*  Function: MAKE
	*    Params: tcName       - string: logical name used in the factory (e.g., 'users')
	*            tcClassName  - string: class name to instantiate (optional; defaults to tcName)
	*            tvParms      - any: parameter passed to CREATEOBJECT (optional)
	*            tlNewInstance - logical: force new instance even if factory has one
	*    Assume: Factory may hold cached instances; CREATEOBJECT should succeed
	*   Returns: Object - new or cached object reference, or .NULL. on failure
	*     Usage: loUser = THIS.MAKE('users','jUserModel', oParms, .F.)
	*      Note: Adds object to collection if `lAddObjecttoCollection` is true
	*------------------------------------------------------------------------
	PROCEDURE MAKE(tcName,tcClassName,tvParms,tlNewInstance)

		LOCAL loObject,;
		lcClass

		loObject = .NULL.

		DO CASE
			CASE VARTYPE(tcName) = "C"
				IF tlNewInstance .OR. THIS.GETKEY(LOWER(tcName)) = 0
					loObject =  THIS.CREATE(tcName,tcClassName,tvParms)
					IF VARTYPE(loObject)="O"
						* Save the factory name to create new instance of the same model
						IF THIS.lAddObjecttoCollection .AND. !loObject.lUnPersistentModel
							THIS.ADD(loObject,LOWER(tcName))
						ENDIF
						RETURN loObject
					ELSE
						RETURN .NULL.
					ENDIF
				ELSE
					loObject =  THIS.CREATE(tcName,tcClassName,tvParms)
					RETURN loObject
				ENDIF
		ENDCASE
		RETURN .NULL.

	ENDPROC

	*------------------------------------------------------------------------
	*  Function: CREATE
	*    Params: tcName      - string: logical name used by factory
	*            tcClassName - string: class name to instantiate
	*            tvParms     - any: optional constructor parameters
	*    Assume: class name exists and CREATEOBJECT is available
	*   Returns: Object - instance of `tcClassName` with Name set to `tcName`
	*     Usage: loObj = THIS.CREATE('order','jOrderModel', toParms)
	*      Note: This is a thin wrapper around CREATEOBJECT that sets Name. ;
	*            Name must be a valid VFP name (letter or _, then letters, ;
	*            digits or _): otherwise the object keeps its class name
	*------------------------------------------------------------------------
	PROCEDURE CREATE(tcName,tcClassName,tvParms)
		LOCAL loObject
		* To do parse Json and return the object
		IF EMPTY(tcClassName)
			tcClassName = tcName
		ENDIF
		IF !EMPTY(tvParms)

			loObject = CREATEOBJECT(tcClassName,tvParms)

		ELSE

			loObject = CREATEOBJECT(tcClassName)

		ENDIF
		* Setting an invalid Name raises error 1575 "Object name is invalid"
		IF VARTYPE(tcName) == "C" .AND. !EMPTY(tcName) .AND. LEN(tcName) <= 128 ;
				.AND. (ISALPHA(tcName) .OR. LEFT(tcName, 1) == "_") ;
				.AND. LEN(CHRTRAN(UPPER(tcName), "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_", "")) = 0
			loObject.Name = tcName
		ENDIF
		RETURN loObject
	ENDPROC

ENDDEFINE
