CLASS ltc_csdl DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS metadata_is_xml FOR TESTING RAISING cx_static_check.
    METHODS entity_types FOR TESTING RAISING cx_static_check.
    METHODS navigation FOR TESTING RAISING cx_static_check.
    METHODS annotations FOR TESTING RAISING cx_static_check.
    METHODS service_document FOR TESTING RAISING cx_static_check.
    METHODS escapes_names FOR TESTING.
    METHODS csdl_json FOR TESTING RAISING cx_static_check.
    METHODS user_interface_terms FOR TESTING RAISING cx_static_check.
    METHODS hierarchy FOR TESTING RAISING cx_static_check.
    METHODS analytical FOR TESTING RAISING cx_static_check.
    METHODS test_model
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_service
      RAISING   zcx_acap_declaration.
    METHODS contains
      IMPORTING text TYPE string
                part TYPE string.
ENDCLASS.


CLASS ltc_csdl IMPLEMENTATION.

  METHOD test_model.
    result = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service Orders` )
        ( `@Capabilities: { UpdateRestrictions.Updatable: false, DeleteRestrictions.Deletable: false }` )
        ( `entity Orders as projection on zr_acaptestorder` )
        ( `  key orderId` ) ( `  createdAt` )
        ( `  composition Items : Items[] on orderId = orderId` )
        ( `  total @readonly` )
        ( `entity Items as projection on zr_acaptestitem` )
        ( `  key orderId, itemNo` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
  ENDMETHOD.


  METHOD contains.
    cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = text sub = part ) >= 0 )
                                      msg = |Missing: { part }| ).
  ENDMETHOD.


  METHOD csdl_json.
    DATA(json) = zcl_acap_csdl=>metadata_json( test_model( ) ).
    " it is JSON: the parser reads all of it
    DATA(root) = zcl_axp_json_tree=>parse( json ).
    cl_abap_unit_assert=>assert_true( root->has( `Orders` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `4.0` act = root->get( `$Version` )->as_string( ) ).
    contains( text = json part = `"Orders":{"$Kind":"EntityType","$Key":["orderId"]` ).
    contains( text = json part = `"Items":{"$Kind":"NavigationProperty","$Collection":true,"$Type":"Orders.Items","$Partner":"up_","$OnDelete":"Cascade"}` ).
    contains( text = json part = `"EntityContainer":{"$Kind":"EntityContainer"` ).
    contains( text = json part = `"Orders.EntityContainer/Orders":{"@Capabilities.UpdateRestrictions":{"Updatable":false}` ).
    contains( text = json part = `"Orders.Orders/total":{"@Core.Computed":true}` ).
  ENDMETHOD.

  METHOD hierarchy.
    DATA(service) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` ) ( `@hierarchy` ) ( `entity O as projection on zr_acaptestorder` ) ( `key orderId` )
        ( `association Up : O on customer = orderId` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    DATA(xml) = zcl_acap_csdl=>metadata( service ).
    contains( text = xml part = `<edmx:Include Alias="Hierarchy" Namespace="com.sap.vocabularies.Hierarchy.v1"/>` ).
    contains( text = xml part = `<Annotation Term="Aggregation.RecursiveHierarchy" Qualifier="OHierarchy"><Record>`
      && `<PropertyValue Property="NodeProperty" PropertyPath="orderId"/><PropertyValue Property="ParentNavigationProperty" NavigationPropertyPath="Up"/>` ).
    contains( text = xml part = `<Annotation Term="Hierarchy.RecursiveHierarchy" Qualifier="OHierarchy"><Record>`
      && `<PropertyValue Property="LimitedDescendantCount" Path="LimitedDescendantCount"/>` ).
    contains( text = xml part = `<Property Name="LimitedRank" Type="Edm.Int64"/>` ).
    contains( text = xml part = `<PropertyValue Property="NonSortableProperties"><Collection><PropertyPath>LimitedDescendantCount</PropertyPath>` ).
    contains( text = xml part = `<String>traverse</String>` ).
    DATA(json) = zcl_acap_csdl=>metadata_json( service ).
    zcl_axp_json_tree=>parse( json ).
    contains( text = json part = `"@Aggregation.RecursiveHierarchy#OHierarchy":{"NodeProperty":"orderId","ParentNavigationProperty":"Up"}` ).
    contains( text = json part = `"@Hierarchy.RecursiveHierarchy#OHierarchy":{"LimitedDescendantCount":{"$Path":"LimitedDescendantCount"}` ).
    " a service without a tree says nothing of it
    cl_abap_unit_assert=>assert_false( xsdbool( zcl_acap_csdl=>metadata( test_model( ) ) CS `ierarchy.v1` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( zcl_acap_csdl=>metadata( test_model( ) ) CS `<String>traverse` ) ).
  ENDMETHOD.


  METHOD analytical.
    DATA(service) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` ) ( `@Aggregation.ApplySupported` ) ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` )
        ( `price @Aggregation.default: #SUM @Measures.ISOCurrency: product` ) ( `quantity @Aggregation.default: #AVG` )
        ( `virtual load : Integer` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    DATA(xml) = zcl_acap_csdl=>metadata( service ).
    contains( text = xml part = `<edmx:Include Alias="Measures" Namespace="Org.OData.Measures.V1"/>` ).
    contains( text = xml part = `<Annotations Target="S.EntityContainer/Items"><Annotation Term="Aggregation.ApplySupported"><Record>` ).
    " the measures and the virtual property cannot be grouped, the currency can
    contains( text = xml part = `<PropertyValue Property="GroupableProperties"><Collection><PropertyPath>orderId</PropertyPath>`
      && `<PropertyPath>itemNo</PropertyPath><PropertyPath>product</PropertyPath></Collection></PropertyValue>` ).
    contains( text = xml part = `<PropertyValue Property="Property" PropertyPath="price"/><PropertyValue Property="RecommendedAggregationMethod" String="sum"/>` ).
    contains( text = xml part = `<Annotation Term="Aggregation.CustomAggregate" Qualifier="product" String="Edm.String"/>` ).
    contains( text = xml part = `<Annotation Term="Aggregation.CustomAggregate" Qualifier="quantity" String="Edm.Double"/>` ).
    contains( text = xml part = `<Annotations Target="S.Items/price"><Annotation Term="Measures.ISOCurrency" Path="product"/></Annotations>` ).
    DATA(json) = zcl_acap_csdl=>metadata_json( service ).
    zcl_axp_json_tree=>parse( json ).
    contains( text = json part = `"GroupableProperties":["orderId","itemNo","product"],"AggregatableProperties":[{"Property":"quantity",` ).
    contains( text = json part = `"@Aggregation.CustomAggregate#price":"Edm.Decimal"` ).
    contains( text = json part = `"S.Items/price":{"@Measures.ISOCurrency":{"$Path":"product"}}` ).
    " nothing of it without the annotations
    cl_abap_unit_assert=>assert_false( xsdbool( zcl_acap_csdl=>metadata( test_model( ) ) CS `GroupableProperties` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( zcl_acap_csdl=>metadata( test_model( ) ) CS `Measures.V1` ) ).
  ENDMETHOD.


  METHOD metadata_is_xml.
    DATA(xml) = zcl_acap_csdl=>metadata( test_model( ) ).
    DATA(reader) = cl_sxml_string_reader=>create( cl_abap_conv_codepage=>create_out( )->convert( xml ) ).
    DATA(nodes) = 0.
    DO.
      reader->next_node( ).
      IF reader->node_type = if_sxml_node=>co_nt_final.
        EXIT.
      ENDIF.
      nodes = nodes + 1.
    ENDDO.
    cl_abap_unit_assert=>assert_true( act = xsdbool( nodes > 50 ) msg = |Only { nodes } nodes| ).
    contains( text = xml part = `<edmx:Edmx Version="4.0"` ).
    contains( text = xml part = `<Schema Namespace="Orders"` ).
  ENDMETHOD.


  METHOD entity_types.
    DATA(xml) = zcl_acap_csdl=>metadata( test_model( ) ).
    contains( text = xml part = `<EntityType Name="Orders"><Key><PropertyRef Name="orderId"/></Key>` ).
    contains( text = xml part = `<EntityType Name="Items"><Key><PropertyRef Name="orderId"/><PropertyRef Name="itemNo"/></Key>` ).
    contains( text = xml part = `<Property Name="orderId" Type="Edm.String" Nullable="false" MaxLength="10"/>` ).
    contains( text = xml part = `<Property Name="total" Type="Edm.Decimal" Precision="15" Scale="2"/>` ).
    contains( text = xml part = `<Property Name="createdAt" Type="Edm.DateTimeOffset" Precision="7"/>` ).
    contains( text = xml part = `<Property Name="itemNo" Type="Edm.String" Nullable="false" MaxLength="4"/>` ).
    contains( text = xml part = `<Property Name="quantity" Type="Edm.Int32"/>` ).
  ENDMETHOD.


  METHOD navigation.
    DATA(xml) = zcl_acap_csdl=>metadata( test_model( ) ).
    contains( text = xml part = `<NavigationProperty Name="Items" Type="Collection(Orders.Items)" Partner="up_"><OnDelete Action="Cascade"/></NavigationProperty>` ).
    contains( text = xml part = `<NavigationProperty Name="up_" Type="Orders.Orders" Nullable="false" Partner="Items">` ).
    contains( text = xml part = `<ReferentialConstraint Property="orderId" ReferencedProperty="orderId"/>` ).
    contains( text = xml part = `<EntitySet Name="Orders" EntityType="Orders.Orders"><NavigationPropertyBinding Path="Items" Target="Items"/></EntitySet>` ).
    contains( text = xml part = `<EntitySet Name="Items" EntityType="Orders.Items"><NavigationPropertyBinding Path="up_" Target="Orders"/></EntitySet>` ).
  ENDMETHOD.


  METHOD annotations.
    DATA(xml) = zcl_acap_csdl=>metadata( test_model( ) ).
    " Orders is insertable but not updatable or deletable; Items can do all three
    contains( text = xml part = `<Annotations Target="Orders.EntityContainer/Orders"><Annotation Term="Capabilities.UpdateRestrictions">` ).
    contains( text = xml part = `<PropertyValue Property="Deletable" Bool="false"/>` ).
    " without @cds.search every text is searched
    cl_abap_unit_assert=>assert_false( act = xsdbool( find( val = xml sub = `Property="Searchable"` ) >= 0 ) ).
    cl_abap_unit_assert=>assert_false( act = xsdbool( find( val = xml sub = `Property="Insertable"` ) >= 0 ) ).
    contains( text = xml part = `<Annotations Target="Orders.Orders/total"><Annotation Term="Core.Computed" Bool="true"/></Annotations>` ).
  ENDMETHOD.


  METHOD user_interface_terms.
    DATA(service) = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( `@title: 'Order' @description: 'A "big" one'` )
        ( `@cds.search: { customer }` ) ( `@cds.odata.valuelist` )
        ( `@Common.SideEffects #sum: { SourceProperties: [customer], SourceEntities: [Items], TargetProperties: [total, 'Items/price'] }` )
        ( `entity Orders as projection on zr_acaptestorder` ) ( `  key orderId` )
        ( `  customer @title: 'Customer' @mandatory @assert.format: '[A-Z]+'` )
        ( `  total @assert.range: [(0), 10.5]` )
        ( `  virtual load : Integer @title: 'Load'` )
        ( `  composition Items : Items[] on orderId = orderId` )
        ( `entity Items as projection on zr_acaptestitem` ) ( `  key orderId, itemNo` )
        ( `  product @Common.ValueListWithFixedValues @Common.ValueList: { CollectionPath: 'Orders', Parameters: [` )
        ( `            { $Type: 'Common.ValueListParameterOut', LocalDataProperty: product, ValueListProperty: 'customer' }] }` )
        ( `  association Order : Orders on orderId = orderId` )
        ( `@Common.SideEffects: { TargetProperties: ['in/total'], TargetEntities: [Items] }` )
        ( `action Close on Orders ()` ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    DATA(xml) = zcl_acap_csdl=>metadata( service ).
    contains( text = xml part = `Alias="Common"` ).
    contains( text = xml part = `Alias="Validation"` ).
    contains( text = xml part = `<Annotations Target="S.Orders"><Annotation Term="Common.Label" String="Order"/>`
                             && `<Annotation Term="Core.Description" String="A &quot;big&quot; one"/>`
                             && `<Annotation Term="Common.SideEffects" Qualifier="sum"><Record Type="Common.SideEffectsType">`
                             && `<PropertyValue Property="SourceProperties"><Collection><PropertyPath>customer</PropertyPath></Collection></PropertyValue>`
                             && `<PropertyValue Property="SourceEntities"><Collection><NavigationPropertyPath>Items</NavigationPropertyPath></Collection></PropertyValue>`
                             && `<PropertyValue Property="TargetProperties"><Collection><String>total</String><String>Items/price</String></Collection></PropertyValue>` ).
    contains( text = xml part = `<Annotations Target="S.Orders/customer"><Annotation Term="Common.Label" String="Customer"/>`
                             && `<Annotation Term="Common.FieldControl" EnumMember="Common.FieldControlType/Mandatory"/>`
                             && `<Annotation Term="Validation.Pattern" String="[A-Z]+"/></Annotations>` ).
    contains( text = xml part = `<Annotation Term="Validation.Minimum" Decimal="0"><Annotation Term="Validation.Exclusive" Bool="true"/></Annotation>`
                             && `<Annotation Term="Validation.Maximum" Decimal="10.5"/>` ).
    contains( text = xml part = `Target="S.Orders/load"><Annotation Term="Core.Computed" Bool="true"/><Annotation Term="Common.Label" String="Load"/>` ).
    " from the association: the link and what the target is searched by
    contains( text = xml part = `<Annotations Target="S.Items/orderId"><Annotation Term="Common.ValueList"><Record Type="Common.ValueListType">`
                             && `<PropertyValue Property="CollectionPath" String="Orders"/><PropertyValue Property="Label" String="Order"/>`
                             && `<PropertyValue Property="Parameters"><Collection><Record Type="Common.ValueListParameterInOut">`
                             && `<PropertyValue Property="LocalDataProperty" PropertyPath="orderId"/><PropertyValue Property="ValueListProperty" String="orderId"/></Record>`
                             && `<Record Type="Common.ValueListParameterDisplayOnly"><PropertyValue Property="ValueListProperty" String="customer"/></Record>` ).
    contains( text = xml part = `<Record Type="Common.ValueListParameterOut">` ).
    contains( text = xml part = `<Annotation Term="Common.ValueListWithFixedValues" Bool="true"/>` ).
    contains( text = xml part = `<Annotations Target="S.Close(S.Orders)"><Annotation Term="Common.SideEffects"><Record Type="Common.SideEffectsType">`
                             && `<PropertyValue Property="TargetProperties"><Collection><String>in/total</String></Collection></PropertyValue>`
                             && `<PropertyValue Property="TargetEntities"><Collection><NavigationPropertyPath>in/Items</NavigationPropertyPath></Collection></PropertyValue>` ).
    DATA(json) = zcl_acap_csdl=>metadata_json( service ).
    zcl_axp_json_tree=>parse( json ).
    contains( text = json part = `"S.Orders":{"@Common.Label":"Order","@Core.Description":"A \"big\" one","@Common.SideEffects#sum":{"SourceProperties":["customer"]` ).
    contains( text = json part = `"@Validation.Minimum":0,"@Validation.Minimum@Validation.Exclusive":true,"@Validation.Maximum":10.5` ).
    contains( text = json part = `"S.Items/orderId":{"@Common.ValueList":{"CollectionPath":"Orders","Label":"Order","Parameters":[{"@type":` ).
    contains( text = json part = `"S.Close(S.Orders)":{"@Common.SideEffects":{"TargetProperties":["in/total"],"TargetEntities":["in/Items"]}}` ).
  ENDMETHOD.


  METHOD service_document.
    cl_abap_unit_assert=>assert_equals(
      exp = `{"@odata.context":"$metadata","value":[`
         && `{"name":"Orders","kind":"EntitySet","url":"Orders"},`
         && `{"name":"Items","kind":"EntitySet","url":"Items"}]}`
      act = zcl_acap_csdl=>service_document( test_model( ) ) ).
  ENDMETHOD.


  METHOD escapes_names.
    DATA(model) = VALUE zif_acap_model=>ty_service( name = `A"B` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = zcl_acap_csdl=>metadata( model ) sub = `Namespace="A&quot;B"` ) >= 0 ) ).
  ENDMETHOD.

ENDCLASS.
