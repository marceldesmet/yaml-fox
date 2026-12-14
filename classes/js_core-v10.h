*========================================================================
*      Class: Not a class but the constants of the v9 framework classes
*    Purpose: Cross-addon constants used by classes\bases-v10, ;
*             classes\models-v10 and classes\toolboxes-v10
*      Usage: #INCLUDE classes\js_core-v10.h   (resolved from the working directory)
*      Notes: Built 2026-10-08 by scanning the 57 prg files of the three folders.
*             Values copied from j_constant.h, DB_BUFOPTRECORD from FOXPRO.H.
*             Constants defined inside a prg (#DEFINE in the prg) are not repeated.
*             Each constant is guarded with #IFNDEF, so this file can be included
*             together with j_constant.h, FOXPRO.H or WCONNECT.H
*========================================================================
#IFNDEF JS_CORE_V9_H
#DEFINE JS_CORE_V9_H

*-- Errors
#IFNDEF JS_FATAL_ERROR
#DEFINE JS_FATAL_ERROR      -1                  && bases-v10\jsbases_messages.prg
#ENDIF

*-- TYPE() tags
#IFNDEF T_CHARACTER
#DEFINE T_CHARACTER         "C"                 && 5 files
#ENDIF
#IFNDEF T_NUMERIC
#DEFINE T_NUMERIC           "N"                 && 5 files
#ENDIF
#IFNDEF T_LOGICAL
#DEFINE T_LOGICAL           "L"                 && bases-v10\jsbases_env.prg
#ENDIF
#IFNDEF T_OBJECT
#DEFINE T_OBJECT            "O"                 && 3 files
#ENDIF
#IFNDEF T_UNDEFINED
#DEFINE T_UNDEFINED         "U"                 && bases-v10\jsbases_array.prg
#ENDIF

*-- Characters
#IFNDEF CR
#DEFINE CR                  CHR(13)
#ENDIF
#IFNDEF LF
#DEFINE LF                  CHR(10)
#ENDIF
#IFNDEF CRLF
#DEFINE CRLF                CR + LF             && 5 files
#ENDIF

*-- Observer events
#IFNDEF OBS_EVT_HANDLED_CE
#DEFINE OBS_EVT_HANDLED_CE  "Handled code error prediction"   && bases-v10\jsbases.prg
#ENDIF

*-- Cursor navigation return codes
#IFNDEF FILE_OK
#DEFINE FILE_OK             0                   && models-v10\Helpers\jsmodels_cursors_helper_navigation.prg
#ENDIF
#IFNDEF FILE_NORECORDS
#DEFINE FILE_NORECORDS      -4                  && models-v10\Helpers\jsmodels_cursors_helper_navigation.prg
#ENDIF

*-- AFIELDS() / VARTYPE() type tags (values from j_constant.h)
#IFNDEF AF_CURRENCY
#DEFINE AF_CURRENCY         "Y"                 && toolboxes-v10\jstoolbox.prg l_round
#ENDIF
#IFNDEF AF_NUMERIC
#DEFINE AF_NUMERIC          "N"                 && toolboxes-v10\jstoolbox.prg l_round
#ENDIF

*-- Month names, comma before and after every name (values from j_constant.h)
#IFNDEF MONTHNAMES_FR
#DEFINE MONTHNAMES_FR       ",Janvier,F&eacute;vrier,Mars,Avril,Mai,Juin,Juillet,Ao&ucirc;t,Septembre,Octobre,Novembre,D&eacute;cembre,"   && toolboxes-v10\jstoolbox.prg jjShortDate
#ENDIF
#IFNDEF MONTHNAMES_EN
#DEFINE MONTHNAMES_EN       ",January,February,March,April,May,June,July,August,September,October,November,December,"   && toolboxes-v10\jstoolbox.prg jjShortDate
#ENDIF
#IFNDEF MONTHNAMES_NL
#DEFINE MONTHNAMES_NL       ",Januari,Februari,Maart,April,Mei,Juni,Juli,Augustus,September,Oktober,November,December,"   && toolboxes-v10\jstoolbox.prg jjShortDate
#ENDIF

*-- Data modes of the data linked helpers (helpers-v10\jshtmlhelpers_data_*.prg)
#IFNDEF K_MODEL_DATAMODE
#DEFINE K_MODEL_DATAMODE    0                   && Business object (model with cAlias)
#ENDIF
#IFNDEF K_ARRAY_DATAMODE
#DEFINE K_ARRAY_DATAMODE    1                   && Array (aDataSource)
#ENDIF
#IFNDEF K_COLLECTION_DATAMODE
#DEFINE K_COLLECTION_DATAMODE 2                 && Collection of records or helpers
#ENDIF
#IFNDEF K_RECORD_DATAMODE
#DEFINE K_RECORD_DATAMODE   3                   && Empty object with properties
#ENDIF
#IFNDEF K_CURSOR_DATAMODE
#DEFINE K_CURSOR_DATAMODE   4                   && Cursor (alias)
#ENDIF

*-- Media styles (helpers-v10\jshtmlhelpers_data_records_media.prg, nStyle)
#IFNDEF NO_BODY_TITLE_ONLY_MEDIA
#DEFINE NO_BODY_TITLE_ONLY_MEDIA           1 && Image left, title and abstract
#ENDIF
#IFNDEF MOST_READ_MEDIA
#DEFINE MOST_READ_MEDIA                    2 && Most read card
#ENDIF
#IFNDEF STANDARD_MEDIA
#DEFINE STANDARD_MEDIA                     3 && Image above, title and abstract
#ENDIF
#IFNDEF PERSONNEL_MEDIA
#DEFINE PERSONNEL_MEDIA                    4 && Round picture of a person
#ENDIF
#IFNDEF LARGE_BLOG_LIST_MEDIA
#DEFINE LARGE_BLOG_LIST_MEDIA              5 && Large blog list with the body
#ENDIF
#IFNDEF BLOG_COMMENTS_MEDIA
#DEFINE BLOG_COMMENTS_MEDIA                6 && Comment
#ENDIF
#IFNDEF BLOG_STYLE_MEDIA
#DEFINE BLOG_STYLE_MEDIA                   7 && Blog list of a table panel
#ENDIF
#IFNDEF TIME_LINE_MEDIA
#DEFINE TIME_LINE_MEDIA                    8 && Time line
#ENDIF
#IFNDEF TITLE_ABSTRACT_MORE
#DEFINE TITLE_ABSTRACT_MORE                9 && Title and abstract
#ENDIF
#IFNDEF VIDEO_ONLY_MEDIA
#DEFINE VIDEO_ONLY_MEDIA                   10 && Video
#ENDIF
#IFNDEF MEDIA_SMALL_HORIZONTAL
#DEFINE MEDIA_SMALL_HORIZONTAL             11 && Card, image left
#ENDIF
#IFNDEF MEDIA_SMALL_VERTICAL
#DEFINE MEDIA_SMALL_VERTICAL               12 && Card, image on top
#ENDIF
#IFNDEF MEDIA_CAROUSSEL_CARD
#DEFINE MEDIA_CAROUSSEL_CARD               13 && Card, full image left
#ENDIF
#IFNDEF MEDIA_CAROUSSEL_TITLE_OVERLAY_CARD
#DEFINE MEDIA_CAROUSSEL_TITLE_OVERLAY_CARD 14 && Image only in a card
#ENDIF

*-- Admin record actions (helpers-v10\jshtmlhelpers_data_records.prg, admin.appl?ac=)
#IFNDEF HTML_ADD_RECORD
#DEFINE HTML_ADD_RECORD        "ad"
#ENDIF
#IFNDEF HTML_SAVE_RECORD
#DEFINE HTML_SAVE_RECORD       "sa"
#ENDIF
#IFNDEF HTML_EDIT_RECORD
#DEFINE HTML_EDIT_RECORD       "ed"
#ENDIF
#IFNDEF HTML_VIEW_RECORD
#DEFINE HTML_VIEW_RECORD       "ve"
#ENDIF
#IFNDEF HTML_TRANSLATE_RECORD
#DEFINE HTML_TRANSLATE_RECORD  "tr"
#ENDIF
#IFNDEF HTML_BROWSE_VIEW
#DEFINE HTML_BROWSE_VIEW       "br"
#ENDIF
#IFNDEF HTML_TOP_VIEW
#DEFINE HTML_TOP_VIEW          "bto"
#ENDIF
#IFNDEF HTML_SKIP_BAK_VIEW
#DEFINE HTML_SKIP_BAK_VIEW     "bskb"
#ENDIF
#IFNDEF HTML_SKIP_FOR_VIEW
#DEFINE HTML_SKIP_FOR_VIEW     "bskf"
#ENDIF
#IFNDEF HTML_BOTTOM_VIEW
#DEFINE HTML_BOTTOM_VIEW       "bbo"
#ENDIF

*-- From FOXPRO.H
#IFNDEF DB_BUFOPTRECORD
#DEFINE DB_BUFOPTRECORD     3                   && models-v10\Helpers\jsmodels_cursors_helper_navigation.prg
#ENDIF

*-- Used but defined nowhere in j_constant.h or the prg files (not checked in
*-- FOXPRO.H / WCONNECT.H): define them here once their value is known
* FIND_NOFIND_LOC   models-v10\Helpers\jsmodels_cursors_helper_find.prg line 201
* K_EUROPEAN        toolboxes-v10\jstools_translate_media.prg line 68
* K_EUROANSI        toolboxes-v10\jstools_translate_media.prg line 68

#ENDIF
