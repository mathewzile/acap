"! What @odata.draft.enabled adds to the model of a service. The entity and everything below it through compositions
"! is then read from its table and from the table of its drafts together, told apart by the key IsActiveEntity.
"! Writes do not use that model: ACTIVE( ) gives the one without drafts, DRAFTS( ) the one whose entities
"! <Entity>.drafts are the draft tables, so that the same code writes both
CLASS zcl_acap_draft_model DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    CONSTANTS:
      "! Ends the name of the entity that stands for the drafts, as in CAP: Projects.drafts
      suffix     TYPE string VALUE `.drafts`,
      flag       TYPE string VALUE `isactiveentity`,
      uuid       TYPE string VALUE `draftuuid`,
      has_active TYPE string VALUE `hasactiveentity`,
      messages   TYPE string VALUE `draftmessages`,
      admin      TYPE string VALUE `DraftAdministrativeData`,
      "! X when the user sees the other version too: SiblingEntity is not null
      own_sibling TYPE string VALUE `zownsibling`,
      "! A user keeps a draft for this long after the last change; then another one may replace it
      lock_seconds TYPE i VALUE 900.

    "! Adds the drafts to a finished model; without @odata.draft.enabled it stays as it is
    CLASS-METHODS resolve
      IMPORTING declaration TYPE zif_acap_model=>ty_declaration
                reader      TYPE REF TO zif_acap_meta_reader
      CHANGING  service     TYPE zif_acap_model=>ty_service
      RAISING   zcx_acap_declaration.

    "! The model as declared, without drafts
    CLASS-METHODS active
      IMPORTING service       TYPE zif_acap_model=>ty_service
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_service.

    "! The same with an entity <Entity>.drafts for each draft table. Nothing is mandatory or limited there: a
    "! draft may be unfinished
    CLASS-METHODS drafts
      IMPORTING service       TYPE zif_acap_model=>ty_service
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_service.

    "! The model without drafts for the step that makes a draft active: what handlers put into read-only fields of
    "! the draft is taken over, and a number the draft has already got is kept
    CLASS-METHODS activation
      IMPORTING service       TYPE zif_acap_model=>ty_service
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_service.

    "! The links as declared
    CLASS-METHODS links_of
      IMPORTING navigation    TYPE zif_acap_model=>ty_composition
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_links.

    "! IsActiveEntity=false
    CLASS-METHODS is_draft
      IMPORTING keys          TYPE zif_acap_url=>ty_keys
      RETURNING VALUE(result) TYPE abap_bool.

    "! The keys without IsActiveEntity
    CLASS-METHODS own_keys
      IMPORTING keys          TYPE zif_acap_url=>ty_keys
      RETURNING VALUE(result) TYPE zif_acap_url=>ty_keys.

    "! The keys with IsActiveEntity, if the entity has drafts and they do not name it already
    CLASS-METHODS flagged
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                keys          TYPE zif_acap_url=>ty_keys
                active        TYPE abap_bool
      RETURNING VALUE(result) TYPE zif_acap_url=>ty_keys.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_column,
        entity TYPE string,
        name   TYPE string,
      END OF ty_column,
      ty_columns TYPE STANDARD TABLE OF ty_column WITH EMPTY KEY.
    "! In front of a column that repeats another one for active rows and is null for drafts
    CONSTANTS active_prefix TYPE string VALUE `zk_`.

    CLASS-METHODS fail
      IMPORTING message TYPE string
                line    TYPE i
      RAISING   zcx_acap_declaration.
    "! The entity and what is below it, each with its draft table
    CLASS-METHODS add_tree
      IMPORTING declaration TYPE zif_acap_model=>ty_declaration
                reader      TYPE REF TO zif_acap_meta_reader
                root        TYPE string
                name        TYPE string
      CHANGING  service     TYPE zif_acap_model=>ty_service
      RAISING   zcx_acap_declaration.
    "! The draft table has every column of the table entity, and the two of its own
    CLASS-METHODS check_table
      IMPORTING decl   TYPE zif_acap_model=>ty_decl_entity
                reader TYPE REF TO zif_acap_meta_reader
      RAISING   zcx_acap_declaration.
    "! Inside a tree a draft leads to drafts and an active entity to active ones; from outside a link leads to
    "! active entities only. wanted: the columns that such links need
    CLASS-METHODS link
      IMPORTING service     TYPE zif_acap_model=>ty_service
                root        TYPE string
      CHANGING  navigations TYPE zif_acap_model=>ty_compositions
                wanted      TYPE ty_columns.
    CLASS-METHODS unlink
      CHANGING navigations TYPE zif_acap_model=>ty_compositions.
    CLASS-METHODS extend
      IMPORTING service TYPE zif_acap_model=>ty_service
                wanted  TYPE ty_columns
      CHANGING  entity  TYPE zif_acap_model=>ty_entity.
    "! sql: the active rows and the drafts of the user as one statement; active_sql: for a user without drafts
    CLASS-METHODS sql_of
      IMPORTING entity     TYPE zif_acap_model=>ty_entity
                wanted     TYPE ty_columns
      EXPORTING sql        TYPE string
                active_sql TYPE string.
    "! Where the join of a view leads. inside: every step stays in the tree of the entity
    CLASS-METHODS target_of
      IMPORTING service TYPE zif_acap_model=>ty_service
                entity  TYPE zif_acap_model=>ty_entity
                path    TYPE string
      EXPORTING target  TYPE zif_acap_model=>ty_entity
                inside  TYPE abap_bool.
    CLASS-METHODS admin_entity
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_entity.
    CLASS-METHODS to_drafts
      IMPORTING service     TYPE zif_acap_model=>ty_service
      CHANGING  navigations TYPE zif_acap_model=>ty_compositions.
