CLASS zcl_acap_csdl DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    "! The $metadata document (CSDL as XML)
    CLASS-METHODS metadata
      IMPORTING service       TYPE zif_acap_model=>ty_service
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_acap_declaration.

    "! The same as OData CSDL JSON (OData-CSDL-JSON 4.0), for $metadata?$format=json
    CLASS-METHODS metadata_json
      IMPORTING service       TYPE zif_acap_model=>ty_service
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_acap_declaration.

    "! The service document (the response of the service root)
    CLASS-METHODS service_document
      IMPORTING service       TYPE zif_acap_model=>ty_service
      RETURNING VALUE(result) TYPE string.

  PRIVATE SECTION.
    "! What only drafts add to a property: nullable and default, as attributes or as JSON members
    CLASS-METHODS draft_default
      IMPORTING field         TYPE zif_acap_model=>ty_field
                json          TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(result) TYPE string.
    "! The type of a draft message, which DraftMessages is a list of
    CLASS-METHODS message_type
      IMPORTING json          TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(result) TYPE string.
    "! The annotations of the entities with drafts, on types, sets and properties
    CLASS-METHODS draft_annotations
      IMPORTING service       TYPE zif_acap_model=>ty_service
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS json_draft_annotations
      IMPORTING service       TYPE zif_acap_model=>ty_service
      RETURNING VALUE(result) TYPE string.
    TYPES:
      BEGIN OF ty_admin_label,
        prop   TYPE string,
        label  TYPE string,
        hidden TYPE abap_bool,
      END OF ty_admin_label,
      ty_admin_labels TYPE STANDARD TABLE OF ty_admin_label WITH EMPTY KEY.
    CLASS-METHODS admin_labels
      RETURNING VALUE(result) TYPE ty_admin_labels.
    CLASS-METHODS has_drafts
      IMPORTING service       TYPE zif_acap_model=>ty_service
      RETURNING VALUE(result) TYPE abap_bool.
    "! The $apply transformations of the vocabulary that ACAP runs (ZCL_ACAP_APPLY)
    CLASS-METHODS transformations
      IMPORTING service       TYPE zif_acap_model=>ty_service
      RETURNING VALUE(result) TYPE string_table.
    "! The properties that describe a node of a tree (@hierarchy); none for an entity that is no tree
    CLASS-METHODS tree_properties
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE string_table.
    CLASS-METHODS js
      IMPORTING value         TYPE string
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS json_property
      IMPORTING field         TYPE zif_acap_model=>ty_field
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS json_operation
      IMPORTING service       TYPE zif_acap_model=>ty_service
                operation     TYPE zif_acap_model=>ty_operation
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS attr
      IMPORTING value         TYPE string
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS property
      IMPORTING field         TYPE zif_acap_model=>ty_field
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS entity_type
      IMPORTING service       TYPE zif_acap_model=>ty_service
                entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE string.
    "! Type, length and decimals of a parameter, a result or a field of a declared type
    CLASS-METHODS type_attributes
      IMPORTING param         TYPE zif_acap_model=>ty_param
                ns            TYPE string
                as_json       TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS operation_element
      IMPORTING service       TYPE zif_acap_model=>ty_service
                operation     TYPE zif_acap_model=>ty_operation
      RETURNING VALUE(result) TYPE string.
    "! Takes the fields out of the mandatory ones whose @Common.FieldControl the declaration writes: a term occurs once
    CLASS-METHODS without_controlled
      IMPORTING service TYPE zif_acap_model=>ty_service
                terms   TYPE zcl_acap_vocabulary=>ty_terms
      CHANGING  entity  TYPE zif_acap_model=>ty_entity.
    "! Which vocabularies the annotations need besides Core, Capabilities and Aggregation
    CLASS-METHODS vocabularies
      IMPORTING service    TYPE zif_acap_model=>ty_service
                terms      TYPE zcl_acap_vocabulary=>ty_terms
      EXPORTING common     TYPE abap_bool
                validation TYPE abap_bool
                hierarchy  TYPE abap_bool
                measures   TYPE abap_bool
                "! UI, Analytics, Communication, HTML5 and PersonalData, those that are used
                more       TYPE string_table.
    "! The annotations of the declaration on a target, as JSON members with a comma before each; takes them out of terms
    CLASS-METHODS taken
      IMPORTING target        TYPE string
      CHANGING  terms         TYPE zcl_acap_vocabulary=>ty_terms
      RETURNING VALUE(result) TYPE string.
    "! What an entity set with @Aggregation.ApplySupported says, as XML elements or as JSON members. Fiori elements
    "! does not read it from the container. A property has a default aggregation or it can be grouped, a currency
    "! or unit both
    CLASS-METHODS aggregation_terms
      IMPORTING service       TYPE zif_acap_model=>ty_service
                entity        TYPE zif_acap_model=>ty_entity
                json          TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(result) TYPE string.
    "! Title, description, mandatory, limits, pattern and value list of a property, as XML elements
    CLASS-METHODS field_terms
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                field         TYPE zif_acap_model=>ty_field
      RETURNING VALUE(result) TYPE string.
    "! The same as JSON members, separated by commas
    CLASS-METHODS json_field_terms
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                field         TYPE zif_acap_model=>ty_field
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS side_effect_terms
      IMPORTING effects       TYPE zif_acap_model=>ty_side_effects
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS json_side_effect_terms
      IMPORTING effects       TYPE zif_acap_model=>ty_side_effects
      RETURNING VALUE(result) TYPE string_table.
ENDCLASS.



