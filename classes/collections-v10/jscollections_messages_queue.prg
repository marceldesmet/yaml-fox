#INCLUDE js_package.h

* Version 1.3.2.

* A simple message queue to store messages during the process
* Can be used for logging or user messages
* Messages can be categorized to allow filtering
* Messages can be distributed to clients (observers) that have subsribed to the queue
* Messages can be read and cleared by event or all
* This class is a collection of message objects used in every object to store errors or user messages
* By default error is not a event with subscription AddError can be easily sub
DEFINE CLASS jsmessageQueue AS jsErrorMessageQueue

	* oClients = .null.      && store the clients's informations when they subsribe to the observer
	* This collection is used to store the clients, Client 0 is the main client that receive all events
	*
	oEvents = .NULL.          			&& Current message object ( message are the events to distribute to the clients )
	cEventCollector = "jsCollection"    && Collection class to use to store messages

	oClient = .NULL.              		&& Collection of clients subscribed to the observer
	cClientCollector = "jsCollection"  	&& Collection class to use to store clients

	* Optional UI object for logging messages and activity ( if logmode is .T. ) to a visual component
	oEventHandlingLogUi = .NULL.        && Optional UI object for logging messages to a visual component

	cDefaultEvent = "MSG"  			    && Default event name to send to clients when a new message is added
	lActivityLogMode = .T.				&& Logging Event and client activity
	lAutoTrash = .T.
	lPublishCodeError = .F.

	FUNCTION INIT()
		DODEFAULT()
		THIS.oEvents = CREATEOBJECT(THIS.cEventCollector)
		THIS.oClient = CREATEOBJECT(THIS.cClientCollector)
		RETURN .T.
	ENDFUNC

	FUNCTION MakeMessage(tcMessage, tcevent)
		tcevent = IIF(VARTYPE(tcevent)#"C", THIS.cDefaultEvent, tcevent)
		LOCAL loMessage
		loMessage = THIS.MakeObject("MSG")
		loMessage.ID = THIS.UniqueId()
		loMessage.EVENT = ALLTRIM(UPPER(tcevent))
		loMessage.DATA = tcMessage
		RETURN loMessage
	ENDFUNC

	* STEP 2: Receive event from publisher and distribute to clients
	*------------------------------------------------------------------------------
	* Function: OnEvent
	* Purpose : Implements the Observer pattern by receiving events from a publisher,
	*           processing the event data, and distributing the event to registered clients.
	* Parameters:
	*   tvEventData  - The event data, can be an object or character string.
	*   tcEventName  - The name of the event being triggered.
	*   toPublisher  - Reference to the publisher object that triggered the event.
	* Behavior:
	*   - Processes the event data based on its type.
	*   - Creates a message object if event data is a character string.
	*   - Adds the message to the internal message queue.
	*   - Calls the default event handler.
	*   - Iterates through all registered clients and invokes their HandleEvent method
	*     if they are subscribed to the event or to all events.
	* Returns:
	*   .T. (True) to indicate successful event handling.
	*------------------------------------------------------------------------------
	FUNCTION OnEvent(tvEventData, tcEventName, toPublisher, tlDelayDistribution)
		LOCAL lnI, loClient, loMessage, lcClientKey, lnStartTime, lnEndTime

		* Forma and add message to the queue
		lcEventKey = THIS.HandleEvent(tvEventData, tcEventName, toPublisher)

		* Distribute messages to clients unless delayed distribution is requested
		IF tlDelayDistribution = .F.
			THIS.Distribute(tvEventData, tcEventName, toPublisher,lcEventKey)
		ENDIF

		RETURN .T.
	ENDFUNC

	* tnDelay, tnPriority not implemented here will be in child class
	* First child will be a generic observer for web applications
	FUNCTION Subscribe(toRef, tcEvent, tnDelay, tnPriority, tlLogExecution, tcAlias)
		LOCAL loClient

		tcEvent = IIF(VARTYPE(tcEvent)#"C", "", tcEvent)
		tnDelay = IIF(VARTYPE(tnDelay)#"N", 0, tnDelay)
		tnPriority = IIF(VARTYPE(tnPriority)#"N", 0, tnPriority)
		tlLogExecution = IIF(VARTYPE(tlLogExecution)#"L", .F., tlLogExecution)
		tcAlias = IIF(VARTYPE(tcAlias)#"C",IIF(PEMSTATUS(toRef,"Name",5),toRef.NAME,"?"), tcAlias)

		* Only toRef is mandatory
		IF VARTYPE(toRef)#"O"										&&  .OR. EMPTY(tcMethode) we have default method handeling
			RETURN -1
		ENDIF

		* Create client object
		loClient = THIS.MakeObject("OBS_CLI")
		loClient.ref = toRef
		loClient.met = "HandleEvent"								&& Syntax with dynamic Method to call on event
		loClient.EVENT = IIF(EMPTY(tcEvent), "", UPPER(ALLTRIM(tcEvent)))	&& Event category to receive
		loClient.dly = IIF(EMPTY(tnDelay), 0, tnDelay)
		loClient.prior = IIF(EMPTY(tnPriority), 0, tnPriority)
		* Return the status of execution to the subscriber
		loClient.lLogExec = tlLogExecution
		loClient.KEY = THIS.UniqueId()
		loClient.ALIAS = tcAlias

		* Add to collection of clients
		THIS.oClient.ADD(loClient, loClient.KEY)

		IF THIS.lActivityLogMode
			* Log subscription
			LOCAL lcMessage
			lcMessage = [SUBSCRIBE: Client '] + loClient.KEY + [' subscribed to event '] + ;
			IIF(EMPTY(loClient.EVENT),"All events",loClient.EVENT) + ;
			[' | Logging: ] + ;
			IIF(loClient.lLogExec, "ON", "OFF")

			LOCAL loLogMessage
			loLogMessage = THIS.MakeMessage(lcMessage, "SUBSCRIPTION")
			THIS.ActivityLog(loLogMessage)
		ENDIF
		RETURN loClient.KEY
	ENDFUNC

	* Add message to the queue
	FUNCTION HandleEvent(tvEventData, tcEventName, toPublisher)

		* Don't handle publisher object no feedback is needed for now
		* Just handle string messages in the default client

		LOCAL loMessage

		DO CASE
			CASE VARTYPE(tvEventData)=="O"
				loMessage = THIS.MakeMessage("Don't handle object for now", "Error")
			CASE VARTYPE(tvEventData)=="C"
				loMessage = THIS.MakeMessage(tvEventData, tcEventName)
			OTHERWISE
				loMessage = THIS.MakeMessage("Unsupported event data type", "Error")
		ENDCASE

		THIS.oEvents.ADD(loMessage, loMessage.ID)

		* Forward every event to oEventHandlingLogUi, independent of subscribed clients
		THIS.ActivityLog(loMessage)

		RETURN loMessage.ID

	ENDFUNC

	* Unsubscribe a client from the observer
	* tcClient : Client subscription key to unsubscribe
	FUNCTION UnSubscribe(tcClient)
		LOCAL lcClientKey

		* Get client key
		IF VARTYPE(tcClient) = "C"
			lcClientKey = tcClient
		ELSE
			RETURN .F.
		ENDIF
		* Only remove if client exists
		IF THIS.oClient.GETKEY(lcClientKey) > 0
			THIS.oClient.REMOVE(lcClientKey)
		ENDIF
		RETURN .T.
	ENDFUNC

	* Distribute messages to clients
	FUNCTION Distribute(tvEventData, tcEventName, toPublisher, tcEventKey)

		* Distribute to registered clients with logging
		FOR lnI = 1 TO THIS.oClient.COUNT
			loClient = THIS.oClient.ITEM(lnI)

			* Check if client should receive this event
			IF ( loClient.EVENT == tcEventName ) .OR.  EMPTY(loClient.EVENT) 

				lcClientKey = loClient.KEY

				* Log start of client handling
				IF loClient.lLogExec
					lnStartTime = SECONDS()
					THIS.LogClientStart(lcClientKey, tcEventName, tvEventData)
				ENDIF

				* Call generic HandleEvent if no specific method
				IF VARTYPE(loClient.ref) = "O" .AND. PEMSTATUS(loClient.ref, "HandleEvent", 5)
					* loClient.ref.HandleEvent(tcEventKey,tvEventData, tcEventName, toPublisher)
					* Publisher is no more passed to allow client to call back if needed
					loClient.ref.HandleEvent(tcEventKey,tvEventData, tcEventName, THIS)
				ENDIF

				* Log successful completion
				IF loClient.lLogExec
					lnEndTime = SECONDS()
					THIS.LogClientEnd(lcClientKey, tcEventName, .T., lnEndTime - lnStartTime)
				ENDIF

			ENDIF
		ENDFOR

		IF THIS.lAutoTrash
			THIS.Trash(tcEventKey)
		ENDIF

	ENDFUNC

	FUNCTION Trash(tcEventKey)
		THIS.oEvents.REMOVE(tcEventKey)
	ENDFUNC

	* Clear messages from the queue
	* If tcevent is specified only messages of that event are cleared
	FUNCTION CLEAR(tcevent)
		LOCAL lnI, loMessage
		tcEvent = IIF(VARTYPE(tcevent) = "C", UPPER(ALLTRIM(tcevent)), "")
		IF EMPTY(tcevent)
			FOR lnI = THIS.oEvents.COUNT TO 1 STEP -1
				THIS.oEvents.REMOVE(lnI)
			ENDFOR
		ELSE
			FOR lnI = THIS.oEvents.COUNT TO 1 STEP -1
				loMessage = THIS.oEvents.ITEM(lnI)
				IF loMessage.EVENT == tcevent
					THIS.oEvents.REMOVE(lnI)
				ENDIF
			ENDFOR
		ENDIF
	ENDFUNC

	* Get all messages as a single string for all or specific event
	* If tcevent is specified only messages of that event are returned
	FUNCTION GetLog(tlPrintToConsole,tcevent)
		RETURN THIS.READ(tlPrintToConsole,tcevent)
	ENDFUNC

	* Put all messages in a single string and optionally print to console
	* If event is specified only messages of that event are returned
	* If format is specified, the messages are return in a data format ( Json ....)
	FUNCTION READ(tlPrintToConsole,tcevent,tnFormat)

		LOCAL lnI, lvMessage,lcMessages
		tcevent = IIF(VARTYPE(tcevent) = "C", tcevent, "")
		lcmessages = ""
		FOR lnI = 1 TO THIS.oEvents.COUNT
			lvMessage = THIS.oEvents.ITEM(lnI)
			DO CASE
				CASE  VARTYPE(lvMessage) = "O"
					loMessage = lvMessage
					lcLineMessage = loMessage.EVENT  + " - " + loMessage.DATA
				CASE VARTYPE(lvMessage) = "C"
					lcLineMessage = lvMessage
				OTHERWISE
					lcLineMessage = ALLTRIM(TRANSFORM(lvMessage))
			ENDCASE
			IF tlPrintToConsole
				? lcLineMessage
			ENDIF
			lcMessages = lcMessages + lcLineMessage + CRLF
		ENDFOR
		RETURN lcMessages

	ENDFUNC

	* Create a basic object structure
	FUNCTION MakeObject(tcClass)
		LOCAL loObj
		loObj= CREATE("EMPTY")
		DO CASE
			CASE UPPER(tcClass) = "OBS_CLI"
				ADDPROPERTY(loObj,"event","")           && Events categoryto receive
				ADDPROPERTY(loObj,"ref",.NULL.)         && Client object reference
				ADDPROPERTY(loObj,"alias","")           && Client alias name
				ADDPROPERTY(loObj,"met","")             && Method to call
				ADDPROPERTY(loObj,"key","")             && Client identifier
				ADDPROPERTY(loObj,"dly",0)              && Delay before processing event
				ADDPROPERTY(loObj,"prior",0)            && Priority of the client
				ADDPROPERTY(loObj,"lLogExec",.F.)  		&& Enable execution logging
				ADDPROPERTY(loObj,"nStartTime",0)       && Execution start time
				ADDPROPERTY(loObj,"nEndTime",0)         && Execution end time

			CASE UPPER(tcClass) = "MSG"
				ADDPROPERTY(loObj,"id","")				&& Message identifier
				ADDPROPERTY(loObj,"event","")			&& Event category to distribute
				ADDPROPERTY(loObj,"data","")			&& Message data

			CASE UPPER(tcClass) = "ERROR"
				ADDPROPERTY(loObj,"data","")			&& Message data

		ENDCASE
		RETURN loObj
	ENDFUNC

	*--------------------------------------------------------------------------
	* Log start of client event handling
	*--------------------------------------------------------------------------
	FUNCTION LogClientStart(tcClientKey, tcEventName, tvEventData)
		LOCAL lcMessage, lcEventData

		* Only log if lActivityLogMode is enabled
		IF !THIS.lActivityLogMode
			RETURN
		ENDIF

		* Format event data for logging
		DO CASE
			CASE VARTYPE(tvEventData) = "C"
				lcEventData = LEFT(tvEventData, 128) + " ..."  && Truncate long messages
			CASE VARTYPE(tvEventData) = "O"
				lcEventData = "[Object]"
			OTHERWISE
				lcEventData = TRANSFORM(tvEventData)
		ENDCASE

		lcMessage = "START: Client '" + tcClientKey + "' handling event '" + tcEventName + "' | Data: " + lcEventData

		* Log to UI via ActivityLog (sends to oEventHandlingLogUi if set)
		LOCAL loLogMessage
		loLogMessage = THIS.MakeMessage(lcMessage, "CLIENT_START")
		THIS.ActivityLog(loLogMessage)

	ENDFUNC

	*--------------------------------------------------------------------------
	* Log end of client event handling
	*--------------------------------------------------------------------------
	FUNCTION LogClientEnd(tcClientKey, tcEventName, tlSuccess, tnDuration, tcError)
		LOCAL lcMessage, lcStatus, lcDurationStr

		* Only log if lActivityLogMode is enabled
		IF !THIS.lActivityLogMode
			RETURN
		ENDIF

		lcStatus = IIF(tlSuccess, "SUCCESS", "ERROR")
		lcDurationStr = TRANSFORM(tnDuration * 1000, "999,999.99") + "ms"  && Convert to milliseconds

		lcMessage = "END: Client '" + tcClientKey + "' " + lcStatus + " | Event: '" + tcEventName + "' | Duration: " + lcDurationStr

		IF NOT tlSuccess AND NOT EMPTY(tcError)
			lcMessage = lcMessage + " | Error: " + tcError
		ENDIF

		* Log to UI via ActivityLog (sends to oEventHandlingLogUi if set)
		LOCAL loLogMessage
		loLogMessage = THIS.MakeMessage(lcMessage, "CLIENT_END")
		THIS.ActivityLog(loLogMessage,lcStatus,tnDuration)

	ENDFUNC

	*--------------------------------------------------------------------------
	* Activity Log - Send activity logs to UI if enabled (lActivityLogMode = .T.)
	* Activity logs are NOT added to oEvents (that's for messages to distribute)
	* Activity logs go directly to oEventHandlingLogUi if set
	*--------------------------------------------------------------------------
	FUNCTION activityLog(toLogMessage,tcStatus,tnDuration)
		IF VARTYPE(THIS.oEventHandlingLogUi) = "O" .AND. PEMSTATUS(THIS.oEventHandlingLogUi, "HandleEvent", 5)
			IF VARTYPE(tcStatus)=="C" .AND. tcStatus = "SUCCESS"
				* Display duration of the event handling
				* We are in a sync process so just send duration
				* If we were in an async process we would need to implement a different mechanism
				THIS.oEventHandlingLogUi.HandleEvent(tnDuration)
			ELSE
				THIS.oEventHandlingLogUi.HandleEvent(toLogMessage)
			ENDIF
		ENDIF
	ENDFUNC

ENDDEFINE


*--------------------------------------------------------------------------
* Publisher Interface - Implement this to publish events
*--------------------------------------------------------------------------
DEFINE CLASS IPublisher AS jscustom

	*--------------------------------------------------------------------------
	* Publish event to observers
	* This method sends events to the observer which then distributes
	* to all subscribed clients
	*--------------------------------------------------------------------------
	FUNCTION PublishEvent(tcEventName, tvEventData)
		* Check if observer is available
		IF VARTYPE(THIS.oObserver) = "O"
			* Call observer's OnEvent method
			THIS.oObserver.OnEvent(tvEventData, tcEventName, THIS)
			RETURN .T.
		ENDIF
		RETURN .F.
	ENDFUNC

ENDDEFINE

*--------------------------------------------------------------------------
* Subscriber Interface - Implement this to subscribe to events
*--------------------------------------------------------------------------
DEFINE CLASS ISubscriber AS jscustom

	*--------------------------------------------------------------------------
	* Receive event from publisher - MUST IMPLEMENT
	*--------------------------------------------------------------------------
	FUNCTION HandleEvent(tcEventName, tvEventData, toPublisher)
		ERROR "HandleEvent method must be implemented by Subscriber class"
	ENDFUNC

ENDDEFINE