ENDCLASS.



CLASS zcl_acap_draft_model IMPLEMENTATION.

  METHOD fail.
    RAISE EXCEPTION NEW zcx_acap_declaration( message = message line = line ).
  ENDMETHOD.


  METHOD resolve.
    LOOP AT declaration-entities INTO DATA(decl) WHERE draft_enabled = abap_true.
      add_tree( EXPORTING declaration = declaration reader = reader root = decl-name name = decl-name CHANGING service = service ).
    ENDLOOP.
    DATA(any) = xsdbool( sy-subrc = 0 ).
    LOOP AT declaration-entities INTO decl WHERE draft_table IS NOT INITIAL.
      IF service-entities[ name = decl-name ]-draft-root IS INITIAL.
        fail( message = |entity { decl-name }: @odata.draft.table needs @odata.draft.enabled on this entity or on the one it is composed into|
              line    = decl-line ).
      ENDIF.
    ENDLOOP.
    IF any = abap_false.
      RETURN.
    ENDIF.

    " what the methods below read must not change meanwhile
    DATA(known) = service.
    DATA wanted TYPE ty_columns.
    LOOP AT service-entities ASSIGNING FIELD-SYMBOL(<entity>).
      DATA(root) = <entity>-draft-root.
      link( EXPORTING service = known root = root CHANGING navigations = <entity>-compositions wanted = wanted ).
      link( EXPORTING service = known root = root CHANGING navigations = <entity>-associations wanted = wanted ).
      link( EXPORTING service = known root = root CHANGING navigations = <entity>-to_many wanted = wanted ).
      link( EXPORTING service = known root = root CHANGING navigations = <entity>-collections wanted = wanted ).
    ENDLOOP.
    SORT wanted BY entity name.
    DELETE ADJACENT DUPLICATES FROM wanted COMPARING entity name.

    LOOP AT service-entities ASSIGNING <entity> WHERE draft-root IS NOT INITIAL.
      extend( EXPORTING service = known wanted = wanted CHANGING entity = <entity> ).
      DATA(answer) = VALUE zif_acap_model=>ty_param( type = <entity>-name structure = <entity>-name ).
      APPEND VALUE #( name = `draftPrepare` entity = <entity>-name of_draft = abap_true
                      params = VALUE #( ( name = `SideEffectsQualifier` type = `String` edm = `Edm.String` ) )
                      returns = <entity>-name returns_entity = <entity>-name result = answer ) TO service-operations.
      IF <entity>-name = <entity>-draft-root.
        APPEND VALUE #( name = `draftActivate` entity = <entity>-name of_draft = abap_true
                        returns = <entity>-name returns_entity = <entity>-name result = answer ) TO service-operations.
        APPEND VALUE #( name = `draftEdit` entity = <entity>-name of_draft = abap_true
                        params = VALUE #( ( name = `PreserveChanges` type = `Boolean` edm = `Edm.Boolean` ) )
                        returns = <entity>-name returns_entity = <entity>-name result = answer ) TO service-operations.
      ENDIF.
    ENDLOOP.
    IF line_exists( service-entities[ name = admin ] ).
      fail( message = |entity { admin }: the name is taken by the administrative data of the drafts|
            line    = declaration-entities[ name = admin ]-line ).
    ENDIF.
    INSERT admin_entity( ) INTO TABLE service-entities.
  ENDMETHOD.


  METHOD add_tree.
    DATA(decl) = declaration-entities[ name = name ].
    ASSIGN service-entities[ name = name ] TO FIELD-SYMBOL(<entity>).
    IF <entity>-draft-root IS NOT INITIAL.
      fail( message = |entity { name } would have the drafts of { <entity>-draft-root } and of { root }: only the root of a composition tree has @odata.draft.enabled|
            line    = decl-line ).
    ENDIF.
    DATA(reason) = COND string( WHEN <entity>-singleton = abap_true THEN `is a singleton`
                                WHEN <entity>-multiplied = abap_true THEN `has a field over a to-many path`
                                WHEN <entity>-upsert = abap_true THEN `has @upsert` ).
    IF reason IS NOT INITIAL.
      fail( message = |entity { name } { reason }, which is not possible together with drafts| line = decl-line ).
    ENDIF.
    IF decl-draft_table IS INITIAL.
      fail( message = |entity { name }: drafts need a table to be stored in: write @odata.draft.table: <database table>|
            line    = decl-line ).
    ENDIF.
    check_table( decl = decl reader = reader ).
    IF <entity>-number_late = abap_true.
      DATA(numbered) = <entity>-fields[ name = <entity>-number_field ].
      IF numbered-type_kind <> cl_abap_typedescr=>typekind_char OR numbered-length < zcl_acap_write=>temporary_length.
        fail( message = |entity { name }: @numberrange.late gives a draft a temporary key, which needs a character field of { zcl_acap_write=>temporary_length } or more|
              line    = decl-line ).
      ENDIF.
    ENDIF.
    <entity>-draft-root = root.
    <entity>-draft-table = decl-draft_table.
    DATA(compositions) = <entity>-compositions.
    LOOP AT compositions INTO DATA(composition).
      add_tree( EXPORTING declaration = declaration reader = reader root = root name = composition-target CHANGING service = service ).
    ENDLOOP.
  ENDMETHOD.


  METHOD check_table.
    DATA(where) = |entity { decl-name }: the draft table { decl-draft_table }|.
    TRY.
        DATA(existing) = reader->read( decl-draft_table ).
        DATA(needed) = reader->read( decl-source ).
      CATCH zcx_acap_declaration INTO DATA(error).
        fail( message = |entity { decl-name }: @odata.draft.table: { error->message }| line = decl-line ).
    ENDTRY.
    INSERT VALUE #( name = uuid type_kind = cl_abap_typedescr=>typekind_hex length = 16 ) INTO TABLE needed.
    INSERT VALUE #( name = has_active type_kind = cl_abap_typedescr=>typekind_char length = 1 ) INTO TABLE needed.
    LOOP AT needed INTO DATA(column).
      READ TABLE existing INTO DATA(found) WITH KEY name = column-name.
      IF sy-subrc <> 0.
        fail( message = |{ where } has no column { column-name }| line = decl-line ).
      ENDIF.
      IF found-type_kind <> column-type_kind OR found-length <> column-length OR found-decimals <> column-decimals.
        fail( message = |{ where }: { column-name } does not have the type it has in { decl-source }| line = decl-line ).
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD link.
    LOOP AT navigations ASSIGNING FIELD-SYMBOL(<navigation>).
      DATA(target) = service-entities[ name = <navigation>-target ].
      IF target-draft-root IS INITIAL.
        CONTINUE.
      ENDIF.
      IF target-draft-root = root.
        APPEND VALUE #( parent_field = flag child_field = flag ) TO <navigation>-links.
        CONTINUE.
      ENDIF.
      <navigation>-active_only = abap_true.
      LOOP AT <navigation>-links ASSIGNING FIELD-SYMBOL(<link>).
        APPEND VALUE #( entity = target-name name = <link>-child_field ) TO wanted.
        <link>-child_field = active_prefix && <link>-child_field.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD unlink.
    DELETE navigations WHERE of_draft = abap_true.
    LOOP AT navigations ASSIGNING FIELD-SYMBOL(<navigation>).
      <navigation>-links = links_of( <navigation> ).
      CLEAR <navigation>-active_only.
    ENDLOOP.
  ENDMETHOD.


  METHOD links_of.
    result = navigation-links.
    DELETE result WHERE parent_field = flag OR parent_field = `zsibling`.
    IF navigation-active_only = abap_true.
      LOOP AT result ASSIGNING FIELD-SYMBOL(<link>).
        <link>-child_field = substring( val = <link>-child_field off = strlen( active_prefix ) ).
      ENDLOOP.
    ENDIF.
  ENDMETHOD.


  METHOD sql_of.
    DATA of_active TYPE string_table.
    DATA of_draft TYPE string_table.
    DATA same_key TYPE string_table.
    LOOP AT entity-fields INTO DATA(field) WHERE virtual = abap_false AND path IS INITIAL.
      APPEND |a~{ field-name } AS { field-name }| TO of_active.
      APPEND |d~{ field-name } AS { field-name }| TO of_draft.
    ENDLOOP.
    LOOP AT entity-hidden INTO field.
      APPEND |a~{ field-name } AS { field-name }| TO of_active.
      APPEND |d~{ field-name } AS { field-name }| TO of_draft.
    ENDLOOP.
    LOOP AT wanted INTO DATA(column) WHERE entity = entity-name.
      APPEND |a~{ column-name } AS { active_prefix }{ column-name }| TO of_active.
      APPEND |case when d~{ uuid } is null then d~{ column-name } end AS { active_prefix }{ column-name }| TO of_draft.
    ENDLOOP.
    LOOP AT entity-keys INTO DATA(key).
      APPEND |d~{ key } = a~{ key }| TO same_key.
    ENDLOOP.
    DATA(drafts) = to_upper( entity-draft-table ).
    " zsibling: what IsActiveEntity is in the other of the two rows
    DATA(columns) = |SELECT { concat_lines_of( table = of_active sep = `, ` ) }, 'X' AS { flag }, ' ' AS { has_active }, |
                 && |case when d~{ entity-keys[ 1 ] } is null then ' ' else 'X' end AS hasdraftentity, ' ' AS zsibling, d~{ uuid } AS { uuid }, |.
    DATA(source) = |FROM { to_upper( entity-source ) } AS a LEFT OUTER MANY TO ONE JOIN { drafts } AS d ON { concat_lines_of( table = same_key sep = ` AND ` ) }|.
    active_sql = |{ columns }' ' AS { own_sibling } { source }|.
    " the joins to one row cost nothing when no column of them is needed
    sql = |{ columns }case when x~{ uuid } is null then ' ' else 'X' end AS { own_sibling } { source } |
       && |LEFT OUTER MANY TO ONE JOIN ZACAP_DRAFT_ADM AS x ON x~{ uuid } = d~{ uuid } AND x~created_by = $user |
       && |UNION ALL SELECT { concat_lines_of( table = of_draft sep = `, ` ) }, ' ' AS { flag }, d~{ has_active } AS { has_active }, |
       && |' ' AS hasdraftentity, 'X' AS zsibling, d~{ uuid } AS { uuid }, d~{ has_active } AS { own_sibling } |
       && |FROM { drafts } AS d INNER JOIN ZACAP_DRAFT_ADM AS x ON x~{ uuid } = d~{ uuid } AND x~created_by = $user|.
  ENDMETHOD.


  METHOD target_of.
    CLEAR target.
    inside = abap_true.
    DATA(current) = entity.
    " a join of translations ends with #texts: the composition of that name
    DATA(way) = replace( val = path sub = `#texts` with = `/texts` ).
    SPLIT way AT `/` INTO TABLE DATA(steps).
    LOOP AT steps INTO DATA(step) WHERE table_line IS NOT INITIAL.
      READ TABLE current-associations INTO DATA(navigation) WITH KEY name = step.
      IF sy-subrc <> 0.
        navigation = current-collections[ name = step ].
      ENDIF.
      current = service-entities[ name = navigation-target ].
      IF current-draft-root <> entity-draft-root.
        inside = abap_false.
      ENDIF.
    ENDLOOP.
    target = current.
  ENDMETHOD.


  METHOD extend.
    DATA(plain) = service-entities[ name = entity-name ].
    DATA(root_table) = service-entities[ name = entity-draft-root ]-draft-table.
    sql_of( EXPORTING entity = plain wanted = wanted IMPORTING sql = entity-draft-sql active_sql = entity-draft-active_sql ).
    entity-draft-root_table = root_table.

    entity-draft-view = plain-view.
    IF plain-view IS NOT INITIAL.
      " a draft may be unfinished: where chooses among the active rows only
      IF entity-view-condition IS NOT INITIAL.
        entity-view-condition = |( p~{ flag } = ' ' OR { entity-view-condition } )|.
      ENDIF.
      LOOP AT entity-view-joins ASSIGNING FIELD-SYMBOL(<join>).
        target_of( EXPORTING service = service entity = plain path = <join>-path
                   IMPORTING target = DATA(target) inside = DATA(inside) ).
        IF inside = abap_true.
          " a field of another entity of the tree: a draft shows what the draft of that entity holds
          sql_of( EXPORTING entity = target wanted = wanted IMPORTING sql = <join>-sql active_sql = <join>-active_sql ).
          <join>-root_table = root_table.
          APPEND VALUE #( parent_field = flag child_field = flag ) TO <join>-links.
        ENDIF.
      ENDLOOP.
      " the content of a stream is read from its table when it is asked for
      LOOP AT entity-streams INTO DATA(stream).
        DELETE entity-view-columns WHERE name = stream-name.
      ENDLOOP.
      DATA(added) = VALUE string_table( ( flag ) ( has_active ) ( `hasdraftentity` ) ( uuid ) ( `zsibling` ) ( own_sibling ) ).
      LOOP AT wanted INTO DATA(column) WHERE entity = entity-name.
        APPEND active_prefix && column-name TO added.
      ENDLOOP.
      LOOP AT added INTO DATA(name).
        APPEND VALUE #( name = name alias = `p` column = name ) TO entity-view-columns.
      ENDLOOP.
    ENDIF.

    DATA(boolean) = VALUE zif_acap_model=>ty_field( type_kind = cl_abap_typedescr=>typekind_char length = 1
                                                    edm = `Edm.Boolean` read_only = abap_true of_draft = abap_true ).
    INSERT VALUE #( BASE boolean name = flag prop = `IsActiveEntity` is_key = abap_true ) INTO TABLE entity-fields.
    INSERT VALUE #( BASE boolean name = has_active prop = `HasActiveEntity` ) INTO TABLE entity-fields.
    INSERT VALUE #( BASE boolean name = `hasdraftentity` prop = `HasDraftEntity` ) INTO TABLE entity-fields.
    INSERT VALUE #( name = messages prop = `DraftMessages` virtual = abap_true read_only = abap_true of_draft = abap_true
                    edm = |Collection({ service-name }.DRAFT_{ admin }_DraftMessage)| ) INTO TABLE entity-fields.
    APPEND flag TO entity-keys.
    " columns that links use and no client sees
    INSERT VALUE #( name = uuid prop = uuid type_kind = cl_abap_typedescr=>typekind_hex length = 16 edm = `Edm.Guid`
                    of_draft = abap_true ) INTO TABLE entity-hidden.
    INSERT VALUE #( BASE boolean name = `zsibling` prop = `zsibling` ) INTO TABLE entity-hidden.
    INSERT VALUE #( BASE boolean name = own_sibling prop = own_sibling ) INTO TABLE entity-hidden.
    LOOP AT wanted INTO column WHERE entity = entity-name.
      INSERT VALUE #( name = active_prefix && column-name origin_field = column-name of_draft = abap_true ) INTO TABLE entity-hidden.
    ENDLOOP.

    APPEND VALUE #( name = `SiblingEntity` target = entity-name of_draft = abap_true
                    links = VALUE #( FOR key IN plain-keys ( parent_field = key child_field = key )
                                     ( parent_field = `zsibling` child_field = flag ) ) ) TO entity-associations.
    APPEND VALUE #( name = admin target = admin of_draft = abap_true
                    links = VALUE #( ( parent_field = uuid child_field = uuid ) ) ) TO entity-associations.
  ENDMETHOD.


  METHOD admin_entity.
    DATA(in_time) = |utcl_add_seconds( changed_at, { lock_seconds } ) >= utcl_current( )|.
    DATA(user) = VALUE zif_acap_model=>ty_field( type_kind = cl_abap_typedescr=>typekind_char length = 12
                                                 edm = `Edm.String` read_only = abap_true of_draft = abap_true ).
    DATA(moment) = VALUE zif_acap_model=>ty_field( type_kind = cl_abap_typedescr=>typekind_utclong
                                                   edm = `Edm.DateTimeOffset` read_only = abap_true of_draft = abap_true ).
    DATA(boolean) = VALUE zif_acap_model=>ty_field( type_kind = cl_abap_typedescr=>typekind_char length = 1
                                                    edm = `Edm.Boolean` read_only = abap_true of_draft = abap_true ).
    result = VALUE #(
      name     = admin
      source   = `zacap_draft_adm`
      internal = abap_true
      keys     = VALUE #( ( uuid ) )
      draft    = VALUE #( sql = |SELECT { uuid }, created_at, created_by, case when created_by = $user then 'X' else ' ' end AS mine, |
                             && |changed_at, changed_by, case when { in_time } then in_process_by else ' ' end AS in_process_by, |
                             && |case when in_process_by = $user and { in_time } then 'X' else ' ' end AS processing |
                             && |FROM ZACAP_DRAFT_ADM| )
      fields   = VALUE #(
        ( name = uuid prop = `DraftUUID` type_kind = cl_abap_typedescr=>typekind_hex length = 16 edm = `Edm.Guid`
          is_key = abap_true read_only = abap_true of_draft = abap_true )
        ( VALUE #( BASE moment name = `created_at` prop = `CreationDateTime` ) )
        ( VALUE #( BASE user name = `created_by` prop = `CreatedByUser` ) )
        ( VALUE #( BASE boolean name = `mine` prop = `DraftIsCreatedByMe` ) )
        ( VALUE #( BASE moment name = `changed_at` prop = `LastChangeDateTime` ) )
        ( VALUE #( BASE user name = `changed_by` prop = `LastChangedByUser` ) )
        ( VALUE #( BASE user name = `in_process_by` prop = `InProcessByUser` ) )
        ( VALUE #( BASE boolean name = `processing` prop = `DraftIsProcessedByMe` ) ) ) ).
  ENDMETHOD.


  METHOD active.
    result = service.
    DELETE result-entities WHERE internal = abap_true.
    DELETE result-operations WHERE of_draft = abap_true.
    LOOP AT result-entities ASSIGNING FIELD-SYMBOL(<entity>).
      unlink( CHANGING navigations = <entity>-compositions ).
      unlink( CHANGING navigations = <entity>-associations ).
      unlink( CHANGING navigations = <entity>-to_many ).
      unlink( CHANGING navigations = <entity>-collections ).
      IF <entity>-draft-root IS INITIAL.
        CONTINUE.
      ENDIF.
      DELETE <entity>-fields WHERE of_draft = abap_true.
      DELETE <entity>-hidden WHERE of_draft = abap_true.
      DELETE <entity>-keys WHERE table_line = flag.
      <entity>-view = <entity>-draft-view.
      CLEAR <entity>-draft.
    ENDLOOP.
  ENDMETHOD.


  METHOD to_drafts.
    LOOP AT navigations ASSIGNING FIELD-SYMBOL(<navigation>) WHERE owned = abap_true.
      <navigation>-target = <navigation>-target && suffix.
      APPEND VALUE #( parent_field = uuid child_field = uuid ) TO <navigation>-links.
    ENDLOOP.
  ENDMETHOD.


  METHOD drafts.
    result = active( service ).
    LOOP AT service-entities INTO DATA(origin) WHERE draft-root IS NOT INITIAL.
      DATA(entity) = result-entities[ name = origin-name ].
      entity-draft-source = entity-source.
      entity-name = origin-name && suffix.
      entity-source = origin-draft-table.
      entity-insertable = abap_true.
      entity-updatable = abap_true.
      entity-deletable = abap_true.
      CLEAR: entity-auth, entity-auth_ids, entity-restrictions, entity-required, entity-immutable, entity-view, entity-uniques,
             entity-asserts.
      LOOP AT entity-associations ASSIGNING FIELD-SYMBOL(<association>).
        CLEAR <association>-checked.
      ENDLOOP.
      LOOP AT entity-fields ASSIGNING FIELD-SYMBOL(<field>).
        CLEAR: <field>-range, <field>-pattern, <field>-values.
      ENDLOOP.
      INSERT VALUE #( name = uuid prop = `DraftUUID` type_kind = cl_abap_typedescr=>typekind_hex length = 16
                      edm = `Edm.Guid` read_only = abap_true ) INTO TABLE entity-fields.
      INSERT VALUE #( name = has_active prop = has_active type_kind = cl_abap_typedescr=>typekind_char length = 1
                      edm = `Edm.Boolean` ) INTO TABLE entity-hidden.
      to_drafts( EXPORTING service = service CHANGING navigations = entity-compositions ).
      to_drafts( EXPORTING service = service CHANGING navigations = entity-associations ).
      to_drafts( EXPORTING service = service CHANGING navigations = entity-collections ).
      INSERT entity INTO TABLE result-entities.
    ENDLOOP.
  ENDMETHOD.


  METHOD activation.
    result = active( service ).
    LOOP AT service-entities INTO DATA(origin) WHERE draft-root IS NOT INITIAL.
      ASSIGN result-entities[ name = origin-name ] TO FIELD-SYMBOL(<entity>).
      CLEAR <entity>-number_field.
      LOOP AT <entity>-fields ASSIGNING FIELD-SYMBOL(<field>) WHERE virtual = abap_false AND path IS INITIAL.
        <field>-read_only = xsdbool( <field>-name = <entity>-created_at OR <field>-name = <entity>-created_by
                                     OR <field>-name = <entity>-changed_at OR <field>-name = <entity>-changed_by
                                     OR <field>-name = <entity>-etag ).
      ENDLOOP.
      LOOP AT <entity>-streams ASSIGNING <field>.
        <field>-read_only = abap_false.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD is_draft.
    result = xsdbool( line_exists( keys[ field = flag literal = `false` ] ) ).
  ENDMETHOD.


  METHOD own_keys.
    result = keys.
    DELETE result WHERE field = flag.
  ENDMETHOD.


  METHOD flagged.
    result = keys.
    IF entity-draft-root IS NOT INITIAL AND NOT line_exists( result[ field = flag ] ).
      APPEND VALUE #( field = flag literal = COND #( WHEN active = abap_true THEN `true` ELSE `false` ) ) TO result.
    ENDIF.
  ENDMETHOD.

ENDCLASS.
