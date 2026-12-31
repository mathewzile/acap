"! Numbers from a number range object (NROB) and its interval. A number that was drawn is gone, also when
"! the request is refused afterwards: gaps are normal.
CLASS zcl_acap_numbers DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_acap_numbers.
ENDCLASS.



CLASS zcl_acap_numbers IMPLEMENTATION.

  METHOD zif_acap_numbers~next.
    TRY.
        cl_numberrange_runtime=>number_get( EXPORTING nr_range_nr = CONV #( interval )
                                                      object      = CONV #( to_upper( object ) )
                                                      subobject   = CONV #( subobject )
                                            IMPORTING number      = DATA(number)
                                                      returncode  = DATA(returncode) ).
      CATCH cx_nr_object_not_found cx_number_ranges INTO DATA(error).
        RAISE EXCEPTION zcx_axp_http_error=>internal( message = |No number from { object } { interval }: { error->get_text( ) }| ).
    ENDTRY.
    " 3: the interval has no number left
    IF returncode = '3'.
      RAISE EXCEPTION zcx_axp_http_error=>internal( message = |The number range { object } { interval } is used up| ).
    ENDIF.
    result = |{ number }|.
  ENDMETHOD.

ENDCLASS.
