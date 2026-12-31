CLASS ltc_draft_model DEFINITION FINAL FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS tree FOR TESTING RAISING cx_static_check.
    METHODS outside_and_paths FOR TESTING RAISING cx_static_check.
    METHODS metadata FOR TESTING RAISING cx_static_check.
    METHODS without_drafts FOR TESTING RAISING cx_static_check.
    METHODS writes FOR TESTING RAISING cx_static_check.
    METHODS wrong_declarations FOR TESTING.
    CLASS-METHODS build
      IMPORTING lines         TYPE string_table
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_service
      RAISING   zcx_acap_declaration.
    CLASS-METHODS orders
      RETURNING VALUE(result) TYPE string_table.
    METHODS refuses
      IMPORTING lines TYPE string_table
                text  TYPE string.
ENDCLASS.

CLASS ltc_draft_model IMPLEMENTATION.

  METHOD build.
    result = zcl_acap_model=>build( declaration = zcl_acap_parser=>parse( lines ) reader = NEW zcl_acap_meta_rtti( ) ).
  ENDMETHOD.

  METHOD orders.
    result = VALUE #( ( `service S` )
                      ( `@odata.draft.enabled` )
                      ( `@odata.draft.table: zacap_tst_ord_d` )
                      ( `entity Orders as projection on zr_acaptestorder { *, Detail.carrier }` )
                      ( `  key orderId` )
                      ( `  customer @mandatory` )
                      ( `  changedAt @cds.on.insert: $now @cds.on.update: $now @odata.etag` )
                      ( `  composition Items : Items[] on orderId = orderId` )
                      ( `  composition Detail : Details on orderId = orderId` )
                      ( `@odata.draft.table: zacap_tst_item_d` )
                      ( `entity Items as projection on zr_acaptestitem` )
                      ( `  key orderId, itemNo` )
                      ( `  association ToOrder : Orders on orderId = orderId` )
                      ( `@odata.draft.table: zacap_tst_detl_d` )
                      ( `entity Details as projection on zr_acaptestdetail` )
                      ( `  key orderId` )
                      ( `entity Notes as projection on zr_acaptestnote` )
                      ( `  key orderId, itemNo, noteNo` )
                      ( `  association ToOrder : Orders on orderId = orderId` ) ).
  ENDMETHOD.

  METHOD tree.
    DATA(model) = build( orders( ) ).
    DATA(root) = model-entities[ name = `Orders` ].
    cl_abap_unit_assert=>assert_equals( act = root-keys exp = VALUE string_table( ( `orderid` ) ( `isactiveentity` ) ) ).
    cl_abap_unit_assert=>assert_equals( act = model-entities[ name = `Items` ]-draft-root exp = `Orders` ).
    cl_abap_unit_assert=>assert_initial( model-entities[ name = `Notes` ]-draft-root ).
    DATA(items) = root-compositions[ name = `Items` ].
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( items-links[ parent_field = `isactiveentity` ] ) ) ).
    cl_abap_unit_assert=>assert_equals( act = lines( zcl_acap_draft_model=>links_of( items ) ) exp = 1 ).
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( root-associations[ name = `SiblingEntity` ] ) ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( model-operations[ name = `draftActivate` entity = `Orders` ] ) ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( line_exists( model-operations[ name = `draftActivate` entity = `Items` ] ) ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( model-operations[ name = `draftPrepare` entity = `Items` ] ) ) ).
  ENDMETHOD.

  METHOD outside_and_paths.
    DATA(model) = build( orders( ) ).
    " from outside the tree a link leads to active entities only, and is shown as declared
    DATA(to_order) = model-entities[ name = `Notes` ]-associations[ name = `ToOrder` ].
    cl_abap_unit_assert=>assert_equals( act = to_order-links[ 1 ]-child_field exp = `zk_orderid` ).
    cl_abap_unit_assert=>assert_equals( act = zcl_acap_draft_model=>links_of( to_order )
                                        exp = VALUE zif_acap_model=>ty_links( ( parent_field = `orderid` child_field = `orderid` ) ) ).
    " a field of the one child: a draft shows the draft of the child
    DATA(root) = model-entities[ name = `Orders` ].
    cl_abap_unit_assert=>assert_char_cp( act = root-view-joins[ 1 ]-sql exp = `*ZACAP_TST_DETL_D*` ).
  ENDMETHOD.

  METHOD metadata.
    DATA(xml) = zcl_acap_csdl=>metadata( build( orders( ) ) ).
    LOOP AT VALUE string_table(
        ( `<PropertyRef Name="orderId"/><PropertyRef Name="IsActiveEntity"/>` )
        ( `<Property Name="IsActiveEntity" Type="Edm.Boolean" Nullable="false" DefaultValue="true"/>` )
        ( `<NavigationProperty Name="SiblingEntity" Type="S.Orders"></NavigationProperty>` )
        ( `<NavigationProperty Name="DraftAdministrativeData" Type="S.DraftAdministrativeData" ContainsTarget="true">` )
        ( `<Property Name="DraftMessages" Type="Collection(S.DRAFT_DraftAdministrativeData_DraftMessage)" Nullable="true"/>` )
        ( `<PropertyValue Property="EditAction" String="S.draftEdit"/>` )
        ( `Term="Common.DraftNode"` ) ( `<Annotation Term="Common.Messages" Path="DraftMessages"/>` )
        ( `EntitySetPath="in"` ) ) INTO DATA(part).
      cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = xml sub = part ) >= 0 ) msg = part ).
    ENDLOOP.
    LOOP AT VALUE string_table( ( `EntitySet Name="DraftAdministrativeData"` ) ( `draftuuid` ) ( `zsibling` ) ( `zk_` )
                                ( `Property="IsActiveEntity" ReferencedProperty` ) ) INTO part.
      cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = xml sub = part ) < 0 ) msg = part ).
    ENDLOOP.
    DATA(json) = zcl_axp_json_tree=>parse( zcl_acap_csdl=>metadata_json( build( orders( ) ) ) ).
    DATA(schema) = json->get( `S` ).
    cl_abap_unit_assert=>assert_equals( act = schema->get( `draftPrepare` )->size( ) exp = 3 ).
    cl_abap_unit_assert=>assert_true( schema->get( `$Annotations` )->get( `S.EntityContainer/Orders` )->has( `@Common.DraftRoot` ) ).
    cl_abap_unit_assert=>assert_false( schema->get( `EntityContainer` )->has( `DraftAdministrativeData` ) ).
  ENDMETHOD.

  METHOD without_drafts.
    DATA(lines) = orders( ).
    " a comment in its place, so that the line numbers stay
    LOOP AT lines ASSIGNING FIELD-SYMBOL(<line>) WHERE table_line CP `@odata.draft*`.
      <line> = `//`.
    ENDLOOP.
    DATA(plain) = build( lines ).
    " the model for writes of active entities is the one without drafts
    DATA(active) = zcl_acap_draft_model=>active( build( orders( ) ) ).
    cl_abap_unit_assert=>assert_equals( act = active-entities exp = plain-entities ).
    cl_abap_unit_assert=>assert_equals( act = zcl_acap_draft_model=>active( plain ) exp = plain ).
  ENDMETHOD.

  METHOD writes.
    DATA(model) = build( orders( ) ).
    DATA(drafts) = zcl_acap_draft_model=>drafts( model ).
    DATA(root) = drafts-entities[ name = `Orders.drafts` ].
    cl_abap_unit_assert=>assert_equals( act = root-source exp = `zacap_tst_ord_d` ).
    cl_abap_unit_assert=>assert_equals( act = root-draft-source exp = `zr_acaptestorder` ).
    cl_abap_unit_assert=>assert_initial( root-required ).
    cl_abap_unit_assert=>assert_equals( act = root-compositions[ name = `Items` ]-target exp = `Items.drafts` ).
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( root-compositions[ name = `Items` ]-links[ child_field = `draftuuid` ] ) ) ).
    DATA(final) = zcl_acap_draft_model=>activation( model ).
    cl_abap_unit_assert=>assert_true( final-entities[ name = `Orders` ]-fields[ name = `changedat` ]-read_only ).
  ENDMETHOD.

  METHOD refuses.
    TRY.
        build( lines ).
        cl_abap_unit_assert=>fail( |not refused: { text }| ).
      CATCH zcx_acap_declaration INTO DATA(error).
        cl_abap_unit_assert=>assert_char_cp( act = error->message exp = |*{ text }*| ).
    ENDTRY.
  ENDMETHOD.

  METHOD wrong_declarations.
    DATA(lines) = orders( ).
    DELETE lines WHERE table_line CP `@odata.draft.table: zacap_tst_item_d`.
    refuses( lines = lines text = `entity Items: drafts need a table` ).
    lines = orders( ).
    DELETE lines WHERE table_line CP `@odata.draft.enabled`.
    refuses( lines = lines text = `@odata.draft.table needs @odata.draft.enabled` ).
    lines = orders( ).
    REPLACE ALL OCCURRENCES OF `zacap_tst_item_d` IN TABLE lines WITH `zacap_tst_ord_d`.
    refuses( lines = lines text = `has no column` ).
    lines = orders( ).
    INSERT `@odata.draft.enabled` INTO lines INDEX 11.
    refuses( lines = lines text = `only the root of a composition tree` ).
    lines = orders( ).
    INSERT `@upsert` INTO lines INDEX 2.
    refuses( lines = lines text = `has @upsert` ).
  ENDMETHOD.

ENDCLASS.
