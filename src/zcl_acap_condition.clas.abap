"! Preconditions of a request (If-Match, If-None-Match, If-Unmodified-Since) and HTTP dates
CLASS zcl_acap_condition DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    TYPES:
      BEGIN OF ty_request,
        if_match            TYPE string,
        if_none_match       TYPE string,
        if_unmodified_since TYPE string,
      END OF ty_request.

    "! 412 when a precondition does not hold.
    "! exists: the target is there; tag: its ETag, empty if it has none; changed: when it last changed, 14 digits or empty.
    "! If-None-Match is for writes here: a read answers 304 instead, so it leaves it out.
    CLASS-METHODS check
      IMPORTING conditions TYPE ty_request
                exists     TYPE abap_bool
                tag        TYPE string OPTIONAL
                changed    TYPE string OPTIONAL
      RAISING   zcx_axp_http_error.

    "! True when an If-Match or If-None-Match value names the tag, or is *
    CLASS-METHODS matches_tag
      IMPORTING header        TYPE string
                tag           TYPE string
      RETURNING VALUE(result) TYPE abap_bool.

    "! ETag of a whole document, from its text; empty if it cannot be worked out
    CLASS-METHODS tag_of_text
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE string.

    "! The @changedat value of a row as YYYYMMDDhhmmss; empty if the entity has none or it is not set
    CLASS-METHODS changed_of
      IMPORTING field         TYPE string
                row           TYPE any
      RETURNING VALUE(result) TYPE string.

    "! YYYYMMDDhhmmss as an HTTP date: Sun, 06 Nov 1994 08:49:37 GMT; empty for empty
    CLASS-METHODS http_date
      IMPORTING digits        TYPE string
      RETURNING VALUE(result) TYPE string.

    "! An HTTP date as YYYYMMDDhhmmss; empty if it is not one (the header is then ignored)
    CLASS-METHODS parse_date
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE string.

  PRIVATE SECTION.
    CONSTANTS months TYPE string VALUE `JanFebMarAprMayJunJulAugSepOctNovDec`.
    CONSTANTS weekdays TYPE string VALUE `MonTueWedThuFriSatSun`.
ENDCLASS.



CLASS zcl_acap_condition IMPLEMENTATION.

  METHOD check.
    DATA(failed) = ``.
    IF conditions-if_match IS NOT INITIAL.
      " If-Match wins over If-Unmodified-Since
      IF exists = abap_false.
        failed = `There is no entity that If-Match could match`.
      ELSEIF matches_tag( header = conditions-if_match tag = tag ) = abap_false.
        failed = `The entity changed since you read it; read it again`.
      ENDIF.
    ELSEIF conditions-if_unmodified_since IS NOT INITIAL AND exists = abap_true AND changed IS NOT INITIAL.
      DATA(since) = parse_date( conditions-if_unmodified_since ).
      IF since IS NOT INITIAL AND changed > since.
        failed = `The entity changed after the time of If-Unmodified-Since`.
      ENDIF.
    ENDIF.
    IF failed IS INITIAL AND conditions-if_none_match IS NOT INITIAL AND exists = abap_true
        AND matches_tag( header = conditions-if_none_match tag = tag ) = abap_true.
      failed = `The entity exists, and If-None-Match says it must not`.
    ENDIF.
    IF failed IS NOT INITIAL.
      RAISE EXCEPTION NEW zcx_axp_http_error( status  = 412
                                              code    = `PRECONDITION_FAILED`
                                              message = failed ).
    ENDIF.
  ENDMETHOD.


  METHOD matches_tag.
    result = xsdbool( condense( header ) = `*` OR ( tag IS NOT INITIAL AND find( val = header sub = tag ) >= 0 ) ).
  ENDMETHOD.


  METHOD tag_of_text.
    TRY.
        cl_abap_message_digest=>calculate_hash_for_char( EXPORTING if_algorithm  = `SHA256`
                                                                   if_data       = text
                                                         IMPORTING ef_hashstring = DATA(hash) ).
        " weak: a proxy may compress the document on its way
        result = |W/"{ to_lower( hash ) }"|.
      CATCH cx_abap_message_digest.
        " without a tag the client gets the document every time
        CLEAR result.
    ENDTRY.
  ENDMETHOD.


  METHOD changed_of.
    IF field IS INITIAL.
      RETURN.
    ENDIF.
    ASSIGN COMPONENT field OF STRUCTURE row TO FIELD-SYMBOL(<value>).
    IF sy-subrc <> 0 OR <value> IS INITIAL.
      RETURN.
    ENDIF.
    DATA(all) = replace( val = |{ <value> }| pcre = `[^0-9]` with = `` occ = 0 ).
    IF strlen( all ) >= 14.
      result = substring( val = all len = 14 ).
    ENDIF.
  ENDMETHOD.


  METHOD http_date.
    IF strlen( digits ) < 14.
      RETURN.
    ENDIF.
    DATA day TYPE d.
    DATA monday TYPE d VALUE '19000101'.
    day = substring( val = digits len = 8 ).
    DATA(weekday) = ( day - monday ) MOD 7.
    DATA(month) = CONV i( substring( val = digits off = 4 len = 2 ) ).
    result = |{ substring( val = weekdays off = weekday * 3 len = 3 ) }, { substring( val = digits off = 6 len = 2 ) } |
          && |{ substring( val = months off = ( month - 1 ) * 3 len = 3 ) } { substring( val = digits len = 4 ) } |
          && |{ substring( val = digits off = 8 len = 2 ) }:{ substring( val = digits off = 10 len = 2 ) }:|
          && |{ substring( val = digits off = 12 len = 2 ) } GMT|.
  ENDMETHOD.


  METHOD parse_date.
    DATA(value) = condense( text ).
    " \x20: these patterns ignore a literal space
    IF NOT matches( val = value
                    pcre = `(Mon|Tue|Wed|Thu|Fri|Sat|Sun),\x20[0-9]{2}\x20(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)`
                        && `\x20[0-9]{4}\x20[0-9]{2}:[0-9]{2}:[0-9]{2}\x20GMT` ).
      RETURN.
    ENDIF.
    DATA(month) = find( val = months sub = substring( val = value off = 8 len = 3 ) ) / 3 + 1.
    result = substring( val = value off = 12 len = 4 ) && |{ month WIDTH = 2 ALIGN = RIGHT PAD = '0' }|
          && substring( val = value off = 5 len = 2 ) && substring( val = value off = 17 len = 2 )
          && substring( val = value off = 20 len = 2 ) && substring( val = value off = 23 len = 2 ).
  ENDMETHOD.

ENDCLASS.
