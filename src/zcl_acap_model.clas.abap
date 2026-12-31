CLASS zcl_acap_model DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! Joins what the declaration says with the fields of each table entity and checks both
    CLASS-METHODS build
      IMPORTING declaration   TYPE zif_acap_model=>ty_declaration
                reader        TYPE REF TO zif_acap_meta_reader
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_service
      RAISING   zcx_acap_declaration.

    "! order_id becomes orderId
    CLASS-METHODS camel
      IMPORTING name          TYPE string
      RETURNING VALUE(result) TYPE string.

    "! The entity as an expression of the declaration sees it: the columns of the table, and zp1, zp2, ... for fields
    "! of other entities, whose tables are joined to the view. aliases: the column behind each of these words
    CLASS-METHODS expression_source
      IMPORTING service       TYPE zif_acap_model=>ty_service
                entity        TYPE zif_acap_model=>ty_entity
                uses          TYPE string_table
                where         TYPE string
                line          TYPE i
      EXPORTING aliases       TYPE zif_acap_model=>ty_renames
      CHANGING  view          TYPE zif_acap_model=>ty_view
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_entity
      RAISING   zcx_acap_declaration.

    "! The SQL of such an expression with the columns in place of the words
    CLASS-METHODS with_aliases
      IMPORTING sql           TYPE string
                aliases       TYPE zif_acap_model=>ty_renames
      RETURNING VALUE(result) TYPE string.

  PRIVATE SECTION.
    TYPES:
      "! A field name with capitals; other: a second way it is written, which is an error
      BEGIN OF ty_written,
        name  TYPE string,
        text  TYPE string,
        other TYPE string,
      END OF ty_written,
      ty_all_written TYPE HASHED TABLE OF ty_written WITH UNIQUE KEY name.

    "! The field names that the declaration writes with capitals, in any entity on this table
    CLASS-METHODS all_written
      IMPORTING source        TYPE string
                entities      TYPE zif_acap_model=>ty_decl_entities
      RETURNING VALUE(result) TYPE ty_all_written.
    "! The field name with its capitals; empty when it is written without
    CLASS-METHODS spelled
      IMPORTING name          TYPE string
                decl          TYPE zif_acap_model=>ty_decl_entity
                written       TYPE ty_all_written
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_acap_declaration.
    "! The type of a parameter, or of a field of a declared type
    CLASS-METHODS resolve_type
      IMPORTING where   TYPE string
                line    TYPE i
                service TYPE zif_acap_model=>ty_service
      CHANGING  param   TYPE zif_acap_model=>ty_param
      RAISING   zcx_acap_declaration.
    CLASS-METHODS resolve_types
      IMPORTING declaration TYPE zif_acap_model=>ty_declaration
      CHANGING  service     TYPE zif_acap_model=>ty_service
      RAISING   zcx_acap_declaration.
    CLASS-METHODS fail
      IMPORTING message TYPE string
                line    TYPE i
      RAISING   zcx_acap_declaration.
    CLASS-METHODS map_field
      IMPORTING meta          TYPE zif_acap_meta_reader=>ty_meta_field
                entity        TYPE string
                line          TYPE i
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_field
      RAISING   zcx_acap_declaration.
    CLASS-METHODS check_fields
      IMPORTING names  TYPE string_table
                fields TYPE zif_acap_model=>ty_fields
                entity TYPE string
                what   TYPE string
                line   TYPE i
      RAISING   zcx_acap_declaration.
    "! What the declaration needs of this entity is exposed: a hidden field takes only the annotations that make ACAP fill it
    CLASS-METHODS check_projection
      IMPORTING decl   TYPE zif_acap_model=>ty_decl_entity
                hidden TYPE zif_acap_model=>ty_fields
      RAISING   zcx_acap_declaration.
    "! Why an entity has no field of this name
    CLASS-METHODS no_field
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                name          TYPE string
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS check_compositions
      IMPORTING service TYPE zif_acap_model=>ty_service
      RAISING   zcx_acap_declaration.
    CLASS-METHODS check_associations
      IMPORTING service TYPE zif_acap_model=>ty_service
      RAISING   zcx_acap_declaration.
    "! The key and the parent of each entity with @hierarchy, and the four elements that describe a node
    CLASS-METHODS resolve_hierarchies
      IMPORTING declaration TYPE zif_acap_model=>ty_declaration
                reader      TYPE REF TO zif_acap_meta_reader
      CHANGING  service     TYPE zif_acap_model=>ty_service
      RAISING   zcx_acap_declaration.
    "! A field of another entity takes only what makes sense for a value that is stored elsewhere
    CLASS-METHODS check_paths
      IMPORTING decl TYPE zif_acap_model=>ty_decl_entity
      RAISING   zcx_acap_declaration.
    "! A column of the table whose value is the same in every language
    CLASS-METHODS is_plain
      IMPORTING field         TYPE zif_acap_model=>ty_field
      RETURNING VALUE(result) TYPE abap_bool.
    "! The key fields of the target that the links do not name, separated by commas; empty: at most one row is found
    CLASS-METHODS open_keys
      IMPORTING links         TYPE zif_acap_model=>ty_links
                target        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE string.
    "! Finds the entities with a row for each target of a to-many navigation
    CLASS-METHODS mark_multiplied
      CHANGING service TYPE zif_acap_model=>ty_service.
    "! The types of the fields of other entities, and what each entity with such or translated fields is read from
    CLASS-METHODS resolve_views
      IMPORTING declaration TYPE zif_acap_model=>ty_declaration
      CHANGING  service     TYPE zif_acap_model=>ty_service
      RAISING   zcx_acap_declaration.
    TYPES:
      "! Where a path ends. direct: the property it names; field: the column behind that, which is another one
      "! when the property is itself a field of a further entity. entity, alias, at: the entity of that column,
      "! its alias, and the names that lead to it. owner: the entity of direct; first: the first step of the path
      BEGIN OF ty_end,
        direct TYPE zif_acap_model=>ty_field,
        field  TYPE zif_acap_model=>ty_field,
        entity TYPE zif_acap_model=>ty_entity,
        alias  TYPE string,
        at     TYPE string,
        owner  TYPE zif_acap_model=>ty_entity,
        first  TYPE zif_acap_model=>ty_composition,
        steps  TYPE i,
      END OF ty_end.
    "! Follows a path from an entity that the view knows as alias, and joins what is on the way
    CLASS-METHODS follow
      IMPORTING service       TYPE zif_acap_model=>ty_service
                entity        TYPE zif_acap_model=>ty_entity
                path          TYPE string
                alias         TYPE string DEFAULT `p`
                at            TYPE string OPTIONAL
                where         TYPE string
                line          TYPE i
                depth         TYPE i DEFAULT 0
      CHANGING  view          TYPE zif_acap_model=>ty_view
      RETURNING VALUE(result) TYPE ty_end
      RAISING   zcx_acap_declaration.
    "! Joins the composition texts of an entity that the view knows as alias, for its translated field. Returns
    "! the alias and the column of the translation
    CLASS-METHODS translate
      IMPORTING service TYPE zif_acap_model=>ty_service
                entity  TYPE zif_acap_model=>ty_entity
                field   TYPE zif_acap_model=>ty_field
                alias   TYPE string
                at      TYPE string
                line    TYPE i
      EXPORTING text_alias  TYPE string
                text_column TYPE string
      CHANGING  view    TYPE zif_acap_model=>ty_view
      RAISING   zcx_acap_declaration.
    "! A calculated field: its type and its columns in the view
    CLASS-METHODS calculate
      IMPORTING service TYPE zif_acap_model=>ty_service
                entity  TYPE zif_acap_model=>ty_entity
                path    TYPE zif_acap_model=>ty_decl_path
      CHANGING  field   TYPE zif_acap_model=>ty_field
                view    TYPE zif_acap_model=>ty_view
                columns TYPE zif_acap_model=>ty_view_columns
      RAISING   zcx_acap_declaration.
    "! The OData type of a declared type name (String, Integer, ...); empty if it is none
    CLASS-METHODS primitive
      IMPORTING type          TYPE string
      RETURNING VALUE(result) TYPE string.
    "! The events of every @restrict exist and its condition is a filter of the entity
    CLASS-METHODS check_restrictions
      IMPORTING service TYPE zif_acap_model=>ty_service
      RAISING   zcx_acap_declaration.
    CLASS-METHODS resolve_operations
      IMPORTING declaration TYPE zif_acap_model=>ty_declaration
      CHANGING  service     TYPE zif_acap_model=>ty_service
      RAISING   zcx_acap_declaration.
    "! Titles, limits and patterns of the fields of one entity
    CLASS-METHODS describe_fields
      IMPORTING decl   TYPE zif_acap_model=>ty_decl_entity
      CHANGING  entity TYPE zif_acap_model=>ty_entity
      RAISING   zcx_acap_declaration.
    CLASS-METHODS check_range
      IMPORTING range TYPE zif_acap_model=>ty_range
                field TYPE zif_acap_model=>ty_field
                where TYPE string
      RAISING   zcx_acap_declaration.
    "! The value help of the fields: as declared, else from associations to an entity that offers itself as one
    CLASS-METHODS resolve_value_lists
      IMPORTING declaration TYPE zif_acap_model=>ty_declaration
      CHANGING  service     TYPE zif_acap_model=>ty_service
      RAISING   zcx_acap_declaration.
    CLASS-METHODS resolve_side_effects
      CHANGING service TYPE zif_acap_model=>ty_service
      RAISING  zcx_acap_declaration.
    "! Default aggregation, currencies and units; when the types of all fields are known
    CLASS-METHODS resolve_aggregates
      IMPORTING declaration TYPE zif_acap_model=>ty_declaration
      CHANGING  service     TYPE zif_acap_model=>ty_service
      RAISING   zcx_acap_declaration.
    "! Paths as OData names them. to_property: they end with a property, else with a navigation property
    CLASS-METHODS effect_paths
      IMPORTING service     TYPE zif_acap_model=>ty_service
                entity      TYPE string
                to_property TYPE abap_bool
                prefix      TYPE string OPTIONAL
                line        TYPE i
      CHANGING  paths       TYPE string_table
      RAISING   zcx_acap_declaration.
    "! The OData name of a property written by its field name or its alias; empty if there is none
    CLASS-METHODS property_of
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                name          TYPE string
      RETURNING VALUE(result) TYPE string.
ENDCLASS.



