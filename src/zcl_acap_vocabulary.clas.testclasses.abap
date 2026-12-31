CLASS ltc_vocabulary DEFINITION FINAL FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS lists_and_headers FOR TESTING RAISING cx_static_check.
    METHODS charts_and_variants FOR TESTING RAISING cx_static_check.
    METHODS other_terms FOR TESTING RAISING cx_static_check.
    METHODS expressions FOR TESTING RAISING cx_static_check.
    METHODS on_properties FOR TESTING RAISING cx_static_check.
    METHODS on_operations FOR TESTING RAISING cx_static_check.
    METHODS more_vocabularies FOR TESTING RAISING cx_static_check.
    METHODS nested_and_flat FOR TESTING RAISING cx_static_check.
    METHODS metadata_documents FOR TESTING RAISING cx_static_check.
    METHODS refused FOR TESTING RAISING cx_static_check.

    DATA terms TYPE zcl_acap_vocabulary=>ty_terms.
    "! above: the annotations of the entity Orders; fields: lines below it
    METHODS declare
      IMPORTING above         TYPE string_table OPTIONAL
                fields        TYPE string_table OPTIONAL
                operations    TYPE string_table OPTIONAL
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_service
      RAISING   zcx_acap_declaration.
    METHODS xml
      IMPORTING part   TYPE string
                target TYPE string DEFAULT `S.Orders`.
    METHODS json
      IMPORTING part   TYPE string
                target TYPE string DEFAULT `S.Orders`.
    METHODS wrong
      IMPORTING above TYPE string OPTIONAL
                field TYPE string OPTIONAL
                says  TYPE string.
ENDCLASS.

