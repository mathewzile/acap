INTERFACE zif_acap_model
  PUBLIC .

  TYPES:
    "! type: as written (String, Integer, ...); edm: the OData type, set by the model
    BEGIN OF ty_param,
      name TYPE string,
      type TYPE string,
      edm  TYPE string,
      "! A list of them: Integer[]
      many      TYPE abap_bool,
      "! No primitive type: the name of a declared type or of an entity; edm is then empty
      structure TYPE string,
      "! String(20), Decimal(9,2): 0 for any length, -1 for any number of decimals
      length    TYPE i,
      decimals  TYPE i,
      "! @mandatory: a call without it is refused
      mandatory TYPE abap_bool,
    END OF ty_param,
    ty_params TYPE STANDARD TABLE OF ty_param WITH EMPTY KEY,

    "! type <Name> { <field> : <Type>; ... }: what an action or function takes or returns as a structure
    BEGIN OF ty_type,
      name   TYPE string,
      fields TYPE ty_params,
      line   TYPE i,
    END OF ty_type,
    ty_types TYPE STANDARD TABLE OF ty_type WITH EMPTY KEY,

    "! An annotation of a vocabulary, as written (UI.LineItem). ZCL_ACAP_VOCABULARY reads and checks it when $metadata
    "! is asked for, so that other requests do not pay for it. field: the field, navigation property or parameter it
    "! belongs to; empty for the entity, operation or service
    BEGIN OF ty_annotation,
      field     TYPE string,
      name      TYPE string,
      qualifier TYPE string,
      values    TYPE zcl_acap_annotation=>ty_values,
      line      TYPE i,
    END OF ty_annotation,
    ty_annotations TYPE STANDARD TABLE OF ty_annotation WITH EMPTY KEY,

    "! @Common.Text: the field holds a code, text names the property with its text. arrangement: which of the two a
    "! user interface shows (TextFirst, TextLast, TextSeparate, TextOnly)
    BEGIN OF ty_text_link,
      field       TYPE string,
      text        TYPE string,
      arrangement TYPE string,
      line        TYPE i,
    END OF ty_text_link,
    ty_text_links TYPE STANDARD TABLE OF ty_text_link WITH EMPTY KEY,

    BEGIN OF ty_rename,
      field TYPE string,
      prop  TYPE string,
    END OF ty_rename,
    ty_renames TYPE STANDARD TABLE OF ty_rename WITH EMPTY KEY,

    "! parent_field and child_field are ABAP field names in lower case
    BEGIN OF ty_link,
      parent_field TYPE string,
      child_field  TYPE string,
    END OF ty_link,
    ty_links TYPE STANDARD TABLE OF ty_link WITH EMPTY KEY,

    BEGIN OF ty_composition,
      name   TYPE string,
      target TYPE string,
      links  TYPE ty_links,
      line   TYPE i,
      "! Declared with [] it leads to any number of entities, else to one
      many   TYPE abap_bool,
      "! A composition: the target belongs to this entity and is written and deleted with it
      owned  TYPE abap_bool,
      "! SiblingEntity or DraftAdministrativeData of an entity with drafts
      of_draft    TYPE abap_bool,
      "! The target has drafts, but in another tree: the link leads to its active entities only
      active_only TYPE abap_bool,
      "! @assert.target: a create or update that names a target which does not exist is refused, with this text
      checked      TYPE abap_bool,
      checked_text TYPE string,
    END OF ty_composition,
    ty_compositions TYPE STANDARD TABLE OF ty_composition WITH EMPTY KEY,

    "! A field of another entity in the field list: Status.name as statusText. path: Status/name;
    "! prop: the alias, else the last name; name: prop in small letters, the ABAP name of the field
    BEGIN OF ty_decl_path,
      name TYPE string,
      prop TYPE string,
      path TYPE string,
      line TYPE i,
      "! A calculated field: path is =, expression the text ZCL_ACAP_CQL made, uses the paths in it. type, length and
      "! decimals: what follows the alias, as in : Decimal(9,2); else empty
      expression TYPE string,
      uses       TYPE string_table,
      type       TYPE string,
      length     TYPE i,
      decimals   TYPE i,
    END OF ty_decl_path,
    ty_decl_paths TYPE STANDARD TABLE OF ty_decl_path WITH EMPTY KEY,

    "! A table that a view joins. path: the navigation names that lead to it; parent: the alias the links start from
    BEGIN OF ty_view_join,
      path          TYPE string,
      alias         TYPE string,
      parent        TYPE string,
      source        TYPE string,
      "! Of an entity with drafts: the statement that reads active rows and drafts, instead of source
      sql           TYPE string,
      "! The same for a user without drafts of the root whose draft table is root_table
      active_sql    TYPE string,
      root_table    TYPE string,
      links         TYPE ty_links,
      many          TYPE abap_bool,
      "! Of translated texts: the length of the column locale; the table is joined once for each language wanted
      locale_length TYPE i,
    END OF ty_view_join,
    ty_view_joins TYPE STANDARD TABLE OF ty_view_join WITH EMPTY KEY,

    BEGIN OF ty_view_column,
      name       TYPE string,
      alias      TYPE string,
      column     TYPE string,
      "! The alias and the column of the translated texts, which come before the value of the column
      text_alias  TYPE string,
      text_column TYPE string,
      "! X when there is no row behind alias; column is then a key field of it
      is_missing TYPE abap_bool,
      "! A calculated field: its SQL, instead of alias and column
      expression TYPE string,
    END OF ty_view_column,
    ty_view_columns TYPE STANDARD TABLE OF ty_view_column WITH EMPTY KEY,

    "! What an entity is read from when its table alone does not hold all fields; see ZCL_ACAP_SOURCE
    BEGIN OF ty_view,
      joins   TYPE ty_view_joins,
      columns TYPE ty_view_columns,
      "! The SQL condition of where: other rows do not exist for the client
      condition TYPE string,
    END OF ty_view,

    "! Drafts of an entity (ZCL_ACAP_DRAFT_MODEL). root: the entity with @odata.draft.enabled; initial: no drafts
    BEGIN OF ty_draft,
      root   TYPE string,
      table  TYPE string,
      "! What is read in place of the table: the active rows and the drafts of the user ($user stands for the name)
      sql    TYPE string,
      "! The same for a user without drafts, which is most of the time: only the active rows. root_table: the draft
      "! table of the root, which says in ZACAP_DRAFT_ADM whose drafts there are
      active_sql TYPE string,
      root_table TYPE string,
      "! The view without drafts, which writes of active entities use
      view   TYPE ty_view,
      "! Of an entity that stands for the drafts of another (<Entity>.drafts): the table entity of that one, whose
      "! rows the handlers get
      source TYPE string,
    END OF ty_draft,

    "! A field with a media type (and optionally a file name): a stream of raw bytes
    BEGIN OF ty_decl_stream,
      field      TYPE string,
      media_type TYPE string,
      file_name  TYPE string,
      "! The media types it takes (type/subtype, type/*), and the largest size in bytes
      accept     TYPE string_table,
      max_size   TYPE i,
      "! A browser shows the content instead of saving it (@Core.ContentDisposition.Type: 'inline')
      inline     TYPE abap_bool,
    END OF ty_decl_stream,
    ty_decl_streams TYPE STANDARD TABLE OF ty_decl_stream WITH EMPTY KEY,

    "! One allowed value of a field (enum); name is the symbolic name
    BEGIN OF ty_enum_value,
      name  TYPE string,
      value TYPE string,
    END OF ty_enum_value,
    ty_enum_values TYPE STANDARD TABLE OF ty_enum_value WITH EMPTY KEY,

    BEGIN OF ty_decl_enum,
      field  TYPE string,
      values TYPE ty_enum_values,
    END OF ty_decl_enum,
    ty_decl_enums TYPE STANDARD TABLE OF ty_decl_enum WITH EMPTY KEY,

    "! The restrict annotation: who may do what with which rows
    BEGIN OF ty_restriction,
      "! READ, CREATE, UPDATE, DELETE, WRITE, * or names of bound operations, in capitals
      events    TYPE string_table,
      "! to: the authorization object the user needs for this grant; empty: everyone
      object    TYPE string,
      "! Fixed authorization fields, written ID=VALUE
      fields    TYPE string_table,
      "! where: a $filter condition that may name $user; empty: every row
      condition TYPE string,
      line      TYPE i,
    END OF ty_restriction,
    ty_restrictions TYPE STANDARD TABLE OF ty_restriction WITH EMPTY KEY,

    "! Title and description of a field; field is empty for those of the entity
    BEGIN OF ty_label,
      field       TYPE string,
      title       TYPE string,
      description TYPE string,
    END OF ty_label,
    ty_labels TYPE STANDARD TABLE OF ty_label WITH EMPTY KEY,

    "! Smallest and largest value of a field as written; empty for no limit. exclusive: the limit itself is outside
    BEGIN OF ty_range,
      field          TYPE string,
      low            TYPE string,
      high           TYPE string,
      low_exclusive  TYPE abap_bool,
      high_exclusive TYPE abap_bool,
      line           TYPE i,
    END OF ty_range,
    ty_ranges TYPE STANDARD TABLE OF ty_range WITH EMPTY KEY,

    "! A regular expression (PCRE) that a text has to match as a whole
    BEGIN OF ty_format,
      field   TYPE string,
      pattern TYPE string,
      line    TYPE i,
    END OF ty_format,
    ty_formats TYPE STANDARD TABLE OF ty_format WITH EMPTY KEY,

    "! type: InOut, In, Out or DisplayOnly. The declaration holds names as written, the model OData property names
    BEGIN OF ty_value_parameter,
      type  TYPE string,
      local TYPE string,
      value TYPE string,
    END OF ty_value_parameter,
    ty_value_parameters TYPE STANDARD TABLE OF ty_value_parameter WITH EMPTY KEY,

    "! The value help of a field: the entity set to choose from
    BEGIN OF ty_value_list,
      field      TYPE string,
      entity     TYPE string,
      label      TYPE string,
      parameters TYPE ty_value_parameters,
      line       TYPE i,
    END OF ty_value_list,
    ty_value_lists TYPE STANDARD TABLE OF ty_value_list WITH EMPTY KEY,

    "! What a user interface reads again after a change. The declaration holds paths as written, the model OData paths
    BEGIN OF ty_side_effect,
      qualifier         TYPE string,
      source_properties TYPE string_table,
      source_entities   TYPE string_table,
      target_properties TYPE string_table,
      target_entities   TYPE string_table,
      line              TYPE i,
    END OF ty_side_effect,
    ty_side_effects TYPE STANDARD TABLE OF ty_side_effect WITH EMPTY KEY,

    "! The tree an entity with the hierarchy annotation forms. qualifier: its name in $metadata and in requests; node, parent_field:
    "! the ABAP names of the key and of the field that holds the key of the parent; parent: the association
    BEGIN OF ty_hierarchy,
      qualifier    TYPE string,
      node         TYPE string,
      parent       TYPE string,
      parent_field TYPE string,
    END OF ty_hierarchy,

    "! @Aggregation.default: how the values of a field are put together. method: as $apply writes it (sum, average, ...)
    BEGIN OF ty_default_aggregate,
      field  TYPE string,
      method TYPE string,
      line   TYPE i,
    END OF ty_default_aggregate,
    ty_default_aggregates TYPE STANDARD TABLE OF ty_default_aggregate WITH EMPTY KEY,

    "! @Measures.ISOCurrency and @Measures.Unit: the field that holds the currency or unit of an amount
    BEGIN OF ty_measure_unit,
      field       TYPE string,
      unit        TYPE string,
      is_currency TYPE abap_bool,
      line        TYPE i,
    END OF ty_measure_unit,
    ty_measure_units TYPE STANDARD TABLE OF ty_measure_unit WITH EMPTY KEY,

    "! The text a client gets when a check refuses a value: @mandatory.message, @assert.range.message and
    "! @assert.format.message. annotation: the check it belongs to
    BEGIN OF ty_check_text,
      field      TYPE string,
      annotation TYPE string,
      text       TYPE string,
      line       TYPE i,
    END OF ty_check_text,
    ty_check_texts TYPE STANDARD TABLE OF ty_check_text WITH EMPTY KEY,

    "! @assert.unique.<name>: no two rows have the same values in these fields. The declaration may name an association,
    "! which stands for its link fields
    BEGIN OF ty_unique,
      name   TYPE string,
      fields TYPE string_table,
      line   TYPE i,
    END OF ty_unique,
    ty_uniques TYPE STANDARD TABLE OF ty_unique WITH EMPTY KEY,

    "! exists Tasks[effort > 100] in an @assert: name is the word that stands for it in the expression (zx1), path the
    "! association or composition, text the condition as ZCL_ACAP_CQL made it (empty for none), uses the paths in it
    BEGIN OF ty_existence,
      name TYPE string,
      path TYPE string,
      text TYPE string,
      uses TYPE string_table,
    END OF ty_existence,
    ty_existences TYPE STANDARD TABLE OF ty_existence WITH EMPTY KEY,

    "! @assert: (case when ... then 'message' end). text and uses as for a calculated field; existences: also those
    "! inside others; fields: the fields of the entity that the expression names, in small letters
    BEGIN OF ty_assert,
      field      TYPE string,
      text       TYPE string,
      uses       TYPE string_table,
      existences TYPE ty_existences,
      fields     TYPE string_table,
      line       TYPE i,
    END OF ty_assert,
    ty_asserts TYPE STANDARD TABLE OF ty_assert WITH EMPTY KEY,

    "! What the declaration text says, before the fields are known
    BEGIN OF ty_decl_entity,
      annotations      TYPE ty_annotations,
      "! @Aggregation.ApplySupported
      analytical       TYPE abap_bool,
      aggregates       TYPE ty_default_aggregates,
      units            TYPE ty_measure_units,
      "! The hierarchy annotation, and the association to the parent if it names one
      is_hierarchy     TYPE abap_bool,
      hierarchy_parent TYPE string,
      "! @odata.draft.enabled, and @odata.draft.table: the database table that holds the drafts
      draft_enabled    TYPE abap_bool,
      draft_table      TYPE string,
      labels       TYPE ty_labels,
      ranges       TYPE ty_ranges,
      formats      TYPE ty_formats,
      check_texts  TYPE ty_check_texts,
      asserts      TYPE ty_asserts,
      uniques      TYPE ty_uniques,
      value_lists  TYPE ty_value_lists,
      "! Fields whose value list is short and fixed
      fixed_lists  TYPE string_table,
      "! Associations to this entity offer it as value help
      is_value_list TYPE abap_bool,
      side_effects TYPE ty_side_effects,
      restrictions TYPE ty_restrictions,
      "! @requires: one of these authorizations is needed for whatever is done with the entity; object and fields only
      requires     TYPE ty_restrictions,
      enums        TYPE ty_decl_enums,
      "! One row, addressed by the name alone
      singleton    TYPE abap_bool,
      streams      TYPE ty_decl_streams,
      name         TYPE string,
      source       TYPE string,
      "! The field list of the projection. subset: only what projected names is exposed, else every field of the
      "! table without those of excluded (a field that is in both is exposed: it was listed to rename it)
      subset       TYPE abap_bool,
      projected    TYPE string_table,
      excluded     TYPE string_table,
      "! Fields of other entities and calculated fields in the field list
      paths        TYPE ty_decl_paths,
      "! where behind the field list: expression and uses as for a calculated field; empty for all rows
      condition    TYPE ty_decl_path,
      "! Fields with translations in the composition texts
      localized    TYPE string_table,
      "! An annotation allows a write explicitly
      wants_writes TYPE abap_bool,
      keys         TYPE string_table,
      compositions TYPE ty_compositions,
      "! To-one links to another entity of the service: the fields of this entity name the fields of the target
      associations TYPE ty_compositions,
      read_only    TYPE string_table,
      searchable   TYPE string_table,
      "! @cds.search over other entities: Customer, Customer.name, Items.product, as written
      search_paths TYPE string_table,
      "! Fields that @cds.search leaves out ({ note: false }), and @cds.search: false for no search at all
      not_searched TYPE string_table,
      search_off   TYPE abap_bool,
      renames      TYPE ty_renames,
      "! Field names as written: in key and field lines (each must be a field), and in links. A property
      "! takes its capitals from them, as the table itself only knows capitals
      listed       TYPE string_table,
      spellings    TYPE string_table,
      "! Properties that are not in the table: filled by an after read handler. name, type as written
      virtuals     TYPE ty_params,
      "! Codes of this entity with a property for their text
      texts        TYPE ty_text_links,
      "! Most rows of one page of this entity; 0 for the default of the service
      max_page_size TYPE i,
      insertable   TYPE abap_bool,
      updatable    TYPE abap_bool,
      deletable    TYPE abap_bool,
      auth         TYPE string,
      "! Fixed authorization fields of @auth, written ID=VALUE
      auth_ids     TYPE string_table,
      "! Fields ACAP fills on a write; the client cannot send them
      created_at   TYPE string,
      created_by   TYPE string,
      changed_at   TYPE string,
      changed_by   TYPE string,
      "! Fields that must have a value on create and update; and that cannot change after create
      required     TYPE string_table,
      immutable    TYPE string_table,
      "! Field that tells whether an entity changed (the ETag); empty for none
      etag         TYPE string,
      "! PUT or PATCH to a key that does not exist creates the entity
      upsert       TYPE abap_bool,
      "! @odata.mediaStream: the stream field whose content makes this a media entity
      media_stream TYPE string,
      " the numberrange annotation: the key field, the number range object and the interval
      number_field    TYPE string,
      number_object   TYPE string,
      number_interval TYPE string,
      "! The subobject: a text, or the field (as written) that holds it
      number_subobject TYPE string,
      number_sub_field TYPE string,
      "! @numberrange.late: the field it is written at
      late_field      TYPE string,
      late_line       TYPE i,
      line         TYPE i,
    END OF ty_decl_entity,
    ty_decl_entities TYPE STANDARD TABLE OF ty_decl_entity WITH EMPTY KEY,

    "! An action (POST, may change data) or a function (GET, reads only).
    "! entity: the entity it is bound to; empty for an unbound one. collection: bound to the whole set.
    "! returns: a primitive type or an entity as written; the model sets returns_edm or returns_entity
    BEGIN OF ty_operation,
      name           TYPE string,
      is_function    TYPE abap_bool,
      entity         TYPE string,
      collection     TYPE abap_bool,
      params         TYPE ty_params,
      returns        TYPE string,
      returns_many   TYPE abap_bool,
      returns_edm    TYPE string,
      returns_entity TYPE string,
      "! The same with everything the type says, as for a parameter
      result         TYPE ty_param,
      side_effects   TYPE ty_side_effects,
      annotations    TYPE ty_annotations,
      "! @requires, or @restrict with to
      requires       TYPE ty_restrictions,
      "! draftEdit, draftPrepare or draftActivate: ACAP runs it. Several entities have one of the same name
      of_draft       TYPE abap_bool,
      line           TYPE i,
    END OF ty_operation,
    ty_operations TYPE STANDARD TABLE OF ty_operation WITH EMPTY KEY,

    BEGIN OF ty_declaration,
      name       TYPE string,
      requires   TYPE ty_restrictions,
      annotations TYPE ty_annotations,
      entities   TYPE ty_decl_entities,
      types      TYPE ty_types,
      operations TYPE ty_operations,
    END OF ty_declaration,

    "! length: characters for strings, digits of a decimal, bytes for binary.
    "! decimals is -1 for a floating decimal
    BEGIN OF ty_field,
      name       TYPE string,
      prop       TYPE string,
      type_kind  TYPE abap_typekind,
      length     TYPE i,
      decimals   TYPE i,
      edm        TYPE string,
      is_key     TYPE abap_bool,
      read_only  TYPE abap_bool,
      searchable TYPE abap_bool,
      "! Not a column of the table: the value comes from an after read handler; no filter, no sort
      virtual    TYPE abap_bool,
      "! One of the four elements of a hierarchy: virtual, and null unless $apply works on the tree
      of_tree    TYPE abap_bool,
      "! Added for drafts: IsActiveEntity, HasActiveEntity, HasDraftEntity, DraftMessages and internal ones
      of_draft   TYPE abap_bool,
      "! A field of another entity: the names that lead to it (Status/text); = for a calculated field. Not a column
      "! of the table
      path       TYPE string,
      "! Of a path: the table and the field it comes from, and the column that is X when there is no row there
      origin       TYPE string,
      origin_field TYPE string,
      missing      TYPE string,
      "! Of a path a client may write: the composition of one and the property of its target
      via        TYPE string,
      via_prop   TYPE string,
      "! Read in the language of the client, from the composition texts
      localized  TYPE abap_bool,
      "! The property that holds the text of this code (@Common.Text)
      text       TYPE string,
      text_arrangement TYPE string,
      "! Of a stream: the fields (ABAP names) that hold its media type and, if declared, its file name
      media_type TYPE string,
      file_name  TYPE string,
      "! Of a stream: the media types it takes (empty: any) and its own size limit in bytes (0: none)
      accept     TYPE string_table,
      max_size   TYPE i,
      inline     TYPE abap_bool,
      "! enum with @assert.range: the only values a client may write; empty for any
      values     TYPE ty_enum_values,
      title       TYPE string,
      description TYPE string,
      "! The limits of the value, and the regular expression a text has to match
      range      TYPE ty_range,
      pattern    TYPE string,
      "! Own texts for a value that is missing, outside the limits or the enum, or of another format
      required_text TYPE string,
      range_text    TYPE string,
      format_text   TYPE string,
      "! Value help; no entity: none
      value_list   TYPE ty_value_list,
      fixed_values TYPE abap_bool,
      "! How aggregate( field ) puts the values together: a method of $apply, or unit for the currency or unit of
      "! another field (the value all rows have, else null). Empty: the field has no custom aggregate
      aggregate    TYPE string,
      "! The property that holds the currency (is_currency) or the unit of this amount
      unit         TYPE string,
      is_currency  TYPE abap_bool,
    END OF ty_field,
    ty_fields TYPE STANDARD TABLE OF ty_field WITH EMPTY KEY,

    BEGIN OF ty_entity,
      annotations  TYPE ty_annotations,
      title        TYPE string,
      description  TYPE string,
      side_effects TYPE ty_side_effects,
      restrictions TYPE ty_restrictions,
      requires     TYPE ty_restrictions,
      "! Initial for an entity that is no tree
      hierarchy    TYPE ty_hierarchy,
      draft        TYPE ty_draft,
      "! Not an entity set: only reached through a navigation property (DraftAdministrativeData)
      internal     TYPE abap_bool,
      "! $metadata says which properties can be grouped and aggregated: analytical tables and charts work on it
      analytical   TYPE abap_bool,
      singleton    TYPE abap_bool,
      name         TYPE string,
      source       TYPE string,
      "! key field names in the order of the declaration
      keys         TYPE string_table,
      fields       TYPE ty_fields,
      "! Stream properties (Edm.Stream). Not in fields: they are never filtered, sorted or part of the JSON of a row
      streams      TYPE ty_fields,
      "! Columns of the table that the projection leaves out. Not in fields: the client neither sees nor names them,
      "! and a write keeps what they hold
      hidden       TYPE ty_fields,
      "! The time of the last change when that column is hidden (changed_at is then empty): ACAP fills it, but no
      "! header and no precondition uses it
      hidden_changed_at TYPE string,
      "! What is read when the entity has fields of other entities or translated fields; else empty
      view         TYPE ty_view,
      "! A field goes through a to-many navigation: one row for each target, read only
      multiplied   TYPE abap_bool,
      "! All compositions, of many and of one. What writes use
      compositions TYPE ty_compositions,
      "! Every navigation property that leads to one entity: associations and compositions of one (owned).
      "! links: parent_field of this entity = child_field of the target
      associations TYPE ty_compositions,
      "! To-many associations, read only
      to_many      TYPE ty_compositions,
      "! Every navigation property that leads to a collection: compositions of many and to_many. What reads use
      collections  TYPE ty_compositions,
      insertable   TYPE abap_bool,
      updatable    TYPE abap_bool,
      deletable    TYPE abap_bool,
      auth         TYPE string,
      auth_ids     TYPE string_table,
      created_at   TYPE string,
      created_by   TYPE string,
      changed_at   TYPE string,
      changed_by   TYPE string,
      required     TYPE string_table,
      immutable    TYPE string_table,
      uniques      TYPE ty_uniques,
      "! Checked when the request has written its rows (ZCL_ACAP_ASSERT)
      asserts      TYPE ty_asserts,
      "! Navigation properties, or properties behind them, that $search looks at too: Customer, Items/product
      search_paths TYPE string_table,
      "! Without a searchable field $search looks at every text except these
      not_searched TYPE string_table,
      search_off   TYPE abap_bool,
      "! ABAP field name of the ETag; empty for none
      etag         TYPE string,
      upsert       TYPE abap_bool,
      max_page_size TYPE i,
      "! @odata.mediaStream: the entity is a media entity, and this stream is its content (Files(1)/$value)
      media_stream TYPE string,
      " the numberrange annotation: the key that ACAP numbers on create; empty for none
      number_field    TYPE string,
      number_object   TYPE string,
      number_interval TYPE string,
      number_subobject TYPE string,
      number_sub_field TYPE string,
      "! The number is drawn when all checks are passed; a draft has a temporary key until it is made active
      number_late     TYPE abap_bool,
    END OF ty_entity,
    ty_entities TYPE STANDARD TABLE OF ty_entity WITH EMPTY KEY,

    BEGIN OF ty_service,
      name       TYPE string,
      "! @requires of the service: checked before every request, also $metadata
      requires   TYPE ty_restrictions,
      annotations TYPE ty_annotations,
      entities   TYPE ty_entities,
      types      TYPE ty_types,
      operations TYPE ty_operations,
    END OF ty_service.

ENDINTERFACE.