CLASS zcl_acap_csdl IMPLEMENTATION.

  METHOD has_drafts.
    result = xsdbool( line_exists( service-entities[ internal = abap_true ] ) ).
  ENDMETHOD.


  METHOD draft_default.
    IF field-of_draft = abap_false.
      RETURN.
    ENDIF.
    CASE field-prop.
      WHEN `IsActiveEntity`.
        result = COND #( WHEN json = abap_true THEN `,"$DefaultValue":true` ELSE ` DefaultValue="true"` ).
      WHEN `HasActiveEntity` OR `HasDraftEntity`.
        result = COND #( WHEN json = abap_true THEN `,"$Nullable":false,"$DefaultValue":false`
                         ELSE ` Nullable="false" DefaultValue="false"` ).
      WHEN `DraftMessages`.
        result = COND #( WHEN json = abap_true THEN `,"$Nullable":true` ELSE ` Nullable="true"` ).
    ENDCASE.
  ENDMETHOD.


  METHOD message_type.
    IF json = abap_true.
      result = `{"$Kind":"ComplexType","code":{"$Nullable":true},"message":{"$Nullable":true},"target":{"$Nullable":true},`
            && `"additionalTargets":{"$Collection":true,"$Nullable":true},"transition":{"$Type":"Edm.Boolean","$Nullable":true},`
            && `"numericSeverity":{"$Type":"Edm.Byte","$Nullable":true},"longtextUrl":{"$Nullable":true}}`.
      RETURN.
    ENDIF.
    result = |<ComplexType Name="DRAFT_{ zcl_acap_draft_model=>admin }_DraftMessage"><Property Name="code" Type="Edm.String"/>|
          && `<Property Name="message" Type="Edm.String"/><Property Name="target" Type="Edm.String"/>`
          && `<Property Name="additionalTargets" Type="Collection(Edm.String)" Nullable="true"/>`
          && `<Property Name="transition" Type="Edm.Boolean"/><Property Name="numericSeverity" Type="Edm.Byte"/>`
          && |<Property Name="longtextUrl" Type="Edm.String"/></ComplexType>\n|.
  ENDMETHOD.


  METHOD admin_labels.
    result = VALUE #( ( prop = `DraftUUID` label = `Draft (Technical ID)` hidden = abap_true )
                      ( prop = `CreationDateTime` label = `Draft Created On` )
                      ( prop = `CreatedByUser` label = `Draft Created By` )
                      ( prop = `DraftIsCreatedByMe` label = `Draft Created By Me` hidden = abap_true )
                      ( prop = `LastChangeDateTime` label = `Draft Last Changed On` )
                      ( prop = `LastChangedByUser` label = `Draft Last Changed By` )
                      ( prop = `InProcessByUser` label = `Draft In Process By` )
                      ( prop = `DraftIsProcessedByMe` label = `Draft In Process By Me` hidden = abap_true ) ).
  ENDMETHOD.


  METHOD draft_annotations.
    DATA(ns) = attr( service-name ).
    DATA(hide) = `<Annotation Term="UI.Hidden" Bool="true"/>`.
    " every change is followed by a read of the messages
    DATA(fetch) = `<Annotation Term="Common.SideEffects" Qualifier="alwaysFetchMessages"><Record Type="Common.SideEffectsType">`
               && `<PropertyValue Property="SourceEntities"><Collection><NavigationPropertyPath></NavigationPropertyPath></Collection></PropertyValue>`
               && `<PropertyValue Property="TargetProperties"><Collection><String>DraftMessages</String></Collection></PropertyValue>`
               && `</Record></Annotation>`.
    LOOP AT service-entities INTO DATA(entity) WHERE draft-root IS NOT INITIAL.
      DATA(type) = |{ ns }.{ attr( entity-name ) }|.
      DATA(is_root) = xsdbool( entity-name = entity-draft-root ).
      DATA(kind) = COND string( WHEN is_root = abap_true THEN `Root` ELSE `Node` ).
      result = result && |<Annotations Target="{ type }">{ fetch }<Annotation Term="Common.Messages" Path="DraftMessages"/></Annotations>|
            && |<Annotations Target="{ ns }.EntityContainer/{ attr( entity-name ) }">|
            && |<Annotation Term="Common.Draft{ kind }"><Record Type="Common.Draft{ kind }Type">|
            && COND string( WHEN is_root = abap_true
                            THEN |<PropertyValue Property="ActivationAction" String="{ ns }.draftActivate"/>|
                              && |<PropertyValue Property="EditAction" String="{ ns }.draftEdit"/>| )
            && |<PropertyValue Property="PreparationAction" String="{ ns }.draftPrepare"/></Record></Annotation>{ fetch }</Annotations>|.
      LOOP AT VALUE string_table( ( `IsActiveEntity` ) ( `HasActiveEntity` ) ( `HasDraftEntity` ) ( zcl_acap_draft_model=>admin ) ) INTO DATA(name).
        result = result && |<Annotations Target="{ type }/{ name }">{ hide }</Annotations>|.
      ENDLOOP.
      result = result && |<Annotations Target="{ type }/DraftMessages"><Annotation Term="Core.Computed" Bool="true"/></Annotations>|.
    ENDLOOP.
    LOOP AT admin_labels( ) INTO DATA(label).
      result = result && |<Annotations Target="{ ns }.{ zcl_acap_draft_model=>admin }/{ label-prop }">|
            && COND string( WHEN label-hidden = abap_true THEN hide )
            && |<Annotation Term="Common.Label" String="{ label-label }"/></Annotations>|.
    ENDLOOP.
  ENDMETHOD.


  METHOD json_draft_annotations.
    DATA(ns) = service-name.
    LOOP AT service-entities INTO DATA(entity) WHERE draft-root IS NOT INITIAL.
      LOOP AT VALUE string_table( ( `IsActiveEntity` ) ( `HasActiveEntity` ) ( `HasDraftEntity` ) ( zcl_acap_draft_model=>admin ) ) INTO DATA(name).
        result = result && |,{ js( |{ ns }.{ entity-name }/{ name }| ) }:\{"@UI.Hidden":true\}|.
      ENDLOOP.
      result = result && |,{ js( |{ ns }.{ entity-name }/DraftMessages| ) }:\{"@Core.Computed":true\}|.
    ENDLOOP.
    LOOP AT admin_labels( ) INTO DATA(label).
      result = result && |,{ js( |{ ns }.{ zcl_acap_draft_model=>admin }/{ label-prop }| ) }:|
            && |\{{ COND string( WHEN label-hidden = abap_true THEN `"@UI.Hidden":true,` ) }"@Common.Label":{ js( label-label ) }\}|.
    ENDLOOP.
  ENDMETHOD.


  METHOD transformations.
    result = VALUE #( ( `aggregate` ) ( `groupby` ) ( `concat` ) ( `identity` ) ( `filter` ) ( `search` ) ( `compute` )
                      ( `bottomcount` ) ( `bottomsum` ) ( `bottompercent` ) ( `topcount` ) ( `topsum` ) ( `toppercent` )
                      ( `orderby` ) ( `top` ) ( `skip` ) ).
    LOOP AT service-entities TRANSPORTING NO FIELDS WHERE hierarchy IS NOT INITIAL.
      result = VALUE #( BASE result ( `ancestors` ) ( `descendants` ) ( `traverse` ) ).
      EXIT.
    ENDLOOP.
  ENDMETHOD.


  METHOD tree_properties.
    result = VALUE #( FOR field IN entity-fields WHERE ( of_tree = abap_true ) ( field-prop ) ).
  ENDMETHOD.


  METHOD attr.
    result = escape( val = value format = cl_abap_format=>e_xml_attr ).
  ENDMETHOD.


  METHOD property.
    result = |<Property Name="{ attr( field-prop ) }" Type="{ field-edm }"|.
    IF field-is_key = abap_true.
      result = result && | Nullable="false"|.
    ENDIF.
    CASE field-edm.
      WHEN `Edm.String` OR `Edm.Binary`.
        IF field-length > 0.
          result = result && | MaxLength="{ field-length }"|.
        ENDIF.
      WHEN `Edm.Decimal`.
        result = result && | Precision="{ field-length }"|
              && COND string( WHEN field-decimals >= 0 THEN | Scale="{ field-decimals }"| ELSE | Scale="variable"| ).
      WHEN `Edm.DateTimeOffset`.
        result = result && | Precision="7"|.
    ENDCASE.
    result = result && draft_default( field ) && |/>|.
  ENDMETHOD.


  METHOD entity_type.
    DATA(ns) = attr( service-name ).
    result = |<EntityType Name="{ attr( entity-name ) }"{ COND #( WHEN entity-media_stream IS NOT INITIAL THEN ` HasStream="true"` ) }><Key>|.
    LOOP AT entity-keys INTO DATA(key).
      result = result && |<PropertyRef Name="{ attr( entity-fields[ name = key ]-prop ) }"/>|.
    ENDLOOP.
    result = result && |</Key>|.
    LOOP AT entity-fields INTO DATA(field).
      result = result && property( field ).
    ENDLOOP.
    LOOP AT entity-streams INTO field.
      result = result && |<Property Name="{ attr( field-prop ) }" Type="Edm.Stream"/>|.
    ENDLOOP.
    LOOP AT entity-compositions INTO DATA(composition).
      result = result && |<NavigationProperty Name="{ attr( composition-name ) }" |
            && |Type="{ COND string( WHEN composition-many = abap_true THEN |Collection({ ns }.{ attr( composition-target ) })|
                                     ELSE |{ ns }.{ attr( composition-target ) }| ) }" Partner="up_">|
            && |<OnDelete Action="Cascade"/></NavigationProperty>|.
    ENDLOOP.
    " associations: to-one, with the referential constraint of their link fields
    LOOP AT entity-associations INTO DATA(association) WHERE owned = abap_false.
      DATA(target) = service-entities[ name = association-target ].
      result = result && |<NavigationProperty Name="{ attr( association-name ) }" Type="{ ns }.{ attr( association-target ) }"|
            && COND string( WHEN target-internal = abap_true THEN ` ContainsTarget="true"` ) && `>`.
      LOOP AT zcl_acap_draft_model=>links_of( association ) INTO DATA(constraint).
        IF association-of_draft = abap_true.
          EXIT.
        ENDIF.
        result = result
              && |<ReferentialConstraint Property="{ attr( entity-fields[ name = constraint-parent_field ]-prop ) }" |
              && |ReferencedProperty="{ attr( target-fields[ name = constraint-child_field ]-prop ) }"/>|.
      ENDLOOP.
      result = result && |</NavigationProperty>|.
    ENDLOOP.
    LOOP AT entity-to_many INTO DATA(many).
      result = result && |<NavigationProperty Name="{ attr( many-name ) }" Type="Collection({ ns }.{ attr( many-target ) })"/>|.
    ENDLOOP.
    " the parent of a composition child, reachable as up_
    LOOP AT service-entities INTO DATA(parent).
      LOOP AT parent-compositions INTO composition WHERE target = entity-name.
        result = result && |<NavigationProperty Name="up_" Type="{ ns }.{ attr( parent-name ) }" |
              && |Nullable="false" Partner="{ attr( composition-name ) }">|.
        LOOP AT zcl_acap_draft_model=>links_of( composition ) INTO DATA(link).
          result = result
                && |<ReferentialConstraint Property="{ attr( entity-fields[ name = link-child_field ]-prop ) }" |
                && |ReferencedProperty="{ attr( parent-fields[ name = link-parent_field ]-prop ) }"/>|.
        ENDLOOP.
        result = result && |</NavigationProperty>|.
      ENDLOOP.
    ENDLOOP.
    result = result && |</EntityType>|.
  ENDMETHOD.


  METHOD type_attributes.
    DATA(type) = COND string( WHEN param-structure IS INITIAL THEN param-edm ELSE |{ ns }.{ param-structure }| ).
    IF as_json = abap_true.
      result = |"$Type":{ js( type ) }|
            && COND string( WHEN param-many = abap_true THEN `,"$Collection":true` )
            && COND string( WHEN param-length > 0 THEN |,"{ COND string( WHEN param-edm = `Edm.String` THEN `$MaxLength` ELSE `$Precision` ) }":{ param-length }| )
            && COND string( WHEN param-length > 0 AND param-edm = `Edm.Decimal` THEN |,"$Scale":{ param-decimals }| ).
      RETURN.
    ENDIF.
    result = | Type="{ COND string( WHEN param-many = abap_true THEN |Collection({ attr( type ) })| ELSE attr( type ) ) }"|
          && COND string( WHEN param-length > 0 THEN | { COND string( WHEN param-edm = `Edm.String` THEN `MaxLength` ELSE `Precision` ) }="{ param-length }"| )
          && COND string( WHEN param-length > 0 AND param-edm = `Edm.Decimal` THEN | Scale="{ param-decimals }"| ).
  ENDMETHOD.


  METHOD operation_element.
    DATA(ns) = attr( service-name ).
    DATA(tag) = COND string( WHEN operation-is_function = abap_true THEN `Function` ELSE `Action` ).
    result = |<{ tag } Name="{ attr( operation-name ) }"|.
    IF operation-entity IS NOT INITIAL.
      result = result && | IsBound="true"|
            && COND string( WHEN operation-entity = operation-returns_entity AND operation-collection = abap_false
                                 AND has_drafts( service ) = abap_true THEN ` EntitySetPath="in"` )
            && |><Parameter Name="in" Type="|
            && COND string( WHEN operation-collection = abap_true THEN |Collection({ ns }.{ attr( operation-entity ) })|
                            ELSE |{ ns }.{ attr( operation-entity ) }| ) && |"/>|.
    ELSE.
      result = result && |>|.
    ENDIF.
    LOOP AT operation-params INTO DATA(param).
      result = result && |<Parameter Name="{ attr( param-name ) }"{ type_attributes( param = param ns = ns ) }/>|.
    ENDLOOP.
    IF operation-returns IS NOT INITIAL.
      result = result && |<ReturnType{ type_attributes( param = operation-result ns = ns ) }/>|.
    ENDIF.
    result = result && |</{ tag }>|.
  ENDMETHOD.


  METHOD without_controlled.
    LOOP AT terms INTO DATA(term) WHERE term = `Common.FieldControl`.
      LOOP AT entity-fields INTO DATA(field).
        IF term-target = |{ service-name }.{ entity-name }/{ field-prop }|.
          DELETE entity-required WHERE table_line = field-name.
        ENDIF.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD taken.
    LOOP AT terms INTO DATA(term) WHERE target = target.
      result = result && `,` && term-json.
    ENDLOOP.
    DELETE terms WHERE target = target.
  ENDMETHOD.


  METHOD vocabularies.
    CLEAR: common, validation, hierarchy, measures, more.
    common = xsdbool( has_drafts( service ) = abap_true OR zcl_acap_vocabulary=>uses( terms = terms vocabulary = `Common` ) = abap_true ).
    DATA(ui) = xsdbool( has_drafts( service ) = abap_true OR zcl_acap_vocabulary=>uses( terms = terms vocabulary = `UI` ) = abap_true ).
    LOOP AT service-entities INTO DATA(coded).
      LOOP AT coded-fields TRANSPORTING NO FIELDS WHERE text_arrangement IS NOT INITIAL.
        ui = abap_true.
      ENDLOOP.
    ENDLOOP.
    IF ui = abap_true.
      APPEND `UI` TO more.
    ENDIF.
    LOOP AT VALUE string_table( ( `Analytics` ) ( `Communication` ) ( `HTML5` ) ( `PersonalData` ) ) INTO DATA(name).
      IF zcl_acap_vocabulary=>uses( terms = terms vocabulary = name ).
        APPEND name TO more.
      ENDIF.
    ENDLOOP.
    LOOP AT service-entities INTO DATA(entity).
      IF entity-hierarchy IS NOT INITIAL.
        hierarchy = abap_true.
      ENDIF.
      IF entity-title IS NOT INITIAL OR entity-side_effects IS NOT INITIAL
          OR entity-required IS NOT INITIAL.
        common = abap_true.
      ENDIF.
      LOOP AT entity-fields INTO DATA(field).
        IF field-title IS NOT INITIAL OR field-text IS NOT INITIAL OR field-value_list IS NOT INITIAL.
          common = abap_true.
        ENDIF.
        IF field-values IS NOT INITIAL OR field-range IS NOT INITIAL OR field-pattern IS NOT INITIAL.
          validation = abap_true.
        ENDIF.
        IF field-unit IS NOT INITIAL.
          measures = abap_true.
        ENDIF.
      ENDLOOP.
      LOOP AT entity-streams TRANSPORTING NO FIELDS WHERE title IS NOT INITIAL.
        common = abap_true.
      ENDLOOP.
    ENDLOOP.
    LOOP AT service-operations TRANSPORTING NO FIELDS WHERE side_effects IS NOT INITIAL.
      common = abap_true.
    ENDLOOP.
  ENDMETHOD.


  METHOD aggregation_terms.
    DATA grouped TYPE string_table.
    DATA measured TYPE string_table.
    DATA custom TYPE string_table.
    LOOP AT entity-fields INTO DATA(field) WHERE virtual = abap_false AND edm <> `Edm.Binary`.
      DATA(prop) = COND string( WHEN json = abap_true THEN js( field-prop ) ELSE attr( field-prop ) ).
      " a text without a limited length cannot be grouped by the database
      IF ( field-aggregate IS INITIAL OR field-aggregate = `unit` ) AND field-type_kind <> cl_abap_typedescr=>typekind_string.
        APPEND COND #( WHEN json = abap_true THEN prop ELSE |<PropertyPath>{ prop }</PropertyPath>| ) TO grouped.
      ENDIF.
      IF field-aggregate IS INITIAL.
        CONTINUE.
      ENDIF.
      IF field-aggregate <> `unit`.
        APPEND COND #( WHEN json = abap_true
                       THEN |\{"Property":{ prop },"RecommendedAggregationMethod":"{ field-aggregate }"\}|
                       ELSE |<Record><PropertyValue Property="Property" PropertyPath="{ prop }"/>|
                         && |<PropertyValue Property="RecommendedAggregationMethod" String="{ field-aggregate }"/></Record>| ) TO measured.
      ENDIF.
      " the types ZCL_ACAP_APPLY answers with
      DATA(small) = xsdbool( field-edm = `Edm.Byte` OR field-edm = `Edm.Int16` OR field-edm = `Edm.Int32` ).
      DATA(type) = SWITCH string( field-aggregate
        WHEN `average` THEN COND #( WHEN small = abap_true OR field-edm = `Edm.Double` THEN `Edm.Double` ELSE `Edm.Decimal` )
        WHEN `countdistinct` THEN COND #( WHEN small = abap_true THEN `Edm.Int32` ELSE `Edm.Int64` )
        ELSE field-edm ).
      APPEND COND #( WHEN json = abap_true
                     THEN |"@Aggregation.CustomAggregate#{ field-prop }":"{ type }"|
                     ELSE |<Annotation Term="Aggregation.CustomAggregate" Qualifier="{ prop }" String="{ type }"/>| ) TO custom.
    ENDLOOP.
    IF json = abap_true.
      result = |"@Aggregation.ApplySupported":\{"Transformations":[|
            && concat_lines_of( table = VALUE string_table( FOR name IN transformations( service ) ( js( name ) ) ) sep = `,` )
            && |],"Rollup":"SingleHierarchy","GroupableProperties":[{ concat_lines_of( table = grouped sep = `,` ) }],|
            && |"AggregatableProperties":[{ concat_lines_of( table = measured sep = `,` ) }]\}|
            && COND string( WHEN custom IS NOT INITIAL THEN `,` && concat_lines_of( table = custom sep = `,` ) ).
      RETURN.
    ENDIF.
    result = |<Annotation Term="Aggregation.ApplySupported"><Record><PropertyValue Property="Transformations"><Collection>|
          && concat_lines_of( VALUE string_table( FOR name IN transformations( service ) ( |<String>{ name }</String>| ) ) )
          && |</Collection></PropertyValue><PropertyValue Property="Rollup" EnumMember="Aggregation.RollupType/SingleHierarchy"/>|
          && |<PropertyValue Property="GroupableProperties"><Collection>{ concat_lines_of( grouped ) }</Collection></PropertyValue>|
          && |<PropertyValue Property="AggregatableProperties"><Collection>{ concat_lines_of( measured ) }</Collection></PropertyValue>|
          && |</Record></Annotation>{ concat_lines_of( custom ) }|.
  ENDMETHOD.


  METHOD field_terms.
    IF field-title IS NOT INITIAL.
      result = |<Annotation Term="Common.Label" String="{ attr( field-title ) }"/>|.
    ENDIF.
    IF field-description IS NOT INITIAL.
      result = result && |<Annotation Term="Core.Description" String="{ attr( field-description ) }"/>|.
    ENDIF.
    IF line_exists( entity-required[ table_line = field-name ] ).
      result = result && |<Annotation Term="Common.FieldControl" EnumMember="Common.FieldControlType/Mandatory"/>|.
    ENDIF.
    DATA(type) = SWITCH string( field-edm
                                WHEN `Edm.Decimal` THEN `Decimal`
                                WHEN `Edm.Double`  THEN `Float`
                                WHEN `Edm.Date`    THEN `Date`
                                WHEN `Edm.DateTimeOffset` THEN `DateTimeOffset`
                                ELSE `Int` ).
    DATA(exclusive) = `><Annotation Term="Validation.Exclusive" Bool="true"/></Annotation>`.
    IF field-range-low IS NOT INITIAL.
      result = result && |<Annotation Term="Validation.Minimum" { type }="{ attr( field-range-low ) }"|
            && COND string( WHEN field-range-low_exclusive = abap_true THEN exclusive ELSE `/>` ).
    ENDIF.
    IF field-range-high IS NOT INITIAL.
      result = result && |<Annotation Term="Validation.Maximum" { type }="{ attr( field-range-high ) }"|
            && COND string( WHEN field-range-high_exclusive = abap_true THEN exclusive ELSE `/>` ).
    ENDIF.
    IF field-pattern IS NOT INITIAL.
      result = result && |<Annotation Term="Validation.Pattern" String="{ attr( field-pattern ) }"/>|.
    ENDIF.
    IF field-value_list IS NOT INITIAL.
      result = result && |<Annotation Term="Common.ValueList"><Record Type="Common.ValueListType">|
            && |<PropertyValue Property="CollectionPath" String="{ attr( field-value_list-entity ) }"/>|
            && |<PropertyValue Property="Label" String="{ attr( field-value_list-label ) }"/>|
            && |<PropertyValue Property="Parameters"><Collection>|.
      LOOP AT field-value_list-parameters INTO DATA(parameter).
        result = result && |<Record Type="Common.ValueListParameter{ parameter-type }">|
              && COND string( WHEN parameter-local IS NOT INITIAL
                              THEN |<PropertyValue Property="LocalDataProperty" PropertyPath="{ attr( parameter-local ) }"/>| )
              && |<PropertyValue Property="ValueListProperty" String="{ attr( parameter-value ) }"/></Record>|.
      ENDLOOP.
      result = result && |</Collection></PropertyValue></Record></Annotation>|.
    ENDIF.
    IF field-fixed_values = abap_true.
      result = result && |<Annotation Term="Common.ValueListWithFixedValues" Bool="true"/>|.
    ENDIF.
    IF field-unit IS NOT INITIAL.
      result = result && |<Annotation Term="Measures.{ COND string( WHEN field-is_currency = abap_true THEN `ISOCurrency` ELSE `Unit` ) }" |
            && |Path="{ attr( field-unit ) }"/>|.
    ENDIF.
  ENDMETHOD.


  METHOD json_field_terms.
    DATA terms TYPE string_table.
    IF field-title IS NOT INITIAL.
      APPEND |"@Common.Label":{ js( field-title ) }| TO terms.
    ENDIF.
    IF field-description IS NOT INITIAL.
      APPEND |"@Core.Description":{ js( field-description ) }| TO terms.
    ENDIF.
    IF line_exists( entity-required[ table_line = field-name ] ).
      APPEND `"@Common.FieldControl":"Mandatory"` TO terms.
    ENDIF.
    DATA(quoted) = xsdbool( field-edm = `Edm.Date` OR field-edm = `Edm.DateTimeOffset` ).
    IF field-range-low IS NOT INITIAL.
      APPEND |"@Validation.Minimum":{ COND string( WHEN quoted = abap_true THEN js( field-range-low ) ELSE field-range-low ) }| TO terms.
      IF field-range-low_exclusive = abap_true.
        APPEND `"@Validation.Minimum@Validation.Exclusive":true` TO terms.
      ENDIF.
    ENDIF.
    IF field-range-high IS NOT INITIAL.
      APPEND |"@Validation.Maximum":{ COND string( WHEN quoted = abap_true THEN js( field-range-high ) ELSE field-range-high ) }| TO terms.
      IF field-range-high_exclusive = abap_true.
        APPEND `"@Validation.Maximum@Validation.Exclusive":true` TO terms.
      ENDIF.
    ENDIF.
    IF field-pattern IS NOT INITIAL.
      APPEND |"@Validation.Pattern":{ js( field-pattern ) }| TO terms.
    ENDIF.
    IF field-value_list IS NOT INITIAL.
      DATA(parameters) = VALUE string_table( ).
      LOOP AT field-value_list-parameters INTO DATA(parameter).
        APPEND |\{"@type":"https://sap.github.io/odata-vocabularies/vocabularies/Common.json#|
            && |com.sap.vocabularies.Common.v1.ValueListParameter{ parameter-type }",|
            && COND string( WHEN parameter-local IS NOT INITIAL THEN |"LocalDataProperty":{ js( parameter-local ) },| )
            && |"ValueListProperty":{ js( parameter-value ) }\}| TO parameters.
      ENDLOOP.
      APPEND |"@Common.ValueList":\{"CollectionPath":{ js( field-value_list-entity ) },"Label":{ js( field-value_list-label ) },|
          && |"Parameters":[{ concat_lines_of( table = parameters sep = `,` ) }]\}| TO terms.
    ENDIF.
    IF field-fixed_values = abap_true.
      APPEND `"@Common.ValueListWithFixedValues":true` TO terms.
    ENDIF.
    IF field-unit IS NOT INITIAL.
      APPEND |"@Measures.{ COND string( WHEN field-is_currency = abap_true THEN `ISOCurrency` ELSE `Unit` ) }":|
          && |\{"$Path":{ js( field-unit ) }\}| TO terms.
    ENDIF.
    result = concat_lines_of( table = terms sep = `,` ).
  ENDMETHOD.


  METHOD side_effect_terms.
    LOOP AT effects INTO DATA(effect).
      result = result && |<Annotation Term="Common.SideEffects"{ COND string( WHEN effect-qualifier IS NOT INITIAL
                                                                 THEN | Qualifier="{ attr( effect-qualifier ) }"| ) }>|
            && |<Record Type="Common.SideEffectsType">|.
      TYPES: BEGIN OF ty_part,
               name    TYPE string,
               element TYPE string,
               paths   TYPE string_table,
             END OF ty_part.
      TYPES ty_parts TYPE STANDARD TABLE OF ty_part WITH EMPTY KEY.
      LOOP AT VALUE ty_parts(
                ( name = `SourceProperties` element = `PropertyPath` paths = effect-source_properties )
                ( name = `SourceEntities` element = `NavigationPropertyPath` paths = effect-source_entities )
                ( name = `TargetProperties` element = `String` paths = effect-target_properties )
                ( name = `TargetEntities` element = `NavigationPropertyPath` paths = effect-target_entities ) ) INTO DATA(part).
        IF part-paths IS NOT INITIAL.
          result = result && |<PropertyValue Property="{ part-name }"><Collection>|
                && concat_lines_of( VALUE string_table( FOR path IN part-paths
                                                        ( |<{ part-element }>{ attr( path ) }</{ part-element }>| ) ) )
                && |</Collection></PropertyValue>|.
        ENDIF.
      ENDLOOP.
      result = result && |</Record></Annotation>|.
    ENDLOOP.
  ENDMETHOD.


  METHOD json_side_effect_terms.
    LOOP AT effects INTO DATA(effect).
      TYPES: BEGIN OF ty_part,
               name  TYPE string,
               paths TYPE string_table,
             END OF ty_part.
      TYPES ty_parts TYPE STANDARD TABLE OF ty_part WITH EMPTY KEY.
      DATA(members) = VALUE string_table( ).
      LOOP AT VALUE ty_parts( ( name = `SourceProperties` paths = effect-source_properties )
                              ( name = `SourceEntities` paths = effect-source_entities )
                              ( name = `TargetProperties` paths = effect-target_properties )
                              ( name = `TargetEntities` paths = effect-target_entities ) ) INTO DATA(part).
        IF part-paths IS NOT INITIAL.
          APPEND |{ js( part-name ) }:[{ concat_lines_of( table = VALUE string_table( FOR path IN part-paths ( js( path ) ) )
                                                          sep   = `,` ) }]| TO members.
        ENDIF.
      ENDLOOP.
      APPEND |"@Common.SideEffects{ COND string( WHEN effect-qualifier IS NOT INITIAL THEN `#` && effect-qualifier ) }":|
          && |\{{ concat_lines_of( table = members sep = `,` ) }\}| TO result.
    ENDLOOP.
  ENDMETHOD.


  METHOD metadata.
    DATA(ns) = attr( service-name ).
    DATA(core) = `https://oasis-tcs.github.io/odata-vocabularies/vocabularies/Org.OData.Core.V1.xml`.
    DATA(capabilities) = `https://oasis-tcs.github.io/odata-vocabularies/vocabularies/Org.OData.Capabilities.V1.xml`.
    DATA(common) = `https://sap.github.io/odata-vocabularies/vocabularies/Common.xml`.
    DATA(aggregation) = `https://oasis-tcs.github.io/odata-vocabularies/vocabularies/Org.OData.Aggregation.V1.xml`.
    DATA(validation) = `https://oasis-tcs.github.io/odata-vocabularies/vocabularies/Org.OData.Validation.V1.xml`.
    DATA(own) = zcl_acap_vocabulary=>terms_of( service ).
    vocabularies( EXPORTING service = service terms = own
                  IMPORTING common = DATA(has_common) validation = DATA(has_validation) hierarchy = DATA(has_hierarchy)
                            measures = DATA(has_measures) more = DATA(more_vocabularies) ).
    result = |<?xml version="1.0" encoding="utf-8"?>\n|
          && |<edmx:Edmx Version="4.0" xmlns:edmx="http://docs.oasis-open.org/odata/ns/edmx">\n|
          && |<edmx:Reference Uri="{ core }"><edmx:Include Alias="Core" Namespace="Org.OData.Core.V1"/></edmx:Reference>\n|
          && |<edmx:Reference Uri="{ capabilities }">|
          && |<edmx:Include Alias="Capabilities" Namespace="Org.OData.Capabilities.V1"/></edmx:Reference>\n|
          && |<edmx:Reference Uri="{ aggregation }">|
          && |<edmx:Include Alias="Aggregation" Namespace="Org.OData.Aggregation.V1"/></edmx:Reference>\n|
          && COND string( WHEN has_common = abap_true
                          THEN |<edmx:Reference Uri="{ common }">|
                            && |<edmx:Include Alias="Common" Namespace="com.sap.vocabularies.Common.v1"/></edmx:Reference>\n| )
          && COND string( WHEN has_validation = abap_true
                          THEN |<edmx:Reference Uri="{ validation }">|
                            && |<edmx:Include Alias="Validation" Namespace="Org.OData.Validation.V1"/></edmx:Reference>\n| )
          && COND string( WHEN has_measures = abap_true
                          THEN `<edmx:Reference Uri="https://oasis-tcs.github.io/odata-vocabularies/vocabularies/Org.OData.Measures.V1.xml">`
                            && |<edmx:Include Alias="Measures" Namespace="Org.OData.Measures.V1"/></edmx:Reference>\n| )
          && COND string( WHEN has_hierarchy = abap_true
                          THEN `<edmx:Reference Uri="https://sap.github.io/odata-vocabularies/vocabularies/Hierarchy.xml">`
                            && |<edmx:Include Alias="Hierarchy" Namespace="com.sap.vocabularies.Hierarchy.v1"/></edmx:Reference>\n| )
          && concat_lines_of( VALUE string_table( FOR alias IN more_vocabularies
               ( |<edmx:Reference Uri="https://sap.github.io/odata-vocabularies/vocabularies/{ alias }.xml">|
              && |<edmx:Include Alias="{ alias }" Namespace="com.sap.vocabularies.{ alias }.v1"/></edmx:Reference>\n| ) ) )
          && |<edmx:DataServices><Schema Namespace="{ ns }" xmlns="http://docs.oasis-open.org/odata/ns/edm">\n|.
    LOOP AT service-entities INTO DATA(entity).
      result = result && entity_type( service = service entity = entity ) && |\n|.
    ENDLOOP.
    IF has_drafts( service ) = abap_true.
      result = result && message_type( ).
    ENDIF.

    LOOP AT service-types INTO DATA(type).
      result = result && |<ComplexType Name="{ attr( type-name ) }">|.
      LOOP AT type-fields INTO DATA(type_field).
        result = result && |<Property Name="{ attr( type_field-name ) }"{ type_attributes( param = type_field ns = ns ) }/>|.
      ENDLOOP.
      result = result && |</ComplexType>\n|.
    ENDLOOP.

    LOOP AT service-operations INTO DATA(operation).
      result = result && operation_element( service = service operation = operation ) && |\n|.
    ENDLOOP.

    result = result && |<EntityContainer Name="EntityContainer">\n|.
    LOOP AT service-entities INTO entity WHERE internal = abap_false.
      DATA(element) = COND string( WHEN entity-singleton = abap_true THEN `Singleton` ELSE `EntitySet` ).
      result = result && |<{ element } Name="{ attr( entity-name ) }" |
            && COND string( WHEN entity-singleton = abap_true THEN `Type` ELSE `EntityType` )
            && |="{ ns }.{ attr( entity-name ) }">|.
      LOOP AT entity-compositions INTO DATA(composition).
        result = result && |<NavigationPropertyBinding Path="{ attr( composition-name ) }" Target="{ attr( composition-target ) }"/>|.
      ENDLOOP.
      LOOP AT entity-associations INTO DATA(bound_association) WHERE owned = abap_false AND target <> zcl_acap_draft_model=>admin.
        result = result && |<NavigationPropertyBinding Path="{ attr( bound_association-name ) }" Target="{ attr( bound_association-target ) }"/>|.
      ENDLOOP.
      LOOP AT entity-to_many INTO DATA(bound_many).
        result = result && |<NavigationPropertyBinding Path="{ attr( bound_many-name ) }" Target="{ attr( bound_many-target ) }"/>|.
      ENDLOOP.
      LOOP AT service-entities INTO DATA(parent).
        IF line_exists( parent-compositions[ target = entity-name ] ).
          result = result && |<NavigationPropertyBinding Path="up_" Target="{ attr( parent-name ) }"/>|.
        ENDIF.
      ENDLOOP.
      result = result && |</{ element }>\n|.
    ENDLOOP.
    LOOP AT service-operations INTO operation WHERE entity IS INITIAL.
      result = result && COND string( WHEN operation-is_function = abap_true
                                      THEN |<FunctionImport Name="{ attr( operation-name ) }" Function="{ ns }.{ attr( operation-name ) }"/>\n|
                                      ELSE |<ActionImport Name="{ attr( operation-name ) }" Action="{ ns }.{ attr( operation-name ) }"/>\n| ).
    ENDLOOP.
    result = result && |</EntityContainer>\n|.

    " on the container: it holds for every entity set
    result = result && |<Annotations Target="{ ns }.EntityContainer"><Annotation Term="Aggregation.ApplySupported"><Record>|
          && |<PropertyValue Property="Transformations"><Collection>|
          && concat_lines_of( VALUE string_table( FOR name IN transformations( service ) ( |<String>{ name }</String>| ) ) )
          && |</Collection></PropertyValue>|
          && |<PropertyValue Property="Rollup" EnumMember="Aggregation.RollupType/SingleHierarchy"/>|
          && |</Record></Annotation>|
          && COND string( WHEN has_drafts( service ) = abap_true THEN `<Annotation Term="Common.AddressViaNavigationPath" Bool="true"/>` )
          && |</Annotations>|.

    LOOP AT service-entities INTO entity WHERE internal = abap_false.
      DATA(set) = |{ ns }.EntityContainer/{ attr( entity-name ) }|.
      without_controlled( EXPORTING service = service terms = own CHANGING entity = entity ).
      IF entity-etag IS NOT INITIAL.
        result = result && |<Annotations Target="{ set }"><Annotation Term="Core.OptimisticConcurrency"><Collection>|
              && |<PropertyPath>{ attr( entity-fields[ name = entity-etag ]-prop ) }</PropertyPath>|
              && |</Collection></Annotation></Annotations>|.
      ENDIF.
      IF entity-analytical = abap_true.
        result = result && |<Annotations Target="{ set }">{ aggregation_terms( service = service entity = entity ) }</Annotations>|.
      ENDIF.
      " one Annotations element per property: computed (set by ACAP or a handler), immutable, the text of a code
      LOOP AT entity-fields INTO DATA(field) WHERE of_draft = abap_false.
        DATA(terms) = ``.
        IF field-read_only = abap_true.
          terms = terms && |<Annotation Term="Core.Computed" Bool="true"/>|.
        ENDIF.
        IF line_exists( entity-immutable[ table_line = field-name ] ).
          terms = terms && |<Annotation Term="Core.Immutable" Bool="true"/>|.
        ENDIF.
        IF field-text IS NOT INITIAL.
          terms = terms && |<Annotation Term="Common.Text" Path="{ attr( field-text ) }"|
               && COND string( WHEN field-text_arrangement IS INITIAL THEN `/>`
                               ELSE |><Annotation Term="UI.TextArrangement" EnumMember="UI.TextArrangementType/{ field-text_arrangement }"/>|
                                 && |</Annotation>| ).
        ENDIF.
        IF line_exists( entity-streams[ media_type = field-name ] ).
          terms = terms && |<Annotation Term="Core.IsMediaType" Bool="true"/>|.
        ENDIF.
        IF field-values IS NOT INITIAL.
          terms = terms && |<Annotation Term="Validation.AllowedValues"><Collection>|.
          LOOP AT field-values INTO DATA(allowed).
            terms = terms && |<Record>|
                 && COND string( WHEN allowed-name IS NOT INITIAL
                                 THEN |<Annotation Term="Core.SymbolicName" String="{ attr( allowed-name ) }"/>| )
                 && |<PropertyValue Property="Value" |
                 && COND string( WHEN field-edm = `Edm.String` THEN `String` ELSE `Int` )
                 && |="{ attr( allowed-value ) }"/></Record>|.
          ENDLOOP.
          terms = terms && |</Collection></Annotation>|.
        ENDIF.
        terms = terms && field_terms( entity = entity field = field ).
        IF terms IS NOT INITIAL.
          result = result && |<Annotations Target="{ ns }.{ attr( entity-name ) }/{ attr( field-prop ) }">{ terms }</Annotations>|.
        ENDIF.
      ENDLOOP.
      LOOP AT entity-streams INTO field.
        terms = |<Annotation Term="Core.MediaType" Path="{ attr( entity-fields[ name = field-media_type ]-prop ) }"/>|.
        IF field-accept IS NOT INITIAL.
          terms = terms && |<Annotation Term="Core.AcceptableMediaTypes"><Collection>|
               && concat_lines_of( VALUE string_table( FOR media IN field-accept ( |<String>{ attr( media ) }</String>| ) ) )
               && |</Collection></Annotation>|.
        ENDIF.
        IF field-file_name IS NOT INITIAL.
          terms = terms && |<Annotation Term="Core.ContentDisposition"><Record>|
               && COND string( WHEN field-inline = abap_true THEN `<PropertyValue Property="Type" String="inline"/>` )
               && |<PropertyValue Property="Filename" Path="{ attr( entity-fields[ name = field-file_name ]-prop ) }"/>|
               && |</Record></Annotation>|.
        ENDIF.
        IF field-read_only = abap_true.
          terms = terms && |<Annotation Term="Core.Computed" Bool="true"/>|.
        ENDIF.
        terms = terms && field_terms( entity = entity field = field ).
        result = result && |<Annotations Target="{ ns }.{ attr( entity-name ) }/{ attr( field-prop ) }">{ terms }</Annotations>|.
      ENDLOOP.
      " on the entity type
      terms = COND string( WHEN entity-title IS NOT INITIAL
                           THEN |<Annotation Term="Common.Label" String="{ attr( entity-title ) }"/>| )
           && COND string( WHEN entity-description IS NOT INITIAL
                           THEN |<Annotation Term="Core.Description" String="{ attr( entity-description ) }"/>| )
           && side_effect_terms( entity-side_effects ).
      IF entity-hierarchy IS NOT INITIAL.
        terms = terms
             && |<Annotation Term="Aggregation.RecursiveHierarchy" Qualifier="{ attr( entity-hierarchy-qualifier ) }"><Record>|
             && |<PropertyValue Property="NodeProperty" PropertyPath="{ attr( entity-fields[ name = entity-hierarchy-node ]-prop ) }"/>|
             && |<PropertyValue Property="ParentNavigationProperty" NavigationPropertyPath="{ attr( entity-hierarchy-parent ) }"/>|
             && |</Record></Annotation>|
             && |<Annotation Term="Hierarchy.RecursiveHierarchy" Qualifier="{ attr( entity-hierarchy-qualifier ) }"><Record>|
             && concat_lines_of( VALUE string_table( FOR one IN tree_properties( entity )
                                                     ( |<PropertyValue Property="{ one }" Path="{ one }"/>| ) ) )
             && |</Record></Annotation>|.
      ENDIF.
      IF terms IS NOT INITIAL.
        result = result && |<Annotations Target="{ ns }.{ attr( entity-name ) }">{ terms }</Annotations>|.
      ENDIF.
    ENDLOOP.
    LOOP AT service-operations INTO operation WHERE side_effects IS NOT INITIAL.
      result = result && |<Annotations Target="{ ns }.{ attr( operation-name ) }({ ns }.{ attr( operation-entity ) })">|
            && side_effect_terms( operation-side_effects ) && |</Annotations>|.
    ENDLOOP.
    IF has_drafts( service ) = abap_true.
      result = result && draft_annotations( service ).
    ENDIF.
    " a target may occur more than once
    LOOP AT own INTO DATA(term) GROUP BY term-target INTO DATA(target).
      result = result && |<Annotations Target="{ attr( target ) }">|
            && concat_lines_of( VALUE string_table( FOR mine IN own WHERE ( target = target ) ( mine-xml ) ) ) && |</Annotations>|.
    ENDLOOP.
    result = result && |\n</Schema></edmx:DataServices></edmx:Edmx>|.
  ENDMETHOD.


  METHOD js.
    result = |"{ escape( val = value format = cl_abap_format=>e_json_string ) }"|.
  ENDMETHOD.


  METHOD json_property.
    result = |{ js( field-prop ) }:\{"$Type":{ js( field-edm ) }|.
    IF field-edm CP `Collection(*)`.
      result = |{ js( field-prop ) }:\{"$Collection":true,"$Type":{ js( match( val = field-edm pcre = `(?<=\().*(?=\))` ) ) }|.
    ENDIF.
    IF field-is_key = abap_true.
      result = result && `,"$Nullable":false`.
    ENDIF.
    CASE field-edm.
      WHEN `Edm.String` OR `Edm.Binary`.
        IF field-length > 0.
          result = result && |,"$MaxLength":{ field-length }|.
        ENDIF.
      WHEN `Edm.Decimal`.
        result = result && |,"$Precision":{ field-length }|
              && COND string( WHEN field-decimals >= 0 THEN |,"$Scale":{ field-decimals }| ELSE `,"$Scale":"variable"` ).
      WHEN `Edm.DateTimeOffset`.
        result = result && `,"$Precision":7`.
    ENDCASE.
    result = result && draft_default( field = field json = abap_true ) && `}`.
  ENDMETHOD.


  METHOD json_operation.
    DATA(ns) = service-name.
    result = |\{"$Kind":{ js( COND #( WHEN operation-is_function = abap_true THEN `Function` ELSE `Action` ) ) }|.
    DATA(params) = ``.
    IF operation-entity IS NOT INITIAL.
      result = result && `,"$IsBound":true`
            && COND string( WHEN operation-entity = operation-returns_entity AND operation-collection = abap_false
                                 AND has_drafts( service ) = abap_true THEN `,"$EntitySetPath":"in"` ).
      params = |\{"$Name":"in","$Type":{ js( |{ ns }.{ operation-entity }| ) }{ COND string( WHEN operation-collection = abap_true THEN `,"$Collection":true` ) }\}|.
    ENDIF.
    LOOP AT operation-params INTO DATA(param).
      params = params && COND string( WHEN params IS NOT INITIAL THEN `,` )
            && |\{"$Name":{ js( param-name ) },{ type_attributes( param = param ns = ns as_json = abap_true ) }\}|.
    ENDLOOP.
    IF params IS NOT INITIAL.
      result = result && |,"$Parameter":[{ params }]|.
    ENDIF.
    IF operation-returns IS NOT INITIAL.
      result = result && |,"$ReturnType":\{{ type_attributes( param = operation-result ns = ns as_json = abap_true ) }\}|.
    ENDIF.
    result = result && `}`.
  ENDMETHOD.


  METHOD metadata_json.
    DATA(ns) = service-name.
    DATA(core) = `https://oasis-tcs.github.io/odata-vocabularies/vocabularies/Org.OData.Core.V1.json`.
    DATA(capabilities) = `https://oasis-tcs.github.io/odata-vocabularies/vocabularies/Org.OData.Capabilities.V1.json`.
    DATA(common) = `https://sap.github.io/odata-vocabularies/vocabularies/Common.json`.
    DATA(aggregation) = `https://oasis-tcs.github.io/odata-vocabularies/vocabularies/Org.OData.Aggregation.V1.json`.
    DATA(validation) = `https://oasis-tcs.github.io/odata-vocabularies/vocabularies/Org.OData.Validation.V1.json`.
    DATA(own) = zcl_acap_vocabulary=>terms_of( service ).
    vocabularies( EXPORTING service = service terms = own
                  IMPORTING common = DATA(has_common) validation = DATA(has_validation) hierarchy = DATA(has_hierarchy)
                            measures = DATA(has_measures) more = DATA(more_vocabularies) ).
    result = |\{"$Version":"4.0","$Reference":\{|
          && |{ js( core ) }:\{"$Include":[\{"$Namespace":"Org.OData.Core.V1","$Alias":"Core"\}]\},|
          && |{ js( capabilities ) }:\{"$Include":[\{"$Namespace":"Org.OData.Capabilities.V1","$Alias":"Capabilities"\}]\},|
          && |{ js( aggregation ) }:\{"$Include":[\{"$Namespace":"Org.OData.Aggregation.V1","$Alias":"Aggregation"\}]\}|
          && COND string( WHEN has_common = abap_true
                          THEN |,{ js( common ) }:\{"$Include":[\{"$Namespace":"com.sap.vocabularies.Common.v1","$Alias":"Common"\}]\}| )
          && COND string( WHEN has_validation = abap_true
                          THEN |,{ js( validation ) }:\{"$Include":[\{"$Namespace":"Org.OData.Validation.V1","$Alias":"Validation"\}]\}| )
          && COND string( WHEN has_measures = abap_true
                          THEN `,"https://oasis-tcs.github.io/odata-vocabularies/vocabularies/Org.OData.Measures.V1.json":`
                            && `{"$Include":[{"$Namespace":"Org.OData.Measures.V1","$Alias":"Measures"}]}` )
          && COND string( WHEN has_hierarchy = abap_true
                          THEN `,"https://sap.github.io/odata-vocabularies/vocabularies/Hierarchy.json":`
                            && `{"$Include":[{"$Namespace":"com.sap.vocabularies.Hierarchy.v1","$Alias":"Hierarchy"}]}` )
          && concat_lines_of( VALUE string_table( FOR alias IN more_vocabularies
               ( |,"https://sap.github.io/odata-vocabularies/vocabularies/{ alias }.json":|
              && |\{"$Include":[\{"$Namespace":"com.sap.vocabularies.{ alias }.v1","$Alias":"{ alias }"\}]\}| ) ) )
          && |\},{ js( ns ) }:\{|.
    DATA(schema) = ``.
    DATA(annotations) = ``.

    LOOP AT service-entities INTO DATA(entity).
      DATA(members) = |"$Kind":"EntityType",{ COND #( WHEN entity-media_stream IS NOT INITIAL THEN `"$HasStream":true,` ) }"$Key":[{ concat_lines_of( table = VALUE string_table(
                         FOR k IN entity-keys ( js( entity-fields[ name = k ]-prop ) ) ) sep = `,` ) }]|.
      LOOP AT entity-fields INTO DATA(field).
        members = members && `,` && json_property( field ).
      ENDLOOP.
      LOOP AT entity-streams INTO field.
        members = members && `,` && json_property( field ).
      ENDLOOP.
      LOOP AT entity-compositions INTO DATA(composition).
        members = members && |,{ js( composition-name ) }:\{"$Kind":"NavigationProperty",|
               && COND string( WHEN composition-many = abap_true THEN `"$Collection":true,` )
               && |"$Type":{ js( |{ ns }.{ composition-target }| ) },"$Partner":"up_","$OnDelete":"Cascade"\}|.
      ENDLOOP.
      LOOP AT entity-associations INTO DATA(association) WHERE owned = abap_false.
        DATA(target) = service-entities[ name = association-target ].
        DATA(constraint) = ``.
        LOOP AT zcl_acap_draft_model=>links_of( association ) INTO DATA(link).
          IF association-of_draft = abap_true.
            EXIT.
          ENDIF.
          constraint = constraint && COND string( WHEN constraint IS NOT INITIAL THEN `,` )
                    && |{ js( entity-fields[ name = link-parent_field ]-prop ) }:{ js( target-fields[ name = link-child_field ]-prop ) }|.
        ENDLOOP.
        members = members && |,{ js( association-name ) }:\{"$Kind":"NavigationProperty","$Type":{ js( |{ ns }.{ association-target }| ) },|
               && COND string( WHEN target-internal = abap_true THEN `"$ContainsTarget":true}`
                               WHEN association-of_draft = abap_true THEN `"$Nullable":true}`
                               ELSE |"$ReferentialConstraint":\{{ constraint }\}\}| ).
      ENDLOOP.
      LOOP AT entity-to_many INTO DATA(many).
        members = members && |,{ js( many-name ) }:\{"$Kind":"NavigationProperty","$Collection":true,|
               && |"$Type":{ js( |{ ns }.{ many-target }| ) }\}|.
      ENDLOOP.
      LOOP AT service-entities INTO DATA(parent).
        LOOP AT parent-compositions INTO composition WHERE target = entity-name.
          DATA(up) = ``.
          LOOP AT zcl_acap_draft_model=>links_of( composition ) INTO link.
            up = up && COND string( WHEN up IS NOT INITIAL THEN `,` )
              && |{ js( entity-fields[ name = link-child_field ]-prop ) }:{ js( parent-fields[ name = link-parent_field ]-prop ) }|.
          ENDLOOP.
          members = members && |,"up_":\{"$Kind":"NavigationProperty","$Type":{ js( |{ ns }.{ parent-name }| ) },"$Nullable":false,|
                 && |"$Partner":{ js( composition-name ) },"$ReferentialConstraint":\{{ up }\}\}|.
        ENDLOOP.
      ENDLOOP.
      schema = schema && COND string( WHEN schema IS NOT INITIAL THEN `,` ) && |{ js( entity-name ) }:\{{ members }\}|.
    ENDLOOP.

    IF has_drafts( service ) = abap_true.
      schema = schema && |,{ js( |DRAFT_{ zcl_acap_draft_model=>admin }_DraftMessage| ) }:{ message_type( abap_true ) }|.
    ENDIF.

    LOOP AT service-types INTO DATA(type).
      schema = schema && |,{ js( type-name ) }:\{"$Kind":"ComplexType"|.
      LOOP AT type-fields INTO DATA(type_field).
        schema = schema && |,{ js( type_field-name ) }:\{{ type_attributes( param = type_field ns = service-name as_json = abap_true ) }\}|.
      ENDLOOP.
      schema = schema && `}`.
    ENDLOOP.

    " bound and unbound operations: a name holds its overloads, one per entity
    DATA named TYPE string_table.
    LOOP AT service-operations INTO DATA(operation).
      IF line_exists( named[ table_line = operation-name ] ).
        CONTINUE.
      ENDIF.
      APPEND operation-name TO named.
      DATA(overloads) = VALUE string_table( FOR overload IN service-operations WHERE ( name = operation-name )
                                            ( json_operation( service = service operation = overload ) ) ).
      schema = schema && |,{ js( operation-name ) }:[{ concat_lines_of( table = overloads sep = `,` ) }]|.
    ENDLOOP.

    DATA(container) = `"$Kind":"EntityContainer"`.
    LOOP AT service-entities INTO entity WHERE internal = abap_false.
      DATA(bindings) = ``.
      LOOP AT entity-compositions INTO composition.
        bindings = bindings && COND string( WHEN bindings IS NOT INITIAL THEN `,` ) && |{ js( composition-name ) }:{ js( composition-target ) }|.
      ENDLOOP.
      LOOP AT entity-associations INTO association WHERE owned = abap_false AND target <> zcl_acap_draft_model=>admin.
        bindings = bindings && COND string( WHEN bindings IS NOT INITIAL THEN `,` ) && |{ js( association-name ) }:{ js( association-target ) }|.
      ENDLOOP.
      LOOP AT entity-to_many INTO many.
        bindings = bindings && COND string( WHEN bindings IS NOT INITIAL THEN `,` ) && |{ js( many-name ) }:{ js( many-target ) }|.
      ENDLOOP.
      LOOP AT service-entities INTO parent.
        IF line_exists( parent-compositions[ target = entity-name ] ).
          bindings = bindings && COND string( WHEN bindings IS NOT INITIAL THEN `,` ) && |"up_":{ js( parent-name ) }|.
        ENDIF.
      ENDLOOP.
      container = container && |,{ js( entity-name ) }:\{{ COND string( WHEN entity-singleton = abap_false THEN `"$Collection":true,` ) }|
               && |"$Type":{ js( |{ ns }.{ entity-name }| ) }|
               && COND string( WHEN bindings IS NOT INITIAL THEN |,"$NavigationPropertyBinding":\{{ bindings }\}| ) && `}`.
    ENDLOOP.
    LOOP AT service-operations INTO operation WHERE entity IS INITIAL.
      container = container && |,{ js( operation-name ) }:\{{ COND string( WHEN operation-is_function = abap_true
                                                                          THEN |"$Function":| ELSE |"$Action":| ) }{ js( |{ ns }.{ operation-name }| ) }\}|.
    ENDLOOP.
    schema = schema && |,"EntityContainer":\{{ container }\}|.

    " annotations: what the XML document says
    annotations = |{ js( |{ ns }.EntityContainer| ) }:\{"@Aggregation.ApplySupported":\{"Transformations":[|
               && concat_lines_of( table = VALUE string_table( FOR name IN transformations( service ) ( js( name ) ) ) sep = `,` )
               && |],"Rollup":"SingleHierarchy"\}{ COND #( WHEN has_drafts( service ) = abap_true THEN `,"@Common.AddressViaNavigationPath":true` ) }|
               && taken( EXPORTING target = |{ ns }.EntityContainer| CHANGING terms = own ) && `}`.
    DATA(fetch) = `"@Common.SideEffects#alwaysFetchMessages":{"SourceEntities":[""],"TargetProperties":["DraftMessages"]}`.
    LOOP AT service-entities INTO entity WHERE internal = abap_false.
      DATA(set_terms) = ``.
      IF entity-draft-root = entity-name.
        set_terms = |"@Common.DraftRoot":\{"ActivationAction":{ js( |{ ns }.draftActivate| ) },"EditAction":{ js( |{ ns }.draftEdit| ) },|
                 && |"PreparationAction":{ js( |{ ns }.draftPrepare| ) }\},{ fetch }|.
      ELSEIF entity-draft-root IS NOT INITIAL.
        set_terms = |"@Common.DraftNode":\{"PreparationAction":{ js( |{ ns }.draftPrepare| ) }\},{ fetch }|.
      ENDIF.
      without_controlled( EXPORTING service = service terms = own CHANGING entity = entity ).
      IF entity-etag IS NOT INITIAL.
        set_terms = set_terms && COND string( WHEN set_terms IS NOT INITIAL THEN `,` )
                 && |"@Core.OptimisticConcurrency":[{ js( entity-fields[ name = entity-etag ]-prop ) }]|.
      ENDIF.
      IF entity-analytical = abap_true.
        set_terms = set_terms && COND string( WHEN set_terms IS NOT INITIAL THEN `,` )
                 && aggregation_terms( service = service entity = entity json = abap_true ).
      ENDIF.
      IF set_terms IS NOT INITIAL.
        set_terms = set_terms && taken( EXPORTING target = |{ ns }.EntityContainer/{ entity-name }| CHANGING terms = own ).
        annotations = annotations && COND string( WHEN annotations IS NOT INITIAL THEN `,` )
                   && |{ js( |{ ns }.EntityContainer/{ entity-name }| ) }:\{{ set_terms }\}|.
      ENDIF.
      LOOP AT entity-fields INTO field WHERE of_draft = abap_false.
        DATA(terms) = ``.
        IF field-read_only = abap_true.
          terms = `"@Core.Computed":true`.
        ENDIF.
        IF line_exists( entity-immutable[ table_line = field-name ] ).
          terms = terms && COND string( WHEN terms IS NOT INITIAL THEN `,` ) && `"@Core.Immutable":true`.
        ENDIF.
        IF field-text IS NOT INITIAL.
          terms = terms && COND string( WHEN terms IS NOT INITIAL THEN `,` ) && |"@Common.Text":\{"$Path":{ js( field-text ) }\}|
               && COND string( WHEN field-text_arrangement IS NOT INITIAL
                               THEN |,"@Common.Text@UI.TextArrangement":"{ field-text_arrangement }"| ).
        ENDIF.
        IF line_exists( entity-streams[ media_type = field-name ] ).
          terms = terms && COND string( WHEN terms IS NOT INITIAL THEN `,` ) && `"@Core.IsMediaType":true`.
        ENDIF.
        IF field-values IS NOT INITIAL.
          DATA(records) = ``.
          LOOP AT field-values INTO DATA(allowed).
            records = records && COND string( WHEN records IS NOT INITIAL THEN `,` ) && `{`
                   && COND string( WHEN allowed-name IS NOT INITIAL THEN |"@Core.SymbolicName":{ js( allowed-name ) },| )
                   && |"Value":{ COND string( WHEN field-edm = `Edm.String` THEN js( allowed-value ) ELSE allowed-value ) }\}|.
          ENDLOOP.
          terms = terms && COND string( WHEN terms IS NOT INITIAL THEN `,` ) && |"@Validation.AllowedValues":[{ records }]|.
        ENDIF.
        DATA(more) = json_field_terms( entity = entity field = field ).
        IF more IS NOT INITIAL.
          terms = terms && COND string( WHEN terms IS NOT INITIAL THEN `,` ) && more.
        ENDIF.
        IF terms IS NOT INITIAL.
          terms = terms && taken( EXPORTING target = |{ ns }.{ entity-name }/{ field-prop }| CHANGING terms = own ).
          annotations = annotations && COND string( WHEN annotations IS NOT INITIAL THEN `,` )
                     && |{ js( |{ ns }.{ entity-name }/{ field-prop }| ) }:\{{ terms }\}|.
        ENDIF.
      ENDLOOP.
      LOOP AT entity-streams INTO field.
        terms = |"@Core.MediaType":\{"$Path":{ js( entity-fields[ name = field-media_type ]-prop ) }\}|.
        IF field-accept IS NOT INITIAL.
          terms = terms && |,"@Core.AcceptableMediaTypes":[|
               && concat_lines_of( table = VALUE string_table( FOR media IN field-accept ( js( media ) ) ) sep = `,` ) && `]`.
        ENDIF.
        IF field-file_name IS NOT INITIAL.
          terms = terms && |,"@Core.ContentDisposition":\{{ COND string( WHEN field-inline = abap_true THEN `"Type":"inline",` ) }|
               && |"Filename":\{"$Path":{ js( entity-fields[ name = field-file_name ]-prop ) }\}\}|.
        ENDIF.
        IF field-read_only = abap_true.
          terms = terms && `,"@Core.Computed":true`.
        ENDIF.
        more = json_field_terms( entity = entity field = field ).
        IF more IS NOT INITIAL.
          terms = terms && `,` && more.
        ENDIF.
        terms = terms && taken( EXPORTING target = |{ ns }.{ entity-name }/{ field-prop }| CHANGING terms = own ).
        annotations = annotations && COND string( WHEN annotations IS NOT INITIAL THEN `,` )
                   && |{ js( |{ ns }.{ entity-name }/{ field-prop }| ) }:\{{ terms }\}|.
      ENDLOOP.
      DATA(type_terms) = json_side_effect_terms( entity-side_effects ).
      IF entity-draft-root IS NOT INITIAL.
        APPEND |{ fetch },"@Common.Messages":\{"$Path":"DraftMessages"\}| TO type_terms.
      ENDIF.
      IF entity-description IS NOT INITIAL.
        INSERT |"@Core.Description":{ js( entity-description ) }| INTO type_terms INDEX 1.
      ENDIF.
      IF entity-title IS NOT INITIAL.
        INSERT |"@Common.Label":{ js( entity-title ) }| INTO type_terms INDEX 1.
      ENDIF.
      IF entity-hierarchy IS NOT INITIAL.
        APPEND |"@Aggregation.RecursiveHierarchy#{ entity-hierarchy-qualifier }":|
            && |\{"NodeProperty":{ js( entity-fields[ name = entity-hierarchy-node ]-prop ) },|
            && |"ParentNavigationProperty":{ js( entity-hierarchy-parent ) }\}| TO type_terms.
        APPEND |"@Hierarchy.RecursiveHierarchy#{ entity-hierarchy-qualifier }":|
            && |\{{ concat_lines_of( table = VALUE string_table( FOR one IN tree_properties( entity )
                                                                 ( |{ js( one ) }:\{"$Path":{ js( one ) }\}| ) ) sep = `,` ) }\}| TO type_terms.
      ENDIF.
      IF type_terms IS NOT INITIAL.
        annotations = annotations && |,{ js( |{ ns }.{ entity-name }| ) }:\{{ concat_lines_of( table = type_terms sep = `,` ) }|
                   && taken( EXPORTING target = |{ ns }.{ entity-name }| CHANGING terms = own ) && `}`.
      ENDIF.
    ENDLOOP.
    LOOP AT service-operations INTO operation WHERE side_effects IS NOT INITIAL.
      annotations = annotations && |,{ js( |{ ns }.{ operation-name }({ ns }.{ operation-entity })| ) }:|
                 && |\{{ concat_lines_of( table = json_side_effect_terms( operation-side_effects ) sep = `,` ) }|
                 && taken( EXPORTING target = |{ ns }.{ operation-name }({ ns }.{ operation-entity })| CHANGING terms = own ) && `}`.
    ENDLOOP.
    IF has_drafts( service ) = abap_true.
      annotations = annotations && json_draft_annotations( service ).
    ENDIF.
    " what has no other annotation; a target occurs once
    WHILE own IS NOT INITIAL.
      DATA(left) = own[ 1 ]-target.
      DATA(rest) = taken( EXPORTING target = left CHANGING terms = own ).
      annotations = |{ annotations },{ js( left ) }:\{{ substring( val = rest off = 1 ) }\}|.
    ENDWHILE.
    IF annotations IS NOT INITIAL.
      schema = schema && |,"$Annotations":\{{ annotations }\}|.
    ENDIF.
    result = result && schema && `}}`.
  ENDMETHOD.


  METHOD service_document.
    result = `{"@odata.context":"$metadata","value":[`.
    LOOP AT service-entities INTO DATA(entity) WHERE internal = abap_false.
      DATA(name) = escape( val = entity-name format = cl_abap_format=>e_json_string ).
      result = result && COND string( WHEN sy-tabix > 1 THEN `,` )
            && |\{"name":"{ name }","kind":"{ COND string( WHEN entity-singleton = abap_true THEN `Singleton` ELSE `EntitySet` ) }",|
            && |"url":"{ name }"\}|.
    ENDLOOP.
    " functions without parameters are listed, as CAP does
    LOOP AT service-operations INTO DATA(operation) WHERE entity IS INITIAL AND is_function = abap_true AND params IS INITIAL.
      DATA(op_name) = escape( val = operation-name format = cl_abap_format=>e_json_string ).
      result = result && COND string( WHEN result <> `{"@odata.context":"$metadata","value":[` THEN `,` )
            && |\{"name":"{ op_name }","kind":"FunctionImport","url":"{ op_name }"\}|.
    ENDLOOP.
    result = result && `]}`.
  ENDMETHOD.

ENDCLASS.