CLASS ltc_vocabulary IMPLEMENTATION.

  METHOD declare.
    result = zcl_acap_model=>build(
      declaration = zcl_acap_parser=>parse( VALUE #(
        ( `service S` )
        ( LINES OF above )
        ( `entity Orders as projection on zr_acaptestorder` ) ( `key orderId` ) ( `createdAt` )
        ( `composition Items : Items[] on orderId = orderId` )
        ( LINES OF fields )
        ( `entity Items as projection on zr_acaptestitem` ) ( `key orderId, itemNo` )
        ( `association Order : Orders on orderId = orderId` )
        ( LINES OF operations ) ) )
      reader      = zcl_acap_meta_fake=>test_tables( ) ).
    terms = zcl_acap_vocabulary=>terms_of( result ).
  ENDMETHOD.


  METHOD xml.
    DATA(all) = concat_lines_of( VALUE string_table( FOR term IN terms WHERE ( target = target ) ( term-xml ) ) ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = all sub = part ) >= 0 ) msg = |Missing: { part } in { all }| ).
  ENDMETHOD.


  METHOD json.
    DATA(all) = concat_lines_of( table = VALUE string_table( FOR term IN terms WHERE ( target = target ) ( term-json ) ) sep = `,` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( find( val = all sub = part ) >= 0 ) msg = |Missing: { part } in { all }| ).
  ENDMETHOD.


  METHOD lists_and_headers.
    declare( above = VALUE #(
      ( `@(UI: { LineItem: [ {Value: customer, ![@UI.Importance]: #High},` )
      ( `    {Value: Items.product, Label: 'It''s "S" & <b>', Criticality: total, CriticalityRepresentation: #WithoutIcon},` )
      ( `    {$Type: 'UI.DataFieldForAction', Action: 'S.Approve', Label: 'Approve', Inline: true},` )
      ( `    {$Type: 'UI.DataFieldForAnnotation', Target: '@UI.DataPoint#p'} ],` )
      ( `  HeaderInfo: {TypeName: 'Order', TypeNamePlural: 'Orders', Title: {Value: customer}, Description: {$Type: 'UI.DataField', Value: 'const'}},` )
      ( `  Facets: [ {$Type: 'UI.CollectionFacet', ID: 'c', Facets: [{$Type: 'UI.ReferenceFacet', Target: 'Items/@UI.LineItem'}]} ],` )
      ( `  FieldGroup #Main: {Data: [{Value: total}], Label: 'x'}, SelectionFields: [customer, Items.product, 'total'], Identification: [{Value: customer}],` )
      ( `  HeaderFacets: null, QuickViewFacets: [] })` ) )
      operations = VALUE #( ( `action Approve on Orders ()` ) ) ).
    xml( `<Annotation Term="UI.LineItem"><Collection><Record Type="UI.DataField"><PropertyValue Property="Value" Path="customer"/>`
      && `<Annotation Term="UI.Importance" EnumMember="UI.ImportanceType/High"/></Record>` ).
    xml( `<PropertyValue Property="Value" Path="Items/product"/><PropertyValue Property="Label" String="It&apos;s &quot;S&quot; &amp; &lt;b>"/>`
      && `<PropertyValue Property="Criticality" Path="total"/>`
      && `<PropertyValue Property="CriticalityRepresentation" EnumMember="UI.CriticalityRepresentationType/WithoutIcon"/>` ).
    xml( `<Record Type="UI.DataFieldForAction"><PropertyValue Property="Action" String="S.Approve"/><PropertyValue Property="Label" String="Approve"/>`
      && `<PropertyValue Property="Inline" Bool="true"/></Record>` ).
    xml( `<Record Type="UI.DataFieldForAnnotation"><PropertyValue Property="Target" AnnotationPath="@UI.DataPoint#p"/></Record>` ).
    xml( `<PropertyValue Property="TypeNamePlural" String="Orders"/><PropertyValue Property="Title"><Record Type="UI.DataField">`
      && `<PropertyValue Property="Value" Path="customer"/></Record></PropertyValue>` ).
    xml( `<Record Type="UI.CollectionFacet"><PropertyValue Property="ID" String="c"/><PropertyValue Property="Facets"><Collection>`
      && `<Record Type="UI.ReferenceFacet"><PropertyValue Property="Target" AnnotationPath="Items/@UI.LineItem"/></Record></Collection></PropertyValue></Record>` ).
    xml( `<Annotation Term="UI.FieldGroup" Qualifier="Main"><Record Type="UI.FieldGroupType"><PropertyValue Property="Data"><Collection>` ).
    xml( `<Annotation Term="UI.SelectionFields"><Collection><PropertyPath>customer</PropertyPath><PropertyPath>Items/product</PropertyPath>`
      && `<PropertyPath>total</PropertyPath></Collection></Annotation>` ).
    xml( `<Annotation Term="UI.QuickViewFacets"><Collection/></Annotation>` ).
    " null takes an annotation away
    cl_abap_unit_assert=>assert_false( xsdbool( line_exists( terms[ term = `UI.HeaderFacets` ] ) ) ).
    json( `#com.sap.vocabularies.UI.v1.DataField","Value":{"$Path":"customer"},"@UI.Importance":"High"},{"@type":` ).
    json( `"Value":{"$Path":"Items/product"},"Label":"It's \"S\" & <b>",` ).
    json( `"@UI.SelectionFields":["customer","Items/product","total"]` ).
    json( `"Value":{"$Path":"total"}}],"Label":"x"}` ).
    json( `{"@type":"https://sap.github.io/odata-vocabularies/vocabularies/UI.json#com.sap.vocabularies.UI.v1.DataFieldForAnnotation","Target":"@UI.DataPoint#p"}` ).
  ENDMETHOD.


  METHOD charts_and_variants.
    declare( above = VALUE #(
      ( `@Analytics.AggregatedProperty #sum: {Name: 'sumTotal', AggregationMethod: 'sum', AggregatableProperty: total, ![@Common.Label]: 'Sum'}` )
      ( `@UI.Chart: {ChartType: #Column, Dimensions: [customer], DynamicMeasures: ['@Analytics.AggregatedProperty#sum'],` )
      ( `  MeasureAttributes: [{DynamicMeasure: '@Analytics.AggregatedProperty#sum', Role: #Axis1}], DimensionAttributes: [{Dimension: customer, Role: #Category}]}` )
      ( `@UI.PresentationVariant: {SortOrder: [{Property: customer, Descending: true}], Visualizations: ['@UI.Chart'], GroupBy: [customer],` )
      ( `  Total: [total], RequestAtLeast: [], MaxItems: 5}` )
      ( `@UI.SelectionVariant #v: {Text: 'V', SelectOptions: [{PropertyName: customer, Ranges: [{Sign: #I, Option: #EQ, Low: 1}, {Sign: #I, Option: #BT, Low: 'a', High: 'b'}]}]}` )
      ( `@UI.SelectionPresentationVariant #sp: {Text: 'x', SelectionVariant: {SelectOptions: []}, PresentationVariant: {Visualizations: ['@UI.Chart']}}` )
      ( `@UI.DataPoint #p: {Value: total, MinimumValue: 0, MaximumValue: 100.5, TargetValue: 100, Visualization: #Progress, Criticality: #Positive,` )
      ( `  ReferencePeriod: {Start: '2020-01-01T00:00:00Z'}, CriticalityCalculation: {ImprovementDirection: #Target}, ValueFormat: {NumberOfFractionalDigits: 1}}` )
      ( `@UI.KPI #k: {ID: 'k', DataPoint: {Value: total}}` ) ) ).
    xml( `<Annotation Term="Analytics.AggregatedProperty" Qualifier="sum"><Record Type="Analytics.AggregatedPropertyType">`
      && `<PropertyValue Property="Name" String="sumTotal"/><PropertyValue Property="AggregationMethod" String="sum"/>`
      && `<PropertyValue Property="AggregatableProperty" PropertyPath="total"/><Annotation Term="Common.Label" String="Sum"/></Record></Annotation>` ).
    xml( `<PropertyValue Property="ChartType" EnumMember="UI.ChartType/Column"/><PropertyValue Property="Dimensions"><Collection>`
      && `<PropertyPath>customer</PropertyPath></Collection></PropertyValue><PropertyValue Property="DynamicMeasures"><Collection>`
      && `<AnnotationPath>@Analytics.AggregatedProperty#sum</AnnotationPath></Collection></PropertyValue>` ).
    xml( `<Record Type="UI.ChartMeasureAttributeType"><PropertyValue Property="DynamicMeasure" AnnotationPath="@Analytics.AggregatedProperty#sum"/>`
      && `<PropertyValue Property="Role" EnumMember="UI.ChartMeasureRoleType/Axis1"/></Record>` ).
    " on the type and on the set
    DO 2 TIMES.
      DATA(target) = COND string( WHEN sy-index = 1 THEN `S.Orders` ELSE `S.EntityContainer/Orders` ).
      xml( target = target
           part   = `<Annotation Term="UI.PresentationVariant"><Record Type="UI.PresentationVariantType"><PropertyValue Property="SortOrder"><Collection>`
                 && `<Record Type="Common.SortOrderType"><PropertyValue Property="Property" PropertyPath="customer"/>`
                 && `<PropertyValue Property="Descending" Bool="true"/></Record></Collection></PropertyValue>` ).
    ENDDO.
    xml( `<PropertyValue Property="RequestAtLeast"><Collection/></PropertyValue><PropertyValue Property="MaxItems" Int="5"/>` ).
    xml( `<PropertyValue Property="Option" EnumMember="UI.SelectionRangeOptionType/EQ"/><PropertyValue Property="Low" Int="1"/></Record>` ).
    xml( `<PropertyValue Property="Low" String="a"/><PropertyValue Property="High" String="b"/>` ).
    xml( `<PropertyValue Property="MinimumValue" Decimal="0"/><PropertyValue Property="MaximumValue" Decimal="100.5"/>`
      && `<PropertyValue Property="TargetValue" Int="100"/><PropertyValue Property="Visualization" EnumMember="UI.VisualizationType/Progress"/>` ).
    xml( `<PropertyValue Property="Start" DateTimeOffset="2020-01-01T00:00:00Z"/>` ).
    xml( `<Annotation Term="UI.KPI" Qualifier="k"><Record Type="UI.KPIType"><PropertyValue Property="ID" String="k"/><PropertyValue Property="DataPoint">`
      && `<Record Type="UI.DataPointType"><PropertyValue Property="Value" Path="total"/></Record></PropertyValue></Record></Annotation>` ).
    json( `"MeasureAttributes":[{"DynamicMeasure":"@Analytics.AggregatedProperty#sum","Role":"Axis1"}]` ).
    json( `"MinimumValue":0,"MaximumValue":100.5,"TargetValue":100,"Visualization":"Progress"` ).
    json( `"@Analytics.AggregatedProperty#sum":{"Name":"sumTotal","AggregationMethod":"sum","AggregatableProperty":"total","@Common.Label":"Sum"}` ).
    cl_abap_unit_assert=>assert_true( zcl_acap_vocabulary=>uses( terms = terms vocabulary = `Analytics` ) ).
    cl_abap_unit_assert=>assert_true( zcl_acap_vocabulary=>uses( terms = terms vocabulary = `Common` ) ).
    cl_abap_unit_assert=>assert_false( zcl_acap_vocabulary=>uses( terms = terms vocabulary = `Communication` ) ).
  ENDMETHOD.


  METHOD other_terms.
    declare( above = VALUE #(
      ( `@Communication.Contact: {fn: customer, tel: [{type: #work, uri: customer}], email: [{type: [#work, #preferred], address: customer}]}` )
      ( `@UI.ConnectedFields: {Template: '{a}-{b}', Data: {b: {$Type: 'UI.DataField', Value: total}}}` )
      ( `@UI.Contacts: ['@Communication.Contact'] @UI.GeoLocation: {Latitude: 1.5, Longitude: total}` )
      ( `@UI.CriticalityLabels: [{Criticality: #Positive, Label: 'x'}]` )
      ( `@UI.Badge: {HeadLine: {Value: customer}, Title: {Value: customer}} @UI.TextArrangement: #TextOnly @UI.CreateHidden` )
      ( `@UI.MediaResource: {Url: customer, ByteSize: 5} @UI.Note: {Title: customer, MultipleNotes: false}` )
      ( `@UI.StatusInfo: [{Value: total}] @UI.IsImage @UI.FilterFacets: [{Target: '@UI.FieldGroup#Main'}]` ) ) ).
    xml( `<PropertyValue Property="email"><Collection><Record Type="Communication.EmailAddressType">`
      && `<PropertyValue Property="type" EnumMember="Communication.ContactInformationType/work Communication.ContactInformationType/preferred"/>` ).
    xml( `<PropertyValue Property="Data"><Record Type="Core.Dictionary"><PropertyValue Property="b"><Record Type="UI.DataField">`
      && `<PropertyValue Property="Value" Path="total"/></Record></PropertyValue></Record></PropertyValue>` ).
    xml( `<Annotation Term="UI.Contacts"><Collection><AnnotationPath>@Communication.Contact</AnnotationPath></Collection></Annotation>` ).
    xml( `<PropertyValue Property="Latitude" Float="1.5"/><PropertyValue Property="Longitude" Path="total"/>` ).
    xml( `<Record Type="UI.CriticalityLabelType"><PropertyValue Property="Criticality" EnumMember="UI.CriticalityType/Positive"/>` ).
    xml( `<Annotation Term="UI.TextArrangement" EnumMember="UI.TextArrangementType/TextOnly"/>` ).
    xml( `<Annotation Term="UI.CreateHidden" Bool="true"/>` ).
    xml( `<PropertyValue Property="ByteSize" Int="5"/>` ).
    xml( `<Annotation Term="UI.FilterFacets"><Collection><Record Type="UI.ReferenceFacet">` ).
  ENDMETHOD.


  METHOD expressions.
    declare( above = VALUE #(
      ( `@UI.LineItem: [{Value: customer, ![@UI.Hidden]: (total = 1 and customer != 'x' or not (total > 2))}, {Value: (total * 2 + 1)},` )
      ( `  {Value: (customer || 'x')}, {Value: (case when total > 1 then 'a' else 'b' end)}]` )
      ( `@UI.UpdateHidden: {$edmJson: {$If: [{$Eq: [{$Path: 'customer'}, 'x']}, true, {$Not: {$Path: 'total'}}]}}` )
      ( `@UI.DeleteHidden: (total is not null ? true : false)` )
      ( `@UI.CreateHidden: (customer in ('A', 'B'))` ) ) ).
    xml( `<Annotation Term="UI.Hidden"><Or><And><Eq><Path>total</Path><Int>1</Int></Eq><Ne><Path>customer</Path><String>x</String></Ne></And>`
      && `<Not><Gt><Path>total</Path><Int>2</Int></Gt></Not></Or></Annotation>` ).
    xml( `<PropertyValue Property="Value"><Add><Mul><Path>total</Path><Int>2</Int></Mul><Int>1</Int></Add></PropertyValue>` ).
    xml( `<Apply Function="odata.concat"><Path>customer</Path><String>x</String></Apply>` ).
    xml( `<If><Gt><Path>total</Path><Int>1</Int></Gt><String>a</String><String>b</String></If>` ).
    xml( `<Annotation Term="UI.UpdateHidden"><If><Eq><Path>customer</Path><String>x</String></Eq><Bool>true</Bool><Not><Path>total</Path></Not></If></Annotation>` ).
    xml( `<Annotation Term="UI.DeleteHidden"><If><Ne><Path>total</Path><Null/></Ne><Bool>true</Bool><Bool>false</Bool></If></Annotation>` ).
    xml( `<In><Path>customer</Path><Collection><String>A</String><String>B</String></Collection></In>` ).
    json( `"@UI.Hidden":{"$Or":[{"$And":[{"$Eq":[{"$Path":"total"},1]},{"$Ne":[{"$Path":"customer"},"x"]}]},{"$Not":{"$Gt":[{"$Path":"total"},2]}}]}` ).
    json( `"Value":{"$Apply":[{"$Path":"customer"},"x"],"$Function":"odata.concat"}}` ).
  ENDMETHOD.


  METHOD on_properties.
    declare( fields = VALUE #(
      ( `customer @title: 'Customer' @UI.HiddenFilter @UI.Placeholder: 'type' @UI.MultiLineText` )
      ( `total @UI.Hidden: (customer = 'x') @UI.DataFieldDefault: {Value: total}` )
      ( `virtual open : Integer @UI.Hidden` )
      ( `association First : Items on orderId = orderId, customer = itemNo @UI.Hidden` ) ) ).
    xml( target = `S.Orders/customer` part = `<Annotation Term="UI.HiddenFilter" Bool="true"/><Annotation Term="UI.Placeholder" String="type"/>`
                                          && `<Annotation Term="UI.MultiLineText" Bool="true"/>` ).
    xml( target = `S.Orders/total` part = `<Annotation Term="UI.Hidden"><Eq><Path>customer</Path><String>x</String></Eq></Annotation>` ).
    xml( target = `S.Orders/total` part = `<Annotation Term="UI.DataFieldDefault"><Record Type="UI.DataField">` ).
    xml( target = `S.Orders/open` part = `<Annotation Term="UI.Hidden" Bool="true"/>` ).
    xml( target = `S.Orders/First` part = `<Annotation Term="UI.Hidden" Bool="true"/>` ).
  ENDMETHOD.


  METHOD on_operations.
    declare( operations = VALUE #(
      ( `@UI.FieldGroup #x: {Data: [{Value: note}, {Value: in.customer}]}` )
      ( `action Approve on Orders ( note : String @UI.MultiLineText @title: 'Note' @UI.ParameterDefaultValue: 'z', days : Integer @UI.Hidden )` )
      ( `@UI.IsAIOperation` )
      ( `function Load ( days : Integer @UI.Placeholder: 'days' ) returns Integer` ) ) ).
    xml( target = `S.Approve(S.Orders)` part = `<PropertyValue Property="Value" Path="note"/>` ).
    xml( target = `S.Approve(S.Orders)/note` part = `<Annotation Term="UI.MultiLineText" Bool="true"/>` ).
    xml( target = `S.Approve(S.Orders)/note` part = `<Annotation Term="Common.Label" String="Note"/>` ).
    xml( target = `S.Approve(S.Orders)/note` part = `<Annotation Term="UI.ParameterDefaultValue" String="z"/>` ).
    xml( target = `S.Approve(S.Orders)/days` part = `<Annotation Term="UI.Hidden" Bool="true"/>` ).
    xml( target = `S.Load(Edm.Int32)` part = `<Annotation Term="UI.IsAIOperation" Bool="true"/>` ).
    xml( target = `S.Load(Edm.Int32)/days` part = `<Annotation Term="UI.Placeholder" String="days"/>` ).
  ENDMETHOD.


  METHOD more_vocabularies.
    DATA(service) = declare(
      above      = VALUE #(
        ( `@Common.SemanticKey: [customer] @Common.SemanticObject: 'Order' @Common.SemanticObjectMapping: [{$Type: 'Common.SemanticObjectMappingType',` )
        ( `  LocalProperty: customer, SemanticObjectProperty: 'Customer'}] @Common.SemanticObjectUnavailableActions: ['delete']` )
        ( `@Capabilities.UpdateRestrictions.Updatable: (customer <> 'x') @Capabilities.UpdateRestrictions.RequiredProperties: [customer]` )
        ( `@Capabilities.DeleteRestrictions.Deletable: false @Capabilities.DeleteRestrictions.Description: 'no'` )
        ( `@Capabilities.FilterRestrictions: {RequiresFilter: true, RequiredProperties: [customer]} @Capabilities.FilterFunctions: ['contains']` )
        ( `@Capabilities.NavigationRestrictions: {RestrictedProperties: [{NavigationProperty: Items, InsertRestrictions: {Insertable: false}}]}` )
        ( `@UI.LineItem: [{Value: customer, ![@HTML5.CssDefaults]: {width: '10em'}, ![@HTML5.RowSpanForDuplicateValues]}]` )
        ( `@cds.search: false @PersonalData.EntitySemantics: 'DataSubject' @Analytics.AggregatedProperties: [{Name: 'x', AggregationMethod: 'sum', AggregatableProperty: total}]` ) )
      fields     = VALUE #(
        ( `customer @Common.QuickInfo: 'tip' @Common.IsUpperCase @PersonalData.IsPotentiallyPersonal @Common.FilterDefaultValue: 'A' @mandatory` )
        ( `total @Common.FieldControl: (customer = 'x' ? 1 : 3) @mandatory` )
        ( `createdBy @Common.FieldControl: #ReadOnly @Communication.IsEmailAddress` )
        ( `changedBy @Common.FieldControl: #Mandatory @Common.ValueList #two: {CollectionPath: 'Items', Parameters: [` )
        ( `   {$Type: 'Common.ValueListParameterOut', LocalDataProperty: customer, ValueListProperty: 'product'}]} @Common.ValueListRelevantQualifiers: ['two']` ) )
      operations = VALUE #(
        ( `@Core.OperationAvailable: (:in.customer <> 'A') @Common.IsActionCritical @title: 'Approve' @description: 'Says yes'` )
        ( `action Approve on Orders ( note : String @mandatory @description: 'Why', who : String` )
        ( `  @Common.ValueList: {CollectionPath: 'Items', Parameters: [{$Type: 'Common.ValueListParameterInOut', LocalDataProperty: who, ValueListProperty: 'product'}]} )` )
        ( `@Core.OperationAvailable: in.total` ) ( `action Reject on Orders ()` ) ) ).
    xml( `<Annotation Term="Common.SemanticKey"><Collection><PropertyPath>customer</PropertyPath></Collection></Annotation>` ).
    xml( `<Annotation Term="Common.SemanticObject" String="Order"/>` ).
    xml( `<Record Type="Common.SemanticObjectMappingType"><PropertyValue Property="LocalProperty" PropertyPath="customer"/>` ).
    DATA(set) = `S.EntityContainer/Orders`.
    xml( target = set part = `<Annotation Term="Capabilities.UpdateRestrictions"><Record Type="Capabilities.UpdateRestrictionsType">`
      && `<PropertyValue Property="Updatable"><Ne><Path>customer</Path><String>x</String></Ne></PropertyValue>`
      && `<PropertyValue Property="RequiredProperties"><Collection><PropertyPath>customer</PropertyPath></Collection></PropertyValue></Record></Annotation>` ).
    xml( target = set part = `<PropertyValue Property="Description" String="no"/><PropertyValue Property="Deletable" Bool="false"/></Record></Annotation>` ).
    xml( target = set part = `<PropertyValue Property="RequiresFilter" Bool="true"/>` ).
    xml( target = set part = `<Annotation Term="Capabilities.FilterFunctions"><Collection><String>contains</String></Collection></Annotation>` ).
    xml( target = set part = `<PropertyValue Property="NavigationProperty" NavigationPropertyPath="Items"/><PropertyValue Property="InsertRestrictions">`
                          && `<Record Type="Capabilities.InsertRestrictionsType"><PropertyValue Property="Insertable" Bool="false"/>` ).
    json( target = set part = `"@Capabilities.SearchRestrictions":{"Searchable":false}` ).
    xml( `<Annotation Term="HTML5.CssDefaults"><Record Type="HTML5.CssDefaultsType"><PropertyValue Property="width" String="10em"/></Record></Annotation>`
      && `<Annotation Term="HTML5.RowSpanForDuplicateValues" Bool="true"/>` ).
    xml( target = `S.Orders/customer` part = `<Annotation Term="Common.QuickInfo" String="tip"/><Annotation Term="Common.IsUpperCase" Bool="true"/>` ).
    xml( target = `S.Orders/total` part = `<Annotation Term="Common.FieldControl"><If><Eq><Path>customer</Path><String>x</String></Eq><Int>1</Int><Int>3</Int></If></Annotation>` ).
    xml( target = `S.Orders/createdBy` part = `<Annotation Term="Common.FieldControl" EnumMember="Common.FieldControlType/ReadOnly"/>` ).
    xml( target = `S.Orders/changedBy` part = `<Annotation Term="Common.ValueList" Qualifier="two"><Record Type="Common.ValueListType">` ).
    xml( target = `S.Approve(S.Orders)` part = `<Annotation Term="Core.OperationAvailable"><Ne><Path>in/customer</Path><String>A</String></Ne></Annotation>`
      && `<Annotation Term="Common.IsActionCritical" Bool="true"/><Annotation Term="Common.Label" String="Approve"/>` ).
    xml( target = `S.Reject(S.Orders)` part = `<Annotation Term="Core.OperationAvailable" Path="in/total"/>` ).
    xml( target = `S.Approve(S.Orders)/note` part = `<Annotation Term="Common.FieldControl" EnumMember="Common.FieldControlType/Mandatory"/>` ).
    xml( target = `S.Approve(S.Orders)/who` part = `<PropertyValue Property="LocalDataProperty" PropertyPath="who"/>` ).

    " the model: fixed field control counts, a condition does not
    DATA(entity) = service-entities[ name = `Orders` ].
    cl_abap_unit_assert=>assert_true( entity-fields[ name = `createdby` ]-read_only ).
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( entity-required[ table_line = `changedby` ] ) ) ).
    cl_abap_unit_assert=>assert_true( entity-updatable ).
    cl_abap_unit_assert=>assert_false( entity-deletable ).
    DATA(xml) = zcl_acap_csdl=>metadata( service ).
    cl_abap_unit_assert=>assert_true( xsdbool( xml CS `<edmx:Include Alias="HTML5" Namespace="com.sap.vocabularies.HTML5.v1"/>` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( xml CS `<edmx:Include Alias="PersonalData" Namespace="com.sap.vocabularies.PersonalData.v1"/>` ) ).
    " a term occurs once for a target
    cl_abap_unit_assert=>assert_equals( exp = 1 act = count( val = xml sub = `Term="Capabilities.DeleteRestrictions"` ) - count( val = xml sub = `EntityContainer/Items"><Annotation Term="Capabilities.DeleteRestrictions"` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 5 act = count( val = xml sub = `Term="Common.FieldControl"` ) ).
    zcl_axp_json_tree=>parse( zcl_acap_csdl=>metadata_json( service ) ).

    wrong( above = `@Common.Masked` says = `to the right of a field` ).
    wrong( above = `@Core.OptimisticConcurrency: [customer]` says = `Unknown annotation` ).
    wrong( above = `@Common.SemanticKey: customer` says = `a list is wanted` ).
    wrong( above = `@Capabilities.FilterRestrictions: {Filtrable: true}` says = `Filtrable is no property of` ).
    wrong( field = `customer @HTML5.CssDefaults: {width: '1em'}` says = `in a record` ).
  ENDMETHOD.


  METHOD nested_and_flat.
    " a property and an association that differ in their capitals only
    declare( above  = VALUE #( ( `@UI.SelectionFields: [customer, Customer.product]` ) )
             fields = VALUE #( ( `customer` ) ( `association Customer : Items on orderId = orderId, customer = itemNo` ) ) ).
    xml( `<PropertyPath>customer</PropertyPath><PropertyPath>Customer/product</PropertyPath>` ).
    declare( above = VALUE #(
      ( `@ui.headerinfo.TypeName: 'dotted' @UI.HeaderInfo.TypeNamePlural: 'x' @UI.HeaderInfo.Title.Value: CUSTOMER` )
      ( `@UI.LineItem #two: {$value: [{Value: customer}], ![@UI.Criticality]: total}` )
      ( `@UI.LineItem: [{Value: total}] @UI.LineItem.@UI.Criticality: #Positive` ) ) ).
    xml( `<Record Type="UI.HeaderInfoType"><PropertyValue Property="TypeName" String="dotted"/><PropertyValue Property="TypeNamePlural" String="x"/>`
      && `<PropertyValue Property="Title"><Record Type="UI.DataField"><PropertyValue Property="Value" Path="customer"/>` ).
    xml( `<PropertyValue Property="Value" Path="customer"/></Record></Collection><Annotation Term="UI.Criticality" Path="total"/></Annotation>` ).
    xml( `<PropertyValue Property="Value" Path="total"/></Record></Collection><Annotation Term="UI.Criticality" EnumMember="UI.CriticalityType/Positive"/></Annotation>` ).
    json( `"Value":{"$Path":"customer"}}],"@UI.LineItem#two@UI.Criticality":{"$Path":"total"}` ).
  ENDMETHOD.


  METHOD metadata_documents.
    DATA(service) = declare(
      above      = VALUE #( ( `@title: 'Order' @UI.HeaderInfo: {TypeName: 'Order'} @UI.CreateHidden @cds.search: false` ) )
      fields     = VALUE #( ( `total @readonly @UI.Hidden` ) ( `createdBy` ) ( `customer @Common.Text: createdBy @Common.TextArrangement: #TextOnly` )
                            ( `changedBy @Common.Text: {$value: customer, ![@UI.TextArrangement]: #TextLast}` ) )
      operations = VALUE #( ( `@Common.SideEffects: {TargetProperties: ['total']} @UI.IsAIOperation` ) ( `action Approve on Orders ( days : Integer @UI.Hidden )` ) ) ).
    DATA(xml) = zcl_acap_csdl=>metadata( service ).
    DATA(reader) = cl_sxml_string_reader=>create( cl_abap_conv_codepage=>create_out( )->convert( xml ) ).
    DO.
      reader->next_node( ).
      IF reader->node_type = if_sxml_node=>co_nt_final.
        EXIT.
      ENDIF.
    ENDDO.
    cl_abap_unit_assert=>assert_true( xsdbool( xml CS `<edmx:Include Alias="UI" Namespace="com.sap.vocabularies.UI.v1"/>` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( xml CS `<Annotations Target="S.Orders/total"><Annotation Term="UI.Hidden" Bool="true"/></Annotations>` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( xml CS
      `<Annotation Term="Common.Text" Path="createdBy"><Annotation Term="UI.TextArrangement" EnumMember="UI.TextArrangementType/TextOnly"/></Annotation>` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( xml CS `EnumMember="UI.TextArrangementType/TextLast"/></Annotation>` ) ).
    " in JSON a target occurs once, with all its annotations
    DATA(json) = zcl_acap_csdl=>metadata_json( service ).
    zcl_axp_json_tree=>parse( json ).
    LOOP AT VALUE string_table( ( `"S.Orders":{"@Common.Label":"Order","@UI.HeaderInfo":{"TypeName":"Order"},"@UI.CreateHidden":true}` )
                                ( `"S.EntityContainer/Orders":{"@UI.CreateHidden":true,"@Capabilities.SearchRestrictions":{"Searchable":false}}` )
                                ( `"S.Orders/total":{"@Core.Computed":true,"@UI.Hidden":true}` )
                                ( `"S.Orders/customer":{"@Common.Text":{"$Path":"createdBy"},"@Common.Text@UI.TextArrangement":"TextOnly"}` )
                                ( `"TargetProperties":["in/total"]},"@UI.IsAIOperation":true}` )
                                ( `"S.Approve(S.Orders)/days":{"@UI.Hidden":true}` ) ) INTO DATA(part).
      cl_abap_unit_assert=>assert_equals( exp = 1 act = count( val = json sub = part ) msg = |Not once: { part } in { substring_after( val = json sub = `$Annotations` ) }| ).
    ENDLOOP.
  ENDMETHOD.


  METHOD wrong.
    TRY.
        declare( above = VALUE #( ( above ) ) fields = VALUE #( ( field ) ) ).
        cl_abap_unit_assert=>fail( |No error: { above }{ field }| ).
      CATCH zcx_acap_declaration INTO DATA(error).
        cl_abap_unit_assert=>assert_true( act = xsdbool( error->get_text( ) CS says ) msg = error->get_text( ) ).
    ENDTRY.
  ENDMETHOD.


  METHOD refused.
    wrong( above = `@UI.LineItems: []` says = `Unknown annotation` ).
    wrong( above = `@UI.LineItem: [{Value: nothing}]` says = `Orders has no nothing` ).
    wrong( above = `@UI.LineItem: [{Value: Items.nothing}]` says = `Items has no nothing` ).
    wrong( above = `@UI.LineItem: [{Val: customer}]` says = `Val is no property of UI.DataField` ).
    wrong( above = `@UI.LineItem: [customer]` says = `write a record: { Value: customer }` ).
    wrong( above = `@UI.LineItem: {Value: customer}` says = `a list is wanted` ).
    wrong( above = `@UI.LineItem: [{Value: customer, Criticality: #Foo}]` says = `is none of #VeryNegative` ).
    wrong( above = `@UI.LineItem: [{$Type: 'UI.Chart', Value: customer}]` says = `does not fit here` ).
    wrong( above = `@UI.LineItem: [{$Type: 'UI.DataFieldForAction', Action: 'S.Nothing'}]` says = `no action Nothing` ).
    wrong( above = `@UI.LineItem: [{$Type: 'UI.DataFieldForAction', Action: 'Approve'}]` says = `'S.Approve'` ).
    wrong( above = `@UI.Facets: [{Target: '@UI.Identification'}]` says = `write $Type, one of UI.CollectionFacet, UI.ReferenceFacet` ).
    wrong( above = `@UI.SelectionFields: [Items]` says = `not a property` ).
    wrong( above = `@UI.Contacts: ['Items']` says = `names no annotation` ).
    wrong( above = `@UI.Contacts: ['@UI.Nothing']` says = `unknown annotation` ).
    wrong( above = `@UI.HeaderInfo: {TypeName: 1}` says = `String is wanted` ).
    wrong( above = `@UI.HeaderInfo: {TypeName: 'a', TypeName: 'b'}` says = `written twice` ).
    wrong( above = `@UI.CreateHidden: (customer = )` says = `expression` ).
    wrong( above = `@UI.CreateHidden: (customer 'x')` says = `unexpected` ).
    wrong( above = `@UI.Placeholder: 'x'` says = `to the right of a field` ).
    wrong( field = `customer @UI.LineItem: [{Value: total}]` says = `above an entity` ).
    wrong( field = `customer @UI.Hidden: 'x'` says = `Boolean is wanted` ).
    wrong( field = `customer @Common.TextArrangement: #TextOnly` says = `@Common.Text: <field>` ).
    wrong( field = `association First : Items on orderId = orderId, customer = itemNo @UI.Placeholder: 'x'` says = `to the right of a field` ).
  ENDMETHOD.

ENDCLASS.