CLASS zcl_acap_model IMPLEMENTATION.

  METHOD fail.
    RAISE EXCEPTION NEW zcx_acap_declaration( message = message line = line ).
  ENDMETHOD.


  METHOD spelled.
    READ TABLE written REFERENCE INTO DATA(one) WITH TABLE KEY name = name.
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    IF one->other IS NOT INITIAL.
      fail( message = |entity { decl-name }: { one->text } and { one->other } write one field with different capitals| line = decl-line ).
    ENDIF.
    result = one->text.
  ENDMETHOD.


  METHOD all_written.
    LOOP AT entities REFERENCE INTO DATA(entity) WHERE source = source.
      LOOP AT VALUE string_table( ( LINES OF entity->listed ) ( LINES OF entity->spellings ) ) INTO DATA(text).
        DATA(name) = to_lower( text ).
        IF text = name.
          CONTINUE.
        ENDIF.
        READ TABLE result ASSIGNING FIELD-SYMBOL(<one>) WITH TABLE KEY name = name.
        IF sy-subrc <> 0.
          INSERT VALUE #( name = name text = text ) INTO TABLE result.
        ELSEIF <one>-text <> text AND <one>-other IS INITIAL.
          <one>-other = text.
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD camel.
    SPLIT to_lower( name ) AT `_` INTO TABLE DATA(parts).
    LOOP AT parts INTO DATA(part) WHERE table_line IS NOT INITIAL.
      IF result IS INITIAL.
        result = part.
      ELSE.
        result = result && to_upper( substring( val = part len = 1 ) ) && substring( val = part off = 1 ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD map_field.
    result = VALUE #( name      = meta-name
                      prop      = camel( meta-name )
                      type_kind = meta-type_kind
                      length    = meta-length
                      decimals  = meta-decimals ).
    CASE meta-type_kind.
      WHEN cl_abap_typedescr=>typekind_char OR cl_abap_typedescr=>typekind_num
          OR cl_abap_typedescr=>typekind_string.
        " a flag (abap_boolean) is an OData Boolean: X is true, anything else false
        result-edm = COND #( WHEN meta-is_boolean = abap_true AND meta-type_kind = cl_abap_typedescr=>typekind_char
                                  AND meta-length = 1
                             THEN `Edm.Boolean` ELSE `Edm.String` ).
      WHEN cl_abap_typedescr=>typekind_packed.
        result-edm = `Edm.Decimal`.
        " a packed number of n bytes holds 2n - 1 digits
        result-length = meta-length * 2 - 1.
      WHEN cl_abap_typedescr=>typekind_decfloat16.
        result-edm = `Edm.Decimal`.
        result-length = 16.
        result-decimals = -1.
      WHEN cl_abap_typedescr=>typekind_decfloat34.
        result-edm = `Edm.Decimal`.
        result-length = 34.
        result-decimals = -1.
      WHEN cl_abap_typedescr=>typekind_int1.
        result-edm = `Edm.Byte`.
      WHEN cl_abap_typedescr=>typekind_int2.
        result-edm = `Edm.Int16`.
      WHEN cl_abap_typedescr=>typekind_int.
        result-edm = `Edm.Int32`.
      WHEN cl_abap_typedescr=>typekind_int8.
        result-edm = `Edm.Int64`.
      WHEN cl_abap_typedescr=>typekind_float.
        result-edm = `Edm.Double`.
      WHEN cl_abap_typedescr=>typekind_date.
        result-edm = `Edm.Date`.
      WHEN cl_abap_typedescr=>typekind_time.
        result-edm = `Edm.TimeOfDay`.
      WHEN cl_abap_typedescr=>typekind_utclong.
        result-edm = `Edm.DateTimeOffset`.
      WHEN cl_abap_typedescr=>typekind_hex.
        result-edm = COND #( WHEN meta-length = 16 THEN `Edm.Guid` ELSE `Edm.Binary` ).
      WHEN cl_abap_typedescr=>typekind_xstring.
        result-edm = `Edm.Binary`.
      WHEN OTHERS.
        fail( message = |entity { entity }: field { meta-name } has a type that ACAP does not support (type kind { meta-type_kind })|
              line    = line ).
    ENDCASE.
  ENDMETHOD.


  METHOD check_fields.
    LOOP AT names INTO DATA(name).
      IF NOT line_exists( fields[ name = name ] ).
        fail( message = |entity { entity }: { what } { name } is not a field| line = line ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD no_field.
    result = COND #( WHEN line_exists( entity-hidden[ name = name ] )
                     THEN |{ name } is not in the projection of { entity-name }|
                     ELSE |{ name } is not a field of { entity-name }| ).
  ENDMETHOD.


  METHOD check_projection.
    IF hidden IS INITIAL.
      RETURN.
    ENDIF.
    DATA(needed) = VALUE string_table(
      ( LINES OF decl-keys ) ( LINES OF decl-required ) ( LINES OF decl-immutable ) ( LINES OF decl-read_only )
      ( LINES OF decl-searchable ) ( LINES OF decl-fixed_lists ) ( decl-etag ) ( decl-number_field )
      ( LINES OF decl-localized )
      ( LINES OF VALUE string_table( FOR text IN decl-texts ( text-field ) ) )
      ( LINES OF VALUE string_table( FOR label IN decl-labels ( label-field ) ) )
      ( LINES OF VALUE string_table( FOR range IN decl-ranges ( range-field ) ) )
      ( LINES OF VALUE string_table( FOR format IN decl-formats ( format-field ) ) )
      ( LINES OF VALUE string_table( FOR list IN decl-value_lists ( list-field ) ) )
      ( LINES OF VALUE string_table( FOR enum IN decl-enums ( enum-field ) ) )
      ( LINES OF VALUE string_table( FOR rename IN decl-renames ( rename-field ) ) )
      ( LINES OF VALUE string_table( FOR aggregate IN decl-aggregates ( aggregate-field ) ) )
      ( LINES OF VALUE string_table( FOR measure IN decl-units ( measure-field ) ( to_lower( measure-unit ) ) ) )
      ( LINES OF VALUE string_table( FOR virtual IN decl-virtuals ( virtual-name ) ) ) ).
    LOOP AT decl-streams INTO DATA(stream).
      APPEND LINES OF VALUE string_table( ( stream-field ) ( stream-media_type ) ( stream-file_name ) ) TO needed.
    ENDLOOP.
    LOOP AT decl-compositions INTO DATA(composition).
      APPEND LINES OF VALUE string_table( FOR link IN composition-links ( link-parent_field ) ) TO needed.
    ENDLOOP.
    LOOP AT decl-associations INTO DATA(association).
      APPEND LINES OF VALUE string_table( FOR link IN association-links ( link-parent_field ) ) TO needed.
    ENDLOOP.
    " a line that only names a hidden field is a mistake too
    LOOP AT decl-listed INTO DATA(written).
      DATA(listed) = to_lower( written ).
      IF listed <> decl-created_at AND listed <> decl-created_by AND listed <> decl-changed_at AND listed <> decl-changed_by.
        APPEND listed TO needed.
      ENDIF.
    ENDLOOP.
    LOOP AT needed INTO DATA(name) WHERE table_line IS NOT INITIAL.
      IF NOT line_exists( hidden[ name = name ] ).
        CONTINUE.
      ENDIF.
      " the value of a virtual property is looked up by name in the row, where the hidden column is
      IF line_exists( decl-virtuals[ name = name ] ).
        fail( message = |entity { decl-name }: virtual { name } has the name of a column that is not in the projection| line = decl-line ).
      ENDIF.
      fail( message = |entity { decl-name }: { name } is not in the projection; a hidden field takes @cds.on.insert and @cds.on.update only|
            line    = decl-line ).
    ENDLOOP.
  ENDMETHOD.


  METHOD property_of.
    READ TABLE entity-fields INTO DATA(field) WITH KEY prop = name.
    IF sy-subrc <> 0.
      READ TABLE entity-fields INTO field WITH KEY name = to_lower( name ).
    ENDIF.
    IF sy-subrc = 0.
      result = field-prop.
    ENDIF.
  ENDMETHOD.


  METHOD check_range.
    LOOP AT VALUE string_table( ( range-low ) ( range-high ) ) INTO DATA(limit) WHERE table_line IS NOT INITIAL.
      DATA(fits) = abap_false.
      CASE field-edm.
        WHEN `Edm.Byte` OR `Edm.Int16` OR `Edm.Int32` OR `Edm.Int64`.
          fits = xsdbool( matches( val = limit pcre = `-?[0-9]{1,18}` ) ).
        WHEN `Edm.Decimal` OR `Edm.Double`.
          fits = xsdbool( matches( val = limit pcre = `-?[0-9]{1,30}(?:\.[0-9]{1,14})?` ) ).
        WHEN `Edm.Date`.
          fits = zcl_acap_body=>valid_date( limit ).
        WHEN `Edm.DateTimeOffset`.
          IF matches( val = limit pcre = `.{10}T(?:[01][0-9]|2[0-3]):[0-5][0-9]:[0-5][0-9]Z` ).
            fits = zcl_acap_body=>valid_date( substring( val = limit len = 10 ) ).
          ENDIF.
        WHEN OTHERS.
          fail( message = |{ where }: @assert.range is for numbers, dates and time stamps| line = range-line ).
      ENDCASE.
      IF fits = abap_false.
        fail( message = |{ where }: '{ limit }' is no limit for { field-edm } (dates: '2026-12-31', time stamps: '2026-12-31T23:59:59Z')|
              line    = range-line ).
      ENDIF.
    ENDLOOP.
    IF range-low IS INITIAL OR range-high IS INITIAL.
      RETURN.
    ENDIF.
    " dates and time stamps sort as text
    DATA(turned) = COND abap_bool( WHEN field-edm = `Edm.Date` OR field-edm = `Edm.DateTimeOffset`
                                   THEN xsdbool( range-low > range-high )
                                   ELSE xsdbool( CONV decfloat34( range-low ) > CONV decfloat34( range-high ) ) ).
    IF turned = abap_true.
      fail( message = |{ where }: the smallest value { range-low } is larger than { range-high }| line = range-line ).
    ENDIF.
  ENDMETHOD.


  METHOD describe_fields.
    LOOP AT decl-labels INTO DATA(label).
      IF label-field IS INITIAL.
        entity-title = label-title.
        entity-description = label-description.
        CONTINUE.
      ENDIF.
      check_fields( names = VALUE #( ( label-field ) ) fields = entity-fields entity = decl-name
                    what = `@title/@description` line = decl-line ).
      ASSIGN entity-fields[ name = label-field ] TO FIELD-SYMBOL(<field>).
      <field>-title = label-title.
      <field>-description = label-description.
    ENDLOOP.

    LOOP AT decl-ranges INTO DATA(range).
      check_fields( names = VALUE #( ( range-field ) ) fields = entity-fields entity = decl-name
                    what = `@assert.range` line = range-line ).
      ASSIGN entity-fields[ name = range-field ] TO <field>.
      check_range( range = range field = <field> where = |entity { decl-name }: { range-field }| ).
      <field>-range = range.
    ENDLOOP.

    LOOP AT decl-formats INTO DATA(format).
      check_fields( names = VALUE #( ( format-field ) ) fields = entity-fields entity = decl-name
                    what = `@assert.format` line = format-line ).
      ASSIGN entity-fields[ name = format-field ] TO <field>.
      IF <field>-edm <> `Edm.String`.
        fail( message = |entity { decl-name }: @assert.format is for a character field, not { format-field }| line = format-line ).
      ENDIF.
      IF zcl_acap_body=>valid_pattern( format-pattern ) = abap_false.
        fail( message = |entity { decl-name }: the @assert.format of { format-field } is no regular expression (PCRE)| line = format-line ).
      ENDIF.
      <field>-pattern = format-pattern.
    ENDLOOP.

    LOOP AT decl-check_texts INTO DATA(text).
      " the check itself has found the field
      ASSIGN entity-fields[ name = text-field ] TO <field>.
      CASE text-annotation.
        WHEN `@mandatory`.
          <field>-required_text = text-text.
        WHEN `@assert.range`.
          <field>-range_text = text-text.
        WHEN OTHERS.
          <field>-format_text = text-text.
      ENDCASE.
    ENDLOOP.

    LOOP AT decl-uniques INTO DATA(unique).
      DATA(what) = |@assert.unique.{ unique-name }|.
      DATA(columns) = VALUE string_table( ).
      LOOP AT unique-fields INTO DATA(name).
        READ TABLE decl-associations INTO DATA(association) WITH KEY name = name many = abap_false.
        IF sy-subrc = 0.
          APPEND LINES OF VALUE string_table( FOR link IN association-links ( link-parent_field ) ) TO columns.
        ELSE.
          READ TABLE entity-fields INTO DATA(by_prop) WITH KEY prop = name.
          APPEND COND #( WHEN sy-subrc = 0 THEN by_prop-name ELSE to_lower( name ) ) TO columns.
        ENDIF.
      ENDLOOP.
      check_fields( names = columns fields = entity-fields entity = decl-name what = what line = unique-line ).
      LOOP AT columns INTO DATA(column).
        IF entity-fields[ name = column ]-virtual = abap_true OR entity-fields[ name = column ]-type_kind = cl_abap_typedescr=>typekind_string.
          fail( message = |entity { decl-name }: { what }: { column } is no column that can be compared| line = unique-line ).
        ENDIF.
      ENDLOOP.
      unique-fields = columns.
      APPEND unique TO entity-uniques.
    ENDLOOP.
  ENDMETHOD.


  METHOD resolve_value_lists.
    LOOP AT declaration-entities INTO DATA(decl).
      ASSIGN service-entities[ name = decl-name ] TO FIELD-SYMBOL(<entity>).
      " as declared on the field
      LOOP AT decl-value_lists INTO DATA(list).
        DATA(where) = |entity { decl-name }: @Common.ValueList of { list-field }|.
        READ TABLE <entity>-fields ASSIGNING FIELD-SYMBOL(<field>) WITH KEY name = list-field.
        IF sy-subrc <> 0.
          fail( message = |{ where }: this is not a field that can have one| line = list-line ).
        ENDIF.
        READ TABLE service-entities INTO DATA(target) WITH KEY name = list-entity.
        IF sy-subrc <> 0 OR target-singleton = abap_true.
          fail( message = |{ where }: CollectionPath '{ list-entity }' is not an entity set of the service| line = list-line ).
        ENDIF.
        IF list-parameters IS INITIAL.
          fail( message = |{ where } has no Parameters| line = list-line ).
        ENDIF.
        LOOP AT list-parameters ASSIGNING FIELD-SYMBOL(<parameter>).
          IF <parameter>-type IS INITIAL.
            fail( message = |{ where }: a parameter has no $Type| line = list-line ).
          ENDIF.
          DATA(listed) = property_of( entity = target name = <parameter>-value ).
          IF listed IS INITIAL.
            fail( message = |{ where }: ValueListProperty '{ <parameter>-value }' is not a property of { target-name }| line = list-line ).
          ENDIF.
          <parameter>-value = listed.
          DATA(own) = property_of( entity = <entity> name = <parameter>-local ).
          IF ( <parameter>-type = `DisplayOnly` AND <parameter>-local IS NOT INITIAL )
              OR ( <parameter>-type <> `DisplayOnly` AND own IS INITIAL ).
            fail( message = |{ where }: LocalDataProperty '{ <parameter>-local }' does not fit { <parameter>-type }| line = list-line ).
          ENDIF.
          <parameter>-local = own.
        ENDLOOP.
        IF list-label IS INITIAL.
          list-label = COND #( WHEN target-title IS INITIAL THEN target-name ELSE target-title ).
        ENDIF.
        <field>-value_list = list.
      ENDLOOP.

      " from the associations: every link field offers the target, unless it has its own list
      LOOP AT <entity>-associations INTO DATA(association) WHERE owned = abap_false.
        READ TABLE declaration-entities INTO DATA(target_decl) WITH KEY name = association-target.
        IF target_decl-is_value_list = abap_false.
          CONTINUE.
        ENDIF.
        target = service-entities[ name = association-target ].
        IF target-singleton = abap_true.
          fail( message = |entity { target-name }: a singleton cannot be a @cds.odata.valuelist| line = target_decl-line ).
        ENDIF.
        DATA(offered) = VALUE zif_acap_model=>ty_value_list(
          entity     = target-name
          label      = COND #( WHEN target-title IS INITIAL THEN target-name ELSE target-title )
          parameters = VALUE #( FOR link IN association-links
                                ( type  = `InOut`
                                  local = <entity>-fields[ name = link-parent_field ]-prop
                                  value = target-fields[ name = link-child_field ]-prop ) )
          line       = association-line ).
        " what the list is searched by is also shown in it
        LOOP AT target-fields INTO DATA(shown) WHERE searchable = abap_true AND is_key = abap_false.
          IF NOT line_exists( offered-parameters[ value = shown-prop ] ).
            APPEND VALUE #( type = `DisplayOnly` value = shown-prop ) TO offered-parameters.
          ENDIF.
        ENDLOOP.
        LOOP AT association-links INTO DATA(local).
          ASSIGN <entity>-fields[ name = local-parent_field ] TO <field>.
          IF <field>-value_list IS INITIAL.
            <field>-value_list = offered.
            <field>-value_list-field = local-parent_field.
          ENDIF.
        ENDLOOP.
      ENDLOOP.

      LOOP AT decl-fixed_lists INTO DATA(fixed).
        READ TABLE <entity>-fields ASSIGNING <field> WITH KEY name = fixed.
        IF sy-subrc <> 0 OR <field>-value_list IS INITIAL.
          fail( message = |entity { decl-name }: { fixed } has @Common.ValueListWithFixedValues but no value list| line = decl-line ).
        ENDIF.
        <field>-fixed_values = abap_true.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD effect_paths.
    LOOP AT paths ASSIGNING FIELD-SYMBOL(<path>).
      DATA(rest) = <path>.
      " the binding parameter may be written or left out
      IF prefix IS NOT INITIAL AND rest CP |{ prefix }/*|.
        rest = substring( val = rest off = strlen( prefix ) + 1 ).
      ENDIF.
      IF prefix IS NOT INITIAL AND rest = prefix AND to_property = abap_false.
        CONTINUE.
      ENDIF.
      DATA(current) = service-entities[ name = entity ].
      DATA(message) = |entity { entity }: @Common.SideEffects names '{ <path> }', which is no { COND string(
                        WHEN to_property = abap_true THEN `property` ELSE `navigation property` ) }|.
      SPLIT rest AT `/` INTO TABLE DATA(steps).
      DATA(resolved) = prefix.
      LOOP AT steps INTO DATA(step).
        IF sy-tabix = lines( steps ) AND to_property = abap_true.
          DATA(property) = COND string( WHEN step = `*` THEN step ELSE property_of( entity = current name = step ) ).
          IF property IS INITIAL.
            fail( message = message line = line ).
          ENDIF.
          step = property.
        ELSE.
          READ TABLE current-collections INTO DATA(navigation) WITH KEY name = step.
          IF sy-subrc <> 0.
            READ TABLE current-associations INTO navigation WITH KEY name = step.
          ENDIF.
          IF sy-subrc <> 0.
            fail( message = message line = line ).
          ENDIF.
          current = service-entities[ name = navigation-target ].
        ENDIF.
        resolved = COND #( WHEN resolved IS INITIAL THEN step ELSE |{ resolved }/{ step }| ).
      ENDLOOP.
      IF steps IS INITIAL.
        fail( message = message line = line ).
      ENDIF.
      <path> = resolved.
    ENDLOOP.
  ENDMETHOD.


  METHOD resolve_side_effects.
    DATA(empty) = `@Common.SideEffects needs TargetProperties or TargetEntities`.
    LOOP AT service-entities ASSIGNING FIELD-SYMBOL(<entity>).
      LOOP AT <entity>-side_effects ASSIGNING FIELD-SYMBOL(<effect>).
        IF <effect>-target_properties IS INITIAL AND <effect>-target_entities IS INITIAL.
          fail( message = empty line = <effect>-line ).
        ENDIF.
        effect_paths( EXPORTING service = service entity = <entity>-name to_property = abap_true line = <effect>-line
                      CHANGING  paths = <effect>-source_properties ).
        effect_paths( EXPORTING service = service entity = <entity>-name to_property = abap_false line = <effect>-line
                      CHANGING  paths = <effect>-source_entities ).
        effect_paths( EXPORTING service = service entity = <entity>-name to_property = abap_true line = <effect>-line
                      CHANGING  paths = <effect>-target_properties ).
        effect_paths( EXPORTING service = service entity = <entity>-name to_property = abap_false line = <effect>-line
                      CHANGING  paths = <effect>-target_entities ).
      ENDLOOP.
    ENDLOOP.
    LOOP AT service-operations ASSIGNING FIELD-SYMBOL(<operation>).
      LOOP AT <operation>-side_effects ASSIGNING <effect>.
        IF <operation>-is_function = abap_true OR <operation>-entity IS INITIAL OR <operation>-collection = abap_true.
          fail( message = |{ <operation>-name }: @Common.SideEffects is for an action bound to one entity| line = <effect>-line ).
        ENDIF.
        IF <effect>-source_properties IS NOT INITIAL OR <effect>-source_entities IS NOT INITIAL.
          fail( message = |{ <operation>-name }: the action itself is the source of @Common.SideEffects; name targets only|
                line    = <effect>-line ).
        ENDIF.
        IF <effect>-target_properties IS INITIAL AND <effect>-target_entities IS INITIAL.
          fail( message = empty line = <effect>-line ).
        ENDIF.
        effect_paths( EXPORTING service = service entity = <operation>-entity to_property = abap_true prefix = `in`
                                line = <effect>-line
                      CHANGING  paths = <effect>-target_properties ).
        effect_paths( EXPORTING service = service entity = <operation>-entity to_property = abap_false prefix = `in`
                                line = <effect>-line
                      CHANGING  paths = <effect>-target_entities ).
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD resolve_aggregates.
    LOOP AT declaration-entities INTO DATA(decl).
      ASSIGN service-entities[ name = decl-name ] TO FIELD-SYMBOL(<entity>).
      DATA(where) = |entity { decl-name }|.
      <entity>-analytical = decl-analytical.
      IF decl-analytical = abap_true AND decl-singleton = abap_true.
        fail( message = |{ where }: @Aggregation.ApplySupported belongs to an entity with many rows, not to a singleton| line = decl-line ).
      ENDIF.

      LOOP AT decl-units INTO DATA(measure).
        check_fields( names = VALUE #( ( measure-field ) ) fields = <entity>-fields entity = decl-name
                      what = `@Measures` line = measure-line ).
        ASSIGN <entity>-fields[ name = measure-field ] TO FIELD-SYMBOL(<amount>).
        <amount>-unit = property_of( entity = <entity> name = measure-unit ).
        IF <amount>-unit IS INITIAL.
          fail( message = |{ where }: { measure-unit }, the currency or unit of { <amount>-prop }, is not a field| line = measure-line ).
        ENDIF.
        <amount>-is_currency = measure-is_currency.
        ASSIGN <entity>-fields[ prop = <amount>-unit ] TO FIELD-SYMBOL(<unit>).
        IF <unit>-edm <> `Edm.String` OR <unit>-length = 0 OR <unit>-length > 128 OR <unit>-virtual = abap_true.
          fail( message = |{ where }: { <unit>-prop } holds a currency or unit, so it must be a character field of the table| line = measure-line ).
        ENDIF.
        IF <amount>-edm <> `Edm.Decimal` AND <amount>-edm <> `Edm.Double` AND <amount>-edm <> `Edm.Byte`
            AND <amount>-edm <> `Edm.Int16` AND <amount>-edm <> `Edm.Int32` AND <amount>-edm <> `Edm.Int64`.
          fail( message = |{ where }: { <amount>-prop } is no number, so it has no currency or unit| line = measure-line ).
        ENDIF.
        IF decl-analytical = abap_true.
          <unit>-aggregate = `unit`.
        ENDIF.
      ENDLOOP.

      LOOP AT decl-aggregates INTO DATA(aggregate).
        IF decl-analytical = abap_false.
          fail( message = |{ where }: @Aggregation.default needs @Aggregation.ApplySupported above the entity| line = aggregate-line ).
        ENDIF.
        check_fields( names = VALUE #( ( aggregate-field ) ) fields = <entity>-fields entity = decl-name
                      what = `@Aggregation.default` line = aggregate-line ).
        ASSIGN <entity>-fields[ name = aggregate-field ] TO FIELD-SYMBOL(<field>).
        IF <field>-aggregate IS NOT INITIAL.
          fail( message = |{ where }: { <field>-prop } is the currency or unit of another field and is aggregated with it| line = aggregate-line ).
        ENDIF.
        DATA(number) = xsdbool( <field>-edm = `Edm.Decimal` OR <field>-edm = `Edm.Double` OR <field>-edm = `Edm.Byte`
                                OR <field>-edm = `Edm.Int16` OR <field>-edm = `Edm.Int32` OR <field>-edm = `Edm.Int64` ).
        DATA(fits) = SWITCH abap_bool( aggregate-method
          WHEN `sum` OR `average` THEN number
          WHEN `countdistinct` THEN xsdbool( <field>-edm <> `Edm.Binary` AND <field>-type_kind <> cl_abap_typedescr=>typekind_string )
          ELSE xsdbool( <field>-edm <> `Edm.Binary` AND <field>-type_kind <> cl_abap_typedescr=>typekind_string
                        AND <field>-edm <> `Edm.Boolean` AND <field>-edm <> `Edm.Guid` ) ).
        IF fits = abap_false.
          fail( message = |{ where }: @Aggregation.default: { aggregate-method } is not possible for { <field>-prop } ({ <field>-edm })|
                line    = aggregate-line ).
        ENDIF.
        <field>-aggregate = aggregate-method.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD check_compositions.
    LOOP AT service-entities INTO DATA(parent).
      LOOP AT parent-compositions INTO DATA(composition).
        IF NOT line_exists( service-entities[ name = composition-target ] ).
          fail( message = |entity { parent-name }: composition { composition-name } points to { composition-target }, which is not declared|
                line    = composition-line ).
        ENDIF.
        IF composition-target = parent-name.
          fail( message = |entity { parent-name }: composition { composition-name } points to its own entity; use an association with [] for a tree|
                line    = composition-line ).
        ENDIF.
        IF line_exists( parent-fields[ prop = composition-name ] ).
          fail( message = |entity { parent-name }: composition { composition-name } has the name of a field|
                line    = composition-line ).
        ENDIF.
        DATA(child) = service-entities[ name = composition-target ].
        IF child-singleton = abap_true.
          fail( message = |entity { parent-name }: composition { composition-name } cannot lead to the singleton { child-name }|
                line    = composition-line ).
        ENDIF.
        LOOP AT composition-links INTO DATA(link).
          IF NOT line_exists( parent-fields[ name = link-parent_field ] ).
            fail( message = |entity { parent-name }: { link-parent_field } is not a field|
                  line    = composition-line ).
          ENDIF.
          IF link-child_field = child-number_field.
            fail( message = |entity { child-name }: { link-child_field } comes from the parent, so it cannot have @numberrange|
                  line    = composition-line ).
          ENDIF.
          IF NOT line_exists( child-fields[ name = link-child_field ] ).
            fail( message = |entity { parent-name }: composition { composition-name }: { no_field( entity = child name = link-child_field ) }|
                  line    = composition-line ).
          ENDIF.
          IF NOT ( is_plain( parent-fields[ name = link-parent_field ] ) AND is_plain( child-fields[ name = link-child_field ] ) ).
            fail( message = |entity { parent-name }: composition { composition-name } can only link fields of the tables, not localized ones|
                  line    = composition-line ).
          ENDIF.
        ENDLOOP.
        DATA(open) = open_keys( links = composition-links target = child ).
        IF composition-many = abap_false AND open IS NOT INITIAL.
          fail( message = |entity { parent-name }: composition { composition-name } leads to one { child-name }, but its links leave { open } of the key open; write { child-name }[] for many|
                line    = composition-line ).
        ENDIF.
        LOOP AT service-entities INTO DATA(other) WHERE name <> parent-name.
          IF line_exists( other-compositions[ target = composition-target ] ).
            fail( message = |entity { composition-target } has two parents: { parent-name } and { other-name }|
                  line    = composition-line ).
          ENDIF.
        ENDLOOP.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD build.
    result-name = declaration-name.
    result-annotations = declaration-annotations.
    result-requires = declaration-requires.
    LOOP AT declaration-entities INTO DATA(decl).
      TRY.
          DATA(meta) = reader->read( decl-source ).
        CATCH zcx_acap_declaration INTO DATA(read_error).
          RAISE EXCEPTION NEW zcx_acap_declaration( message = |entity { decl-name }: { read_error->message }|
                                                    line    = decl-line ).
      ENDTRY.

      DATA(entity) = VALUE zif_acap_model=>ty_entity( annotations  = decl-annotations
                                                      name         = decl-name
                                                      source       = decl-source
                                                      keys         = decl-keys
                                                      compositions = decl-compositions
                                                      collections  = VALUE #( FOR owned IN decl-compositions
                                                                              WHERE ( many = abap_true ) ( owned ) )
                                                      associations = VALUE #( FOR owned IN decl-compositions
                                                                              WHERE ( many = abap_false ) ( owned ) )
                                                      insertable   = decl-insertable
                                                      updatable    = decl-updatable
                                                      deletable    = decl-deletable
                                                      auth         = decl-auth
                                                      auth_ids     = decl-auth_ids
                                                      restrictions = decl-restrictions
                                                      requires     = decl-requires
                                                      side_effects = decl-side_effects
                                                      created_at   = decl-created_at
                                                      created_by   = decl-created_by
                                                      changed_at   = decl-changed_at
                                                      changed_by   = decl-changed_by
                                                      required     = decl-required
                                                      immutable    = decl-immutable
                                                      etag         = decl-etag
                                                      upsert       = decl-upsert
                                                      max_page_size = decl-max_page_size
                                                      number_field  = decl-number_field
                                                      number_object = decl-number_object
                                                      number_interval = decl-number_interval
                                                      number_subobject = decl-number_subobject
                                                      number_sub_field = decl-number_sub_field
                                                      search_paths    = decl-search_paths
                                                      number_late     = xsdbool( decl-late_field IS NOT INITIAL ) ).
      LOOP AT decl-associations INTO DATA(declared).
        IF declared-many = abap_true.
          APPEND declared TO: entity-to_many, entity-collections.
        ELSE.
          APPEND declared TO entity-associations.
        ENDIF.
      ENDLOOP.
      LOOP AT VALUE string_table( ( LINES OF decl-projected ) ( LINES OF decl-excluded ) ) INTO DATA(in_list).
        IF NOT line_exists( meta[ name = in_list ] ).
          fail( message = |entity { decl-name }: { in_list } is not a field| line = decl-line ).
        ENDIF.
      ENDLOOP.
      DATA(written) = all_written( source = decl-source entities = declaration-entities ).
      LOOP AT meta INTO DATA(meta_field).
        IF NOT line_exists( decl-projected[ table_line = meta_field-name ] )
            AND ( decl-subset = abap_true OR line_exists( decl-excluded[ table_line = meta_field-name ] ) ).
          TRY.
              INSERT map_field( meta = meta_field entity = decl-name line = decl-line ) INTO TABLE entity-hidden.
            CATCH zcx_acap_declaration.
              " a type OData cannot show does not matter in a column nobody sees
              INSERT VALUE #( name = meta_field-name type_kind = meta_field-type_kind ) INTO TABLE entity-hidden.
          ENDTRY.
          CONTINUE.
        ENDIF.
        DATA(field) = map_field( meta = meta_field entity = decl-name line = decl-line ).
        DATA(capitals) = spelled( name = meta_field-name decl = decl written = written ).
        IF line_exists( decl-renames[ field = meta_field-name ] ).
          field-prop = decl-renames[ field = meta_field-name ]-prop.
        ELSEIF capitals IS NOT INITIAL.
          field-prop = capitals.
        ENDIF.
        field-is_key     = xsdbool( line_exists( decl-keys[ table_line = meta_field-name ] ) ).
        field-read_only  = xsdbool( line_exists( decl-read_only[ table_line = meta_field-name ] )
                                    OR meta_field-name = decl-created_at OR meta_field-name = decl-created_by
                                    OR meta_field-name = decl-changed_at OR meta_field-name = decl-changed_by
                                    OR meta_field-name = decl-number_field ).
        field-searchable = xsdbool( line_exists( decl-searchable[ table_line = meta_field-name ] ) ).
        IF line_exists( entity-fields[ prop = field-prop ] ).
          fail( message = |entity { decl-name }: two fields are called { field-prop }| line = decl-line ).
        ENDIF.
        INSERT field INTO TABLE entity-fields.
      ENDLOOP.
      check_projection( decl = decl hidden = entity-hidden ).
      IF line_exists( entity-hidden[ name = decl-changed_at ] ).
        entity-hidden_changed_at = decl-changed_at.
        CLEAR entity-changed_at.
      ENDIF.
      " what ACAP fills may be hidden
      DATA(stampable) = VALUE zif_acap_model=>ty_fields( ( LINES OF entity-fields ) ( LINES OF entity-hidden ) ).

      " virtual properties: after the columns, read only, filled by an after read handler
      LOOP AT decl-virtuals INTO DATA(virtual).
        DATA(virtual_edm) = primitive( virtual-type ).
        IF virtual_edm IS INITIAL.
          fail( message = |entity { decl-name }: virtual { virtual-name } has the type { virtual-type }; use String, Integer, Int64, Decimal, Double, Boolean, Date, Time, DateTime or UUID|
                line    = decl-line ).
        ENDIF.
        IF line_exists( entity-fields[ name = virtual-name ] ) OR line_exists( entity-fields[ prop = camel( virtual-name ) ] )
            OR line_exists( decl-compositions[ name = camel( virtual-name ) ] )
            OR line_exists( decl-associations[ name = camel( virtual-name ) ] ).
          fail( message = |entity { decl-name }: virtual { virtual-name } has the name of a field, composition or association|
                line    = decl-line ).
        ENDIF.
        INSERT VALUE zif_acap_model=>ty_field(
                 name      = virtual-name
                 prop      = COND #( LET own = spelled( name = virtual-name decl = decl written = written ) IN
                                     WHEN own IS INITIAL THEN camel( virtual-name ) ELSE own )
                 edm       = virtual_edm
                 read_only = abap_true
                 virtual   = abap_true
                 length    = COND #( WHEN virtual_edm = `Edm.Decimal` THEN 34 )
                 decimals  = COND #( WHEN virtual_edm = `Edm.Decimal` THEN -1 )
                 type_kind = COND #( WHEN virtual_edm = `Edm.String` THEN cl_abap_typedescr=>typekind_string ) )
          INTO TABLE entity-fields.
      ENDLOOP.

      " fields of other entities: resolve_views( ) finds their types when all entities are known
      check_paths( decl ).
      LOOP AT decl-paths INTO DATA(path).
        DATA(path_text) = |entity { decl-name }: { replace( val = path-path sub = `/` with = `.` occ = 0 ) } as { path-prop }|.
        IF path-path = `=`.
          path_text = |entity { decl-name }: the calculated field { path-prop }|.
        ENDIF.
        IF line_exists( meta[ name = path-name ] ).
          fail( message = |{ path_text } has the name of a column of the table; choose another name with as| line = path-line ).
        ENDIF.
        IF strlen( path-name ) > 30 OR path-name CP `zn_*`.
          fail( message = |{ path_text }: the name may have 30 characters, and not begin with zn_| line = path-line ).
        ENDIF.
        IF line_exists( entity-fields[ name = path-name ] ) OR line_exists( entity-fields[ prop = path-prop ] )
            OR line_exists( decl-compositions[ name = path-prop ] ) OR line_exists( decl-associations[ name = path-prop ] ).
          fail( message = |{ path_text } has the name of another property, composition or association| line = path-line ).
        ENDIF.
        INSERT VALUE zif_acap_model=>ty_field(
                 name       = path-name
                 prop       = path-prop
                 path       = path-path
                 is_key     = xsdbool( line_exists( decl-keys[ table_line = path-name ] ) )
                 read_only  = xsdbool( path-path = `=` OR line_exists( decl-read_only[ table_line = path-name ] ) )
                 searchable = xsdbool( line_exists( decl-searchable[ table_line = path-name ] ) ) )
          INTO TABLE entity-fields.
      ENDLOOP.

      LOOP AT decl-localized INTO DATA(localized).
        check_fields( names = VALUE #( ( localized ) ) fields = entity-fields entity = decl-name what = `localized` line = decl-line ).
        ASSIGN entity-fields[ name = localized ] TO FIELD-SYMBOL(<localized>).
        IF <localized>-edm <> `Edm.String` OR <localized>-is_key = abap_true OR <localized>-virtual = abap_true
            OR localized = decl-etag OR line_exists( decl-enums[ field = localized ] ).
          fail( message = |entity { decl-name }: localized { <localized>-prop } must be a character field, and no key, @odata.etag or enum|
                line    = decl-line ).
        ENDIF.
        <localized>-localized = abap_true.
      ENDLOOP.

      LOOP AT decl-texts INTO DATA(text_link).
        check_fields( names = VALUE #( ( text_link-field ) ) fields = entity-fields entity = decl-name
                      what = `@Common.Text` line = text_link-line ).
        ASSIGN entity-fields[ name = text_link-field ] TO FIELD-SYMBOL(<code>).
        <code>-text = property_of( entity = entity name = text_link-text ).
        <code>-text_arrangement = text_link-arrangement.
        IF <code>-text IS INITIAL.
          fail( message = |entity { decl-name }: @Common.Text of { <code>-prop }: { text_link-text } is not a field| line = text_link-line ).
        ENDIF.
      ENDLOOP.

      IF decl-keys IS INITIAL.
        fail( message = |entity { decl-name }: declare the key with 'key <field>'; the fields of a table entity do not say which are keys|
              line    = decl-line ).
      ENDIF.
      check_fields( names = decl-keys fields = entity-fields entity = decl-name what = `key` line = decl-line ).
      IF decl-late_field <> decl-number_field AND decl-late_field IS NOT INITIAL.
        fail( message = |entity { decl-name }: @numberrange.late needs @numberrange: ['OBJECT', '01'] on the same field| line = decl-late_line ).
      ENDIF.
      IF decl-number_field IS NOT INITIAL.
        check_fields( names = VALUE #( ( decl-number_field ) ) fields = entity-fields entity = decl-name
                      what = `@numberrange` line = decl-line ).
        IF decl-number_sub_field IS NOT INITIAL.
          check_fields( names = VALUE #( ( decl-number_sub_field ) ) fields = entity-fields entity = decl-name
                        what = `@numberrange` line = decl-line ).
          IF entity-fields[ name = decl-number_sub_field ]-edm <> `Edm.String` OR decl-number_sub_field = decl-number_field.
            fail( message = |entity { decl-name }: the subobject of @numberrange comes from another character field| line = decl-line ).
          ENDIF.
        ENDIF.
        DATA(numbered) = entity-fields[ name = decl-number_field ].
        IF numbered-is_key = abap_false
            OR NOT ( numbered-type_kind = cl_abap_typedescr=>typekind_char AND numbered-edm = `Edm.String`
                     OR numbered-type_kind = cl_abap_typedescr=>typekind_num
                     OR numbered-edm = `Edm.Int32` OR numbered-edm = `Edm.Int64` ).
          fail( message = |entity { decl-name }: @numberrange is for a key that is a character, numc or integer field| line = decl-line ).
        ENDIF.
        " a PUT to a missing key would bring its own number
        IF decl-upsert = abap_true.
          fail( message = |entity { decl-name }: @numberrange cannot be combined with @upsert| line = decl-line ).
        ENDIF.
      ENDIF.
      check_fields( names = decl-required fields = entity-fields entity = decl-name what = `@mandatory` line = decl-line ).
      check_fields( names = decl-immutable fields = entity-fields entity = decl-name what = `@Core.Immutable` line = decl-line ).
      " what ACAP fills must have the type it fills: a time stamp or the user name
      LOOP AT VALUE string_table( ( decl-created_at ) ( decl-changed_at ) ) INTO DATA(stamp_field) WHERE table_line IS NOT INITIAL.
        check_fields( names = VALUE #( ( stamp_field ) ) fields = stampable entity = decl-name what = `@cds.on.insert` line = decl-line ).
        IF stampable[ name = stamp_field ]-edm <> `Edm.DateTimeOffset`.
          fail( message = |entity { decl-name }: { stamp_field } holds a time stamp, so it must be a utclong| line = decl-line ).
        ENDIF.
      ENDLOOP.
      LOOP AT VALUE string_table( ( decl-created_by ) ( decl-changed_by ) ) INTO DATA(user_field) WHERE table_line IS NOT INITIAL.
        check_fields( names = VALUE #( ( user_field ) ) fields = stampable entity = decl-name what = `@cds.on.insert` line = decl-line ).
        IF stampable[ name = user_field ]-edm <> `Edm.String` OR stampable[ name = user_field ]-length < 12.
          fail( message = |entity { decl-name }: { user_field } holds a user name, so it must be a character field of 12 or more| line = decl-line ).
        ENDIF.
      ENDLOOP.
      IF decl-etag IS NOT INITIAL.
        check_fields( names = VALUE #( ( decl-etag ) ) fields = entity-fields entity = decl-name what = `@odata.etag` line = decl-line ).
        " a stamp is set by ACAP on every write, so the client cannot send it
        ASSIGN entity-fields[ name = decl-etag ] TO FIELD-SYMBOL(<etag_field>).
        IF <etag_field>-edm = `Edm.DateTimeOffset`.
          <etag_field>-read_only = abap_true.
        ENDIF.
      ENDIF.
      check_fields( names = decl-read_only fields = entity-fields entity = decl-name what = `@readonly` line = decl-line ).
      " an association stands for the texts of its target
      LOOP AT VALUE zif_acap_model=>ty_compositions( ( LINES OF entity-associations ) ( LINES OF entity-collections ) ) INTO DATA(reached).
        IF line_exists( decl-searchable[ table_line = to_lower( reached-name ) ] )
            AND NOT line_exists( entity-fields[ name = to_lower( reached-name ) ] ).
          DELETE decl-searchable WHERE table_line = to_lower( reached-name ).
          APPEND reached-name TO entity-search_paths.
        ENDIF.
      ENDLOOP.
      check_fields( names = VALUE #( ( LINES OF decl-searchable ) ( LINES OF decl-not_searched ) )
                    fields = entity-fields entity = decl-name what = `@cds.search` line = decl-line ).
      entity-not_searched = decl-not_searched.
      entity-search_off = decl-search_off.
      describe_fields( EXPORTING decl = decl CHANGING entity = entity ).
      LOOP AT decl-enums INTO DATA(enum).
        check_fields( names = VALUE #( ( enum-field ) ) fields = entity-fields entity = decl-name
                      what = `enum` line = decl-line ).
        ASSIGN entity-fields[ name = enum-field ] TO FIELD-SYMBOL(<enum_field>).
        DATA(whole) = xsdbool( <enum_field>-edm = `Edm.Byte` OR <enum_field>-edm = `Edm.Int16`
                               OR <enum_field>-edm = `Edm.Int32` OR <enum_field>-edm = `Edm.Int64` ).
        IF <enum_field>-virtual = abap_true OR ( <enum_field>-edm <> `Edm.String` AND whole = abap_false ).
          fail( message = |entity { decl-name }: an enum is for a character or integer field, not { enum-field }| line = decl-line ).
        ENDIF.
        DATA(seen) = VALUE string_table( ).
        LOOP AT enum-values INTO DATA(allowed).
          IF line_exists( seen[ table_line = allowed-value ] ).
            fail( message = |entity { decl-name }: the enum of { enum-field } has the value '{ allowed-value }' twice| line = decl-line ).
          ENDIF.
          APPEND allowed-value TO seen.
          IF ( whole = abap_true AND NOT matches( val = allowed-value pcre = `-?[0-9]{1,18}` ) )
              OR ( whole = abap_false AND <enum_field>-length > 0 AND strlen( allowed-value ) > <enum_field>-length ).
            fail( message = |entity { decl-name }: the enum value '{ allowed-value }' does not fit into { enum-field }| line = decl-line ).
          ENDIF.
        ENDLOOP.
        <enum_field>-values = enum-values.
      ENDLOOP.
      " a singleton is one existing row
      IF decl-singleton = abap_true AND ( decl-insertable = abap_true OR decl-deletable = abap_true OR decl-upsert = abap_true
          OR decl-number_field IS NOT INITIAL OR decl-max_page_size > 0 ).
        fail( message = |entity { decl-name }: an @odata.singleton is one row that exists; it can be updated, nothing else| line = decl-line ).
      ENDIF.
      entity-singleton = decl-singleton.

      " every name listed in a key or field line is one of the entity
      LOOP AT decl-listed INTO DATA(shown_name).
        IF NOT line_exists( entity-fields[ name = to_lower( shown_name ) ] )
            AND NOT line_exists( entity-hidden[ name = to_lower( shown_name ) ] ).
          fail( message = |entity { decl-name }: { shown_name } is not a field| line = decl-line ).
        ENDIF.
      ENDLOOP.

      " streams leave the list of fields last, so that the checks above know them as fields
      LOOP AT decl-streams INTO DATA(stream).
        check_fields( names = VALUE #( ( stream-field ) ) fields = entity-fields entity = decl-name
                      what = `@Core.MediaType` line = decl-line ).
        IF stream-media_type IS INITIAL.
          fail( message = |entity { decl-name }: { stream-field } has a file name, media types or a size without @Core.MediaType (limits of a number: @assert.range)| line = decl-line ).
        ENDIF.
        DATA(content) = entity-fields[ name = stream-field ].
        IF content-type_kind <> cl_abap_typedescr=>typekind_xstring.
          fail( message = |entity { decl-name }: { stream-field } is a stream, so it must be a rawstring| line = decl-line ).
        ENDIF.
        IF content-is_key = abap_true OR stream-field = decl-etag
            OR line_exists( decl-required[ table_line = stream-field ] )
            OR line_exists( decl-immutable[ table_line = stream-field ] ).
          fail( message = |entity { decl-name }: a stream cannot be a key, @odata.etag, @mandatory or @Core.Immutable| line = decl-line ).
        ENDIF.
        LOOP AT VALUE string_table( ( stream-media_type ) ( stream-file_name ) ) INTO DATA(holder) WHERE table_line IS NOT INITIAL.
          check_fields( names = VALUE #( ( holder ) ) fields = entity-fields entity = decl-name
                        what = `@Core.MediaType` line = decl-line ).
          IF entity-fields[ name = holder ]-edm <> `Edm.String`.
            fail( message = |entity { decl-name }: { holder } holds a media type or file name, so it must be a character field|
                  line    = decl-line ).
          ENDIF.
        ENDLOOP.
        content-edm = `Edm.Stream`.
        content-media_type = stream-media_type.
        content-file_name = stream-file_name.
        content-accept = stream-accept.
        content-max_size = stream-max_size.
        content-inline = stream-inline.
        APPEND content TO entity-streams.
        DELETE entity-fields WHERE name = stream-field.
      ENDLOOP.
      IF decl-media_stream IS NOT INITIAL AND NOT line_exists( entity-streams[ name = decl-media_stream ] ).
        fail( message = |entity { decl-name }: @odata.mediaStream names a field with @Core.MediaType, not { decl-media_stream }| line = decl-line ).
      ENDIF.
      entity-media_stream = decl-media_stream.
      LOOP AT decl-asserts INTO DATA(assert).
        IF line_exists( entity-streams[ name = assert-field ] ).
          fail( message = |entity { decl-name }: a stream takes no @assert; write it at another field| line = assert-line ).
        ENDIF.
        check_fields( names = VALUE #( ( assert-field ) ) fields = entity-fields entity = decl-name what = `@assert` line = assert-line ).
      ENDLOOP.
      entity-asserts = decl-asserts.
      INSERT entity INTO TABLE result-entities.
    ENDLOOP.
    mark_multiplied( CHANGING service = result ).
    check_compositions( result ).
    check_associations( result ).
    resolve_hierarchies( EXPORTING declaration = declaration reader = reader CHANGING service = result ).
    resolve_views( EXPORTING declaration = declaration CHANGING service = result ).
    zcl_acap_assert=>check( result ).
    LOOP AT result-entities INTO DATA(searching) WHERE search_paths IS NOT INITIAL.
      LOOP AT searching-search_paths INTO DATA(search_path).
        IF zcl_acap_search=>condition_over( entity = searching service = result path = search_path ) IS INITIAL.
          fail( message = |entity { searching-name }: @cds.search: { search_path } leads to no text field| line = declaration-entities[ name = searching-name ]-line ).
        ENDIF.
      ENDLOOP.
    ENDLOOP.
    resolve_operations( EXPORTING declaration = declaration CHANGING service = result ).
    resolve_value_lists( EXPORTING declaration = declaration CHANGING service = result ).
    resolve_side_effects( CHANGING service = result ).
    resolve_aggregates( EXPORTING declaration = declaration CHANGING service = result ).
    " last: what the declaration names is checked without the drafts
    zcl_acap_draft_model=>resolve( EXPORTING declaration = declaration reader = reader CHANGING service = result ).
    check_restrictions( result ).
  ENDMETHOD.


  METHOD check_associations.
    LOOP AT service-entities INTO DATA(source).
      DATA(declared) = VALUE zif_acap_model=>ty_compositions( ( LINES OF source-associations ) ( LINES OF source-to_many ) ).
      " check_compositions( ) has looked at those of one
      DELETE declared WHERE owned = abap_true.
      LOOP AT declared INTO DATA(association).
        DATA(where) = |entity { source-name }: association { association-name }|.
        READ TABLE service-entities INTO DATA(target) WITH KEY name = association-target.
        IF sy-subrc <> 0.
          fail( message = |{ where } points to { association-target }, which is not declared; a service exposes the targets of its associations|
                line    = association-line ).
        ENDIF.
        IF line_exists( source-fields[ prop = association-name ] ) OR line_exists( source-compositions[ name = association-name ] ).
          fail( message = |{ where } has the name of a property or composition| line = association-line ).
        ENDIF.
        DATA(same_name) = 0.
        LOOP AT declared TRANSPORTING NO FIELDS WHERE name = association-name.
          same_name = same_name + 1.
        ENDLOOP.
        IF same_name > 1.
          fail( message = |{ where } is declared twice| line = association-line ).
        ENDIF.
        LOOP AT association-links INTO DATA(link).
          READ TABLE source-fields INTO DATA(own_field) WITH KEY name = link-parent_field.
          IF sy-subrc <> 0.
            fail( message = |{ where }: { link-parent_field } is not a field of { source-name }| line = association-line ).
          ENDIF.
          READ TABLE target-fields INTO DATA(target_field) WITH KEY name = link-child_field.
          IF sy-subrc <> 0.
            fail( message = |{ where }: { no_field( entity = target name = link-child_field ) }| line = association-line ).
          ENDIF.
          IF NOT ( is_plain( own_field ) AND is_plain( target_field ) ).
            fail( message = |{ where } can only link fields of the tables, not localized ones| line = association-line ).
          ENDIF.
          IF own_field-edm <> target_field-edm.
            fail( message = |{ where }: { link-parent_field } ({ own_field-edm }) and { link-child_field } ({ target_field-edm }) have different types|
                  line    = association-line ).
          ENDIF.
        ENDLOOP.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD resolve_hierarchies.
    LOOP AT declaration-entities INTO DATA(decl) WHERE is_hierarchy = abap_true.
      ASSIGN service-entities[ name = decl-name ] TO FIELD-SYMBOL(<entity>).
      DATA(where) = |entity { decl-name }: @hierarchy|.
      " the associations that lead from a node to its parent
      DATA(candidates) = VALUE zif_acap_model=>ty_compositions( ).
      LOOP AT <entity>-associations INTO DATA(association) WHERE target = decl-name AND owned = abap_false.
        IF lines( <entity>-keys ) = 1 AND lines( association-links ) = 1
            AND association-links[ 1 ]-child_field = <entity>-keys[ 1 ]
            AND association-links[ 1 ]-parent_field <> <entity>-keys[ 1 ].
          APPEND association TO candidates.
        ENDIF.
      ENDLOOP.
      IF decl-hierarchy_parent IS NOT INITIAL.
        DELETE candidates WHERE name <> decl-hierarchy_parent.
        IF candidates IS INITIAL.
          fail( message = |{ where }: { decl-hierarchy_parent } is not an association of { decl-name } to one { decl-name } over its single key field|
                line    = decl-line ).
        ENDIF.
      ELSEIF candidates IS INITIAL.
        fail( message = |{ where } needs a single key field and an association to the parent, such as: association Parent : { decl-name } on <parent field> = <key>|
              line    = decl-line ).
      ELSEIF lines( candidates ) > 1.
        fail( message = |{ where }: { concat_lines_of( table = VALUE string_table( FOR c IN candidates ( c-name ) ) sep = ` and ` ) } can lead to the parent; name one, as in @hierarchy: { candidates[ 1 ]-name }|
              line    = decl-line ).
      ENDIF.
      DATA(link) = candidates[ 1 ]-links[ 1 ].
      LOOP AT VALUE string_table( ( link-child_field ) ( link-parent_field ) ) INTO DATA(name).
        DATA(field) = <entity>-fields[ name = name ].
        IF NOT is_plain( field ).
          fail( message = |{ where }: { field-prop } must be a field of { <entity>-source }| line = decl-line ).
        ENDIF.
        CASE field-edm.
          WHEN `Edm.Guid` OR `Edm.Byte` OR `Edm.Int16` OR `Edm.Int32` OR `Edm.Int64`.
          WHEN `Edm.String`.
            IF field-length < 1 OR field-length > 128.
              fail( message = |{ where }: { field-prop } is longer than 128 characters| line = decl-line ).
            ENDIF.
          WHEN OTHERS.
            fail( message = |{ where }: { field-prop } must be a text, a whole number or a UUID| line = decl-line ).
        ENDCASE.
      ENDLOOP.
      " the database compares no numbers of different sizes in a hierarchy
      IF <entity>-fields[ name = link-child_field ]-edm <> <entity>-fields[ name = link-parent_field ]-edm.
        fail( message = |{ where }: { link-child_field } and { link-parent_field } must have the same type| line = decl-line ).
      ENDIF.
      IF <entity>-singleton = abap_true.
        fail( message = |{ where } belongs to a set, not to a singleton| line = decl-line ).
      ENDIF.
      " the hierarchies of ABAP SQL follow an association of the table entity to itself
      DATA(source) = to_upper( <entity>-source ).
      DATA(cds_name) = |_{ candidates[ 1 ]-name }|.
      IF reader->has_association( source = source name = cds_name target_field = link-child_field ) = abap_false.
        fail( message = |{ where } needs this line in { source }: { cds_name } : association of many to one { source } on { cds_name }.{ link-child_field } = $projection.{ link-parent_field };|
              line    = decl-line ).
      ENDIF.
      <entity>-hierarchy = VALUE #( qualifier    = |{ decl-name }Hierarchy|
                                    node         = link-child_field
                                    parent       = candidates[ 1 ]-name
                                    parent_field = link-parent_field ).

      " the names are those of CAP, the types those of the vocabulary
      LOOP AT VALUE string_table( ( `LimitedDescendantCount` ) ( `DistanceFromRoot` ) ( `DrillState` ) ( `LimitedRank` ) ) INTO DATA(element).
        IF line_exists( <entity>-fields[ prop = element ] ) OR line_exists( <entity>-fields[ name = to_lower( element ) ] )
            OR line_exists( <entity>-hidden[ name = to_lower( element ) ] )
            OR line_exists( <entity>-associations[ name = element ] ) OR line_exists( <entity>-collections[ name = element ] ).
          fail( message = |{ where } adds { element }, but { decl-name } has something of this name| line = decl-line ).
        ENDIF.
        INSERT VALUE zif_acap_model=>ty_field(
                 name      = to_lower( element )
                 prop      = element
                 edm       = COND #( WHEN element = `DrillState` THEN `Edm.String` ELSE `Edm.Int64` )
                 read_only = abap_true
                 virtual   = abap_true
                 of_tree   = abap_true
                 type_kind = COND #( WHEN element = `DrillState` THEN cl_abap_typedescr=>typekind_string ) )
          INTO TABLE <entity>-fields.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD check_paths.
    DATA(refused) = VALUE string_table(
      ( decl-etag ) ( decl-number_field ) ( decl-created_at ) ( decl-created_by ) ( decl-changed_at ) ( decl-changed_by )
      ( LINES OF decl-required ) ( LINES OF decl-immutable ) ( LINES OF decl-localized )
      ( LINES OF VALUE string_table( FOR range IN decl-ranges ( range-field ) ) )
      ( LINES OF VALUE string_table( FOR format IN decl-formats ( format-field ) ) )
      ( LINES OF VALUE string_table( FOR assert IN decl-asserts ( assert-field ) ) )
      ( LINES OF VALUE string_table( FOR enum IN decl-enums ( enum-field ) ) )
      ( LINES OF VALUE string_table( FOR rename IN decl-renames ( rename-field ) ) ) ).
    LOOP AT decl-streams INTO DATA(stream).
      APPEND LINES OF VALUE string_table( ( stream-field ) ( stream-media_type ) ( stream-file_name ) ) TO refused.
    ENDLOOP.
    LOOP AT decl-paths INTO DATA(path).
      IF line_exists( refused[ table_line = path-name ] ).
        fail( message = |entity { decl-name }: { path-prop } is { COND string( WHEN path-path = `=` THEN `calculated` ELSE `a field of another entity` ) }; it takes titles, @readonly, @cds.search, @Common.Text and value lists only|
              line    = path-line ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD is_plain.
    result = xsdbool( field-path IS INITIAL AND field-localized = abap_false ).
  ENDMETHOD.


  METHOD open_keys.
    LOOP AT target-keys INTO DATA(key).
      IF NOT line_exists( links[ child_field = key ] ).
        result = result && COND string( WHEN result IS NOT INITIAL THEN `, ` ) && target-fields[ name = key ]-prop.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD follow.
    IF depth > 10.
      fail( message = |{ where } leads back to itself| line = line ).
    ENDIF.
    SPLIT path AT `/` INTO TABLE DATA(steps).
    DATA(last) = steps[ lines( steps ) ].
    DELETE steps INDEX lines( steps ).
    result = VALUE #( entity = entity alias = alias at = at steps = lines( steps ) ).
    LOOP AT steps INTO DATA(step).
      READ TABLE result-entity-associations INTO DATA(navigation) WITH KEY name = step.
      IF sy-subrc <> 0.
        READ TABLE result-entity-collections INTO navigation WITH KEY name = step.
      ENDIF.
      IF sy-subrc <> 0.
        fail( message = |{ where }: { result-entity-name } has no association or composition { step }| line = line ).
      ENDIF.
      IF result-first IS INITIAL.
        result-first = navigation.
      ENDIF.
      DATA(target) = service-entities[ name = navigation-target ].
      IF target-multiplied = abap_true.
        fail( message = |{ where }: { target-name } has a field over a to-many path itself| line = line ).
      ENDIF.
      result-at = COND #( WHEN result-at IS INITIAL THEN step ELSE |{ result-at }/{ step }| ).
      IF navigation-many = abap_true.
        LOOP AT view-joins TRANSPORTING NO FIELDS WHERE many = abap_true AND path <> result-at.
          fail( message = |{ where }: the fields of an entity can go through one to-many association or composition only| line = line ).
        ENDLOOP.
      ELSEIF open_keys( links = navigation-links target = target ) IS NOT INITIAL.
        fail( message = |{ where }: the links of { step } do not name the whole key of { target-name }, so it can lead to several|
              line    = line ).
      ENDIF.
      READ TABLE view-joins INTO DATA(join) WITH KEY path = result-at.
      IF sy-subrc <> 0.
        join = VALUE #( path   = result-at
                        alias  = |o{ lines( view-joins ) + 1 }|
                        parent = result-alias
                        source = to_upper( target-source )
                        links  = navigation-links
                        many   = navigation-many ).
        APPEND join TO view-joins.
      ENDIF.
      result-alias = join-alias.
      result-entity = target.
    ENDLOOP.

    DATA(prop) = property_of( entity = result-entity name = last ).
    IF prop IS INITIAL.
      fail( message = |{ where }: { no_field( entity = result-entity name = to_lower( last ) ) }| line = line ).
    ENDIF.
    result-direct = result-entity-fields[ prop = prop ].
    result-owner = result-entity.
    result-field = result-direct.
    IF result-direct-virtual = abap_true.
      fail( message = |{ where }: { prop } is a virtual property| line = line ).
    ENDIF.
    IF result-direct-path = `=`.
      fail( message = |{ where }: { prop } of { result-entity-name } is calculated there; calculate it here too| line = line ).
    ENDIF.
    IF result-direct-path IS NOT INITIAL.
      DATA(behind) = follow( EXPORTING service = service entity = result-entity path = result-direct-path
                                       alias = result-alias at = result-at where = where line = line depth = depth + 1
                             CHANGING  view = view ).
      result-field = behind-field.
      result-entity = behind-entity.
      result-alias = behind-alias.
      result-at = behind-at.
    ENDIF.
  ENDMETHOD.


  METHOD translate.
    DATA(where) = |entity { entity-name }: localized { field-prop }|.
    READ TABLE entity-collections INTO DATA(texts) WITH KEY name = `texts`.
    IF sy-subrc <> 0.
      fail( message = |{ where } needs composition texts : <Entity>[] on <key> = <key>; the key of that entity has the field locale too|
            line    = line ).
    ENDIF.
    DATA(target) = service-entities[ name = texts-target ].
    IF open_keys( links = texts-links target = target ) <> `locale`.
      fail( message = |{ where }: the key of { target-name } must be the fields that texts links, and locale| line = line ).
    ENDIF.
    DATA(locale) = target-fields[ name = `locale` ].
    READ TABLE target-fields INTO DATA(translation) WITH KEY prop = field-prop.
    IF sy-subrc <> 0 OR translation-path IS NOT INITIAL OR translation-virtual = abap_true OR translation-localized = abap_true
        OR translation-type_kind <> field-type_kind OR translation-length > field-length OR locale-type_kind <> cl_abap_typedescr=>typekind_char.
      fail( message = |{ where }: { target-name } needs a field { field-prop } of the same type, not longer, and locale as a character field|
            line    = line ).
    ENDIF.
    DATA(path) = |{ at }#texts|.
    READ TABLE view-joins INTO DATA(join) WITH KEY path = path.
    IF sy-subrc <> 0.
      join = VALUE #( path          = path
                      alias         = |t{ lines( view-joins ) + 1 }|
                      parent        = alias
                      source        = to_upper( target-source )
                      links         = texts-links
                      locale_length = locale-length ).
      APPEND join TO view-joins.
    ENDIF.
    text_alias = join-alias.
    text_column = translation-name.
  ENDMETHOD.


  METHOD mark_multiplied.
    DATA(known) = service.
    LOOP AT service-entities ASSIGNING FIELD-SYMBOL(<entity>).
      LOOP AT <entity>-fields INTO DATA(field) WHERE path IS NOT INITIAL.
        SPLIT field-path AT `/` INTO TABLE DATA(steps).
        DATA(current) = known-entities[ name = <entity>-name ].
        LOOP AT steps INTO DATA(step) TO lines( steps ) - 1.
          IF line_exists( current-collections[ name = step ] ).
            <entity>-multiplied = abap_true.
            EXIT.
          ENDIF.
          " a wrong name is reported later
          READ TABLE current-associations INTO DATA(navigation) WITH KEY name = step.
          IF sy-subrc = 0.
            READ TABLE known-entities INTO current WITH KEY name = navigation-target.
          ENDIF.
          IF sy-subrc <> 0.
            EXIT.
          ENDIF.
        ENDLOOP.
      ENDLOOP.
      IF <entity>-multiplied = abap_false.
        CONTINUE.
      ENDIF.
      " nothing is written through it, so it owns nothing: its compositions are read like associations, and the
      " targets keep the parent that writes them
      LOOP AT <entity>-compositions INTO DATA(composition) WHERE many = abap_true.
        composition-owned = abap_false.
        APPEND composition TO <entity>-to_many.
      ENDLOOP.
      LOOP AT <entity>-associations ASSIGNING FIELD-SYMBOL(<navigation>).
        <navigation>-owned = abap_false.
      ENDLOOP.
      LOOP AT <entity>-collections ASSIGNING <navigation>.
        <navigation>-owned = abap_false.
      ENDLOOP.
      CLEAR <entity>-compositions.
    ENDLOOP.
  ENDMETHOD.


  METHOD expression_source.
    CLEAR aliases.
    result = VALUE #( name = entity-name source = entity-source keys = entity-keys ).
    " the columns of the table by their own name, and by the one they are renamed to
    LOOP AT VALUE zif_acap_model=>ty_fields( ( LINES OF entity-fields ) ( LINES OF entity-hidden ) ) INTO DATA(field)
        WHERE virtual = abap_false AND path IS INITIAL AND edm IS NOT INITIAL AND edm <> `Edm.Stream`.
      DATA(renamed) = to_lower( field-prop ).
      field-prop = to_lower( field-name ).
      field-localized = abap_false.
      INSERT field INTO TABLE result-fields.
      IF renamed <> field-prop AND NOT line_exists( entity-fields[ name = renamed ] ) AND NOT line_exists( entity-hidden[ name = renamed ] ).
        field-prop = renamed.
        INSERT field INTO TABLE result-fields.
      ENDIF.
    ENDLOOP.
    LOOP AT uses INTO DATA(use).
      DATA(word) = |zp{ sy-tabix }|.
      DATA(end) = follow( EXPORTING service = service entity = entity path = use
                                    where = |{ where }: { replace( val = use sub = `/` with = `.` occ = 0 ) }| line = line
                          CHANGING  view = view ).
      IF line_exists( view-joins[ alias = end-alias many = abap_true ] ).
        fail( message = |{ where }: { replace( val = use sub = `/` with = `.` occ = 0 ) } leads to many entities| line = line ).
      ENDIF.
      field = end-field.
      field-name = word.
      field-prop = word.
      " it is null when there is no such entity
      field-path = use.
      INSERT field INTO TABLE result-fields.
      APPEND VALUE #( field = word prop = |{ end-alias }~{ end-field-name }| ) TO aliases.
    ENDLOOP.
  ENDMETHOD.


  METHOD with_aliases.
    result = sql.
    LOOP AT aliases INTO DATA(alias).
      result = replace( val = result pcre = |p~{ alias-field }\\b| with = alias-prop occ = 0 ).
    ENDLOOP.
  ENDMETHOD.


  METHOD calculate.
    DATA(where) = |entity { entity-name }: { path-prop }|.
    DATA aliases TYPE zif_acap_model=>ty_renames.
    DATA(sources) = expression_source( EXPORTING service = service entity = entity uses = path-uses where = where line = path-line
                                       IMPORTING aliases = aliases
                                       CHANGING  view = view ).
    DATA(wanted) = COND string( WHEN path-type IS NOT INITIAL THEN primitive( path-type ) ).
    IF path-type IS NOT INITIAL AND wanted IS INITIAL.
      fail( message = |{ where }: { path-type } is no type; use String(60), Integer, Int64, Decimal(9,2), Double, Boolean, Date or DateTime| line = path-line ).
    ENDIF.
    TRY.
        DATA(items) = zcl_acap_filter=>compute( text = |{ path-expression } as zcalculated| entity = sources ).
      CATCH zcx_axp_http_error INTO DATA(error).
        fail( message = |{ where }: { replace( val = replace( val = error->message sub = `$filter: ` with = `` )
                                               sub = `in $compute` with = `here` ) }| line = path-line ).
    ENDTRY.
    DATA(sql) = with_aliases( sql = items[ 1 ]-sql aliases = aliases ).
    DATA(edm) = items[ 1 ]-edm.
    DATA(is_number) = xsdbool( edm = `Edm.Byte` OR edm = `Edm.Int16` OR edm = `Edm.Int32` OR edm = `Edm.Int64`
                               OR edm = `Edm.Decimal` OR edm = `Edm.Double` ).
    IF is_number = abap_true.
      CASE wanted.
        WHEN ``.
          edm = COND #( WHEN edm = `Edm.Decimal` OR edm = `Edm.Double` THEN edm ELSE `Edm.Int64` ).
        WHEN `Edm.Int32` OR `Edm.Int64`.
          edm = `Edm.Int64`.
          sql = |cast( { sql } as int8 )|.
        WHEN `Edm.Double`.
          edm = wanted.
          sql = |cast( { sql } as fltp )|.
        WHEN `Edm.Decimal`.
          edm = wanted.
          IF path-length > 0.
            IF path-length > 31 OR path-decimals > nmin( val1 = path-length val2 = 14 ).
              fail( message = |{ where }: Decimal takes up to 31 digits, 14 of them behind the point| line = path-line ).
            ENDIF.
            sql = |cast( { sql } as dec( { path-length }, { path-decimals } ) )|.
          ELSE.
            sql = |cast( { sql } as dec( 31, 6 ) )|.
          ENDIF.
        WHEN OTHERS.
          fail( message = |{ where } is a number, not { path-type }| line = path-line ).
      ENDCASE.
    ELSEIF wanted IS NOT INITIAL AND wanted <> edm.
      fail( message = |{ where } is { edm }, not { path-type }| line = path-line ).
    ENDIF.

    field-edm = edm.
    CASE edm.
      WHEN `Edm.Int64`.
        field-type_kind = cl_abap_typedescr=>typekind_int8.
      WHEN `Edm.Decimal`.
        field-type_kind = cl_abap_typedescr=>typekind_packed.
        field-length = COND #( WHEN path-length > 0 THEN path-length ELSE 31 ).
        field-decimals = COND #( WHEN path-length > 0 THEN path-decimals ELSE 6 ).
      WHEN `Edm.Double`.
        field-type_kind = cl_abap_typedescr=>typekind_float.
      WHEN `Edm.Date`.
        field-type_kind = cl_abap_typedescr=>typekind_date.
      WHEN `Edm.DateTimeOffset`.
        field-type_kind = cl_abap_typedescr=>typekind_utclong.
      WHEN `Edm.Guid`.
        field-type_kind = cl_abap_typedescr=>typekind_hex.
        field-length = 16.
      WHEN `Edm.Boolean`.
        field-type_kind = cl_abap_typedescr=>typekind_char.
        field-length = 1.
      WHEN `Edm.String`.
        " 255 as in CAP
        field-type_kind = cl_abap_typedescr=>typekind_char.
        field-length = COND #( WHEN path-length > 0 THEN path-length ELSE 255 ).
        IF field-length > 1333.
          fail( message = |{ where }: String takes up to 1333 characters| line = path-line ).
        ENDIF.
      WHEN OTHERS.
        fail( message = |{ where }: a calculated field cannot be { edm }| line = path-line ).
    ENDCASE.
    IF field-is_key = abap_true.
      fail( message = |{ where } is calculated, so it cannot be a key| line = path-line ).
    ENDIF.
    field-read_only = abap_true.
    APPEND VALUE #( name = field-name expression = sql ) TO columns.
    IF edm <> `Edm.Boolean`.
      field-missing = |zn_c{ lines( columns ) }|.
      APPEND VALUE #( name = field-missing expression = sql is_missing = abap_true ) TO columns.
    ENDIF.
  ENDMETHOD.


  METHOD resolve_views.
    " what follow( ) reads must not change meanwhile
    DATA(known) = service.
    DATA aliases TYPE zif_acap_model=>ty_renames.
    LOOP AT service-entities ASSIGNING FIELD-SYMBOL(<entity>).
      DATA(decl) = declaration-entities[ name = <entity>-name ].
      IF decl-paths IS INITIAL AND decl-localized IS INITIAL AND decl-condition IS INITIAL.
        CONTINUE.
      ENDIF.
      DATA(entity) = known-entities[ name = <entity>-name ].
      DATA(view) = VALUE zif_acap_model=>ty_view( ).
      DATA(columns) = VALUE zif_acap_model=>ty_view_columns( ).
      DATA text_alias TYPE string.
      DATA text_column TYPE string.
      " the key of the to-many target, as far as the key of this entity holds it
      DATA(taken) = VALUE string_table( ).

      LOOP AT <entity>-fields ASSIGNING FIELD-SYMBOL(<field>) WHERE virtual = abap_false.
        CLEAR: text_alias, text_column.
        IF <field>-path IS INITIAL.
          IF <field>-localized = abap_true.
            translate( EXPORTING service = known entity = entity field = <field> alias = `p` at = `` line = decl-line
                       IMPORTING text_alias = text_alias text_column = text_column
                       CHANGING  view = view ).
          ENDIF.
          APPEND VALUE #( name = <field>-name alias = `p` column = <field>-name
                          text_alias = text_alias text_column = text_column ) TO columns.
          CONTINUE.
        ENDIF.

        IF <field>-path = `=`.
          calculate( EXPORTING service = known entity = entity path = decl-paths[ name = <field>-name ]
                     CHANGING  field = <field> view = view columns = columns ).
          CONTINUE.
        ENDIF.

        DATA(line) = decl-paths[ name = <field>-name ]-line.
        DATA(where) = |entity { <entity>-name }: { replace( val = <field>-path sub = `/` with = `.` occ = 0 ) }|.
        DATA(end) = follow( EXPORTING service = known entity = entity path = <field>-path where = where line = line
                            CHANGING  view = view ).
        IF end-field-localized = abap_true.
          translate( EXPORTING service = known entity = end-entity field = end-field alias = end-alias at = end-at line = line
                     IMPORTING text_alias = text_alias text_column = text_column
                     CHANGING  view = view ).
        ENDIF.
        APPEND VALUE #( name = <field>-name alias = end-alias column = end-field-name
                        text_alias = text_alias text_column = text_column ) TO columns.
        <field>-type_kind = end-field-type_kind.
        <field>-length = end-field-length.
        <field>-decimals = end-field-decimals.
        <field>-edm = end-field-edm.
        <field>-origin = end-entity-source.
        <field>-origin_field = end-field-name.
        " titles come with the field, as in CAP
        IF <field>-title IS INITIAL.
          <field>-title = end-direct-title.
        ENDIF.
        IF <field>-description IS INITIAL.
          <field>-description = end-direct-description.
        ENDIF.

        IF <field>-is_key = abap_true.
          DATA(own_key) = abap_false.
          LOOP AT view-joins TRANSPORTING NO FIELDS WHERE many = abap_true AND alias = end-alias.
            own_key = end-direct-is_key.
          ENDLOOP.
          IF own_key = abap_false.
            fail( message = |{ where } cannot be a key: only the key of the entity behind a to-many path can| line = line ).
          ENDIF.
          APPEND end-direct-prop TO taken.
        ELSE.
          <field>-missing = |zn_{ end-alias }|.
          IF NOT line_exists( columns[ name = <field>-missing ] ).
            APPEND VALUE #( name = <field>-missing alias = end-alias column = end-entity-keys[ 1 ] is_missing = abap_true ) TO columns.
          ENDIF.
        ENDIF.

        " as in CAP: what a composition of one leads to belongs to the entity, so it is written with it
        IF <entity>-multiplied = abap_false AND <field>-read_only = abap_false
            AND end-steps = 1 AND end-first-owned = abap_true AND end-first-many = abap_false
            AND end-direct-path IS INITIAL AND end-direct-is_key = abap_false AND end-direct-read_only = abap_false
            AND end-owner-updatable = abap_true.
          <field>-via = end-first-name.
          <field>-via_prop = end-direct-prop.
        ELSE.
          <field>-read_only = abap_true.
        ENDIF.
      ENDLOOP.

      LOOP AT <entity>-streams INTO DATA(stream).
        APPEND VALUE #( name = stream-name alias = `p` column = stream-name ) TO columns.
      ENDLOOP.
      view-columns = columns.
      IF decl-condition IS NOT INITIAL.
        where = |entity { <entity>-name }: where|.
        " what is written below a parent would be lost without a word when the condition hides it
        LOOP AT known-entities INTO DATA(owner).
          IF line_exists( owner-compositions[ target = <entity>-name ] ).
            fail( message = |{ where } is not possible on the target of a composition ({ owner-name }); use an association| line = decl-condition-line ).
          ENDIF.
        ENDLOOP.
        IF decl-is_hierarchy = abap_true.
          fail( message = |{ where } is not possible together with @hierarchy: nodes would lose their parent| line = decl-condition-line ).
        ENDIF.
        DATA(sources) = expression_source( EXPORTING service = known entity = entity uses = decl-condition-uses where = where
                                                     line = decl-condition-line
                                           IMPORTING aliases = aliases
                                           CHANGING  view = view ).
        TRY.
            view-condition = with_aliases( sql = zcl_acap_filter=>parse( text = decl-condition-expression entity = sources
                                                                         embedded = abap_true )-where
                                           aliases = aliases ).
          CATCH zcx_axp_http_error INTO DATA(condition_error).
            fail( message = |{ where }: { replace( val = condition_error->message sub = `$filter: ` with = `` ) }| line = decl-condition-line ).
        ENDTRY.
      ENDIF.
      <entity>-view = view.
      IF <entity>-multiplied = abap_false.
        CONTINUE.
      ENDIF.

      DATA(join) = view-joins[ many = abap_true ].
      where = |entity { <entity>-name } has a row for each { replace( val = join-path sub = `/` with = `.` occ = 0 ) }|.
      IF decl-wants_writes = abap_true.
        fail( message = |{ where }: it is read only| line = decl-line ).
      ENDIF.
      IF <entity>-singleton = abap_true.
        fail( message = |{ where }: it cannot be a singleton| line = decl-line ).
      ENDIF.
      DATA(current) = entity.
      SPLIT join-path AT `/` INTO TABLE DATA(steps).
      LOOP AT steps INTO DATA(step).
        READ TABLE current-associations INTO DATA(navigation) WITH KEY name = step.
        IF sy-subrc <> 0.
          navigation = current-collections[ name = step ].
        ENDIF.
        current = known-entities[ name = navigation-target ].
      ENDLOOP.
      SPLIT open_keys( links = navigation-links target = current ) AT `, ` INTO TABLE DATA(needed).
      LOOP AT needed INTO DATA(key) WHERE table_line IS NOT INITIAL.
        IF NOT line_exists( taken[ table_line = key ] ).
          fail( message = |{ where }, so its key needs { replace( val = join-path sub = `/` with = `.` occ = 0 ) }.{ key }| line = decl-line ).
        ENDIF.
      ENDLOOP.
      CLEAR: <entity>-insertable, <entity>-updatable, <entity>-deletable, <entity>-upsert.
    ENDLOOP.

    LOOP AT service-entities INTO entity.
      LOOP AT entity-compositions INTO DATA(composition).
        IF service-entities[ name = composition-target ]-multiplied = abap_true.
          fail( message = |entity { entity-name }: composition { composition-name } leads to { composition-target }, which is read only because of its to-many path; use an association|
                line    = composition-line ).
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD primitive.
    result = SWITCH #( to_lower( type )
                       WHEN `string`   THEN `Edm.String`
                       WHEN `integer`  THEN `Edm.Int32`
                       WHEN `int64`    THEN `Edm.Int64`
                       WHEN `decimal`  THEN `Edm.Decimal`
                       WHEN `double`   THEN `Edm.Double`
                       WHEN `boolean`  THEN `Edm.Boolean`
                       WHEN `date`     THEN `Edm.Date`
                       WHEN `time`     THEN `Edm.TimeOfDay`
                       WHEN `datetime` THEN `Edm.DateTimeOffset`
                       WHEN `uuid`     THEN `Edm.Guid`
                       ELSE `` ).
  ENDMETHOD.


  METHOD check_restrictions.
    DATA(access) = NEW zcl_acap_access( ).
    LOOP AT service-entities INTO DATA(entity).
      LOOP AT entity-restrictions INTO DATA(restriction).
        LOOP AT restriction-events INTO DATA(event).
          IF event <> `*` AND event <> `READ` AND event <> `CREATE` AND event <> `UPDATE` AND event <> `DELETE`
              AND event <> `WRITE`.
            DATA(known) = abap_false.
            LOOP AT service-operations INTO DATA(operation).
              IF to_upper( operation-name ) = event AND operation-entity = entity-name.
                known = abap_true.
              ENDIF.
            ENDLOOP.
            IF known = abap_false.
              RAISE EXCEPTION NEW zcx_acap_declaration(
                message = |@restrict: { event } is no event and no operation of { entity-name }| line = restriction-line ).
            ENDIF.
          ENDIF.
        ENDLOOP.
        IF restriction-condition IS INITIAL.
          CONTINUE.
        ENDIF.
        DATA(condition) = access->resolve( entity = entity condition = restriction-condition ).
        IF condition CS `$user`.
          RAISE EXCEPTION NEW zcx_acap_declaration(
            message = `@restrict: write $user, or <property> in $user.<attribute>` line = restriction-line ).
        ENDIF.
        TRY.
            zcl_acap_filter=>parse( text = condition entity = entity service = service ).
          CATCH zcx_axp_http_error INTO DATA(error).
            RAISE EXCEPTION NEW zcx_acap_declaration( message = |@restrict of { entity-name }: { error->get_text( ) }|
                                                      line    = restriction-line ).
        ENDTRY.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD resolve_type.
    param-edm = primitive( param-type ).
    IF param-edm IS NOT INITIAL.
      RETURN.
    ENDIF.
    IF NOT ( line_exists( service-types[ name = param-type ] )
             OR line_exists( service-entities[ name = param-type internal = abap_false ] ) ) OR param-length > 0.
      fail( message = |{ where } has the type { param-type }; use String, Integer, Int64, Decimal, Double, Boolean, Date, Time, DateTime or UUID|
                   && |, a declared type or an entity|
            line    = line ).
    ENDIF.
    param-structure = param-type.
  ENDMETHOD.


  METHOD resolve_types.
    service-types = declaration-types.
    DATA(done) = service.
    LOOP AT service-types ASSIGNING FIELD-SYMBOL(<type>).
      IF line_exists( service-entities[ name = <type>-name ] ) OR primitive( <type>-name ) IS NOT INITIAL.
        fail( message = |type { <type>-name } has the name of an entity or of a built-in type| line = <type>-line ).
      ENDIF.
      LOOP AT <type>-fields ASSIGNING FIELD-SYMBOL(<field>).
        resolve_type( EXPORTING where = |type { <type>-name }: { <field>-name }| line = <type>-line service = done
                      CHANGING  param = <field> ).
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD resolve_operations.
    resolve_types( EXPORTING declaration = declaration CHANGING service = service ).
    LOOP AT declaration-operations INTO DATA(operation).
      DATA(kind) = COND string( WHEN operation-is_function = abap_true THEN `function` ELSE `action` ).
      IF line_exists( service-entities[ name = operation-name ] ).
        fail( message = |{ kind } { operation-name } has the name of an entity| line = operation-line ).
      ENDIF.
      IF operation-entity IS NOT INITIAL.
        READ TABLE service-entities INTO DATA(bound) WITH KEY name = operation-entity.
        IF sy-subrc <> 0.
          fail( message = |{ kind } { operation-name } is bound to { operation-entity }, which is not declared| line = operation-line ).
        ENDIF.
        IF operation-collection = abap_true AND bound-singleton = abap_true.
          fail( message = |{ kind } { operation-name }: { operation-entity } is a singleton, so write it without []| line = operation-line ).
        ENDIF.
        IF line_exists( bound-fields[ prop = operation-name ] ) OR line_exists( bound-compositions[ name = operation-name ] ).
          fail( message = |{ kind } { operation-name } has the name of a property of { operation-entity }| line = operation-line ).
        ENDIF.
      ELSEIF operation-collection = abap_true.
        fail( message = |{ kind } { operation-name }: [] needs an entity (on <Entity>[])| line = operation-line ).
      ENDIF.
      LOOP AT operation-params ASSIGNING FIELD-SYMBOL(<param>).
        resolve_type( EXPORTING where   = |{ kind } { operation-name }: parameter { <param>-name }|
                                line    = operation-line
                                service = service
                      CHANGING  param   = <param> ).
      ENDLOOP.
      IF operation-returns IS NOT INITIAL.
        operation-returns_edm = primitive( operation-returns ).
        operation-result-edm = operation-returns_edm.
        IF operation-returns_edm IS INITIAL.
          IF line_exists( service-entities[ name = operation-returns ] ).
            operation-returns_entity = operation-returns.
          ELSEIF NOT line_exists( service-types[ name = operation-returns ] ).
            fail( message = |{ kind } { operation-name } returns { operation-returns }, which is neither a type nor a declared entity|
                  line = operation-line ).
          ENDIF.
          operation-result-structure = operation-returns.
        ENDIF.
      ENDIF.
      IF operation-is_function = abap_true AND operation-returns IS INITIAL.
        fail( message = |function { operation-name } needs returns <Type>| line = operation-line ).
      ENDIF.
      INSERT operation INTO TABLE service-operations.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.
