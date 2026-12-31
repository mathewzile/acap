"! The vocabularies UI, Common, Communication, Analytics, HTML5, PersonalData, Core and Capabilities: which terms and types
"! there are, and how an annotation of a declaration is written in $metadata. The rules are those of CAP
CLASS zcl_acap_vocabulary DEFINITION
  PUBLIC
  FINAL
  CREATE PRIVATE .

  PUBLIC SECTION.
    TYPES:
      "! An annotation as $metadata has it. target: Service.Entity/property; json: a member, without braces
      BEGIN OF ty_term,
        target TYPE string,
        term   TYPE string,
        xml    TYPE string,
        json   TYPE string,
      END OF ty_term,
      ty_terms TYPE STANDARD TABLE OF ty_term WITH EMPTY KEY.

    CONSTANTS:
      "! What a term can annotate
      BEGIN OF place,
        entity     TYPE string VALUE `E`,
        entity_set TYPE string VALUE `S`,
        property   TYPE string VALUE `P`,
        navigation TYPE string VALUE `N`,
        operation  TYPE string VALUE `O`,
        parameter  TYPE string VALUE `M`,
        service    TYPE string VALUE `C`,
      END OF place.

    "! The term that a path like ui.lineitem#main[1].Value starts with, in its own capitals; empty for an unknown one
    CLASS-METHODS spelled
      IMPORTING path          TYPE string
      RETURNING VALUE(result) TYPE string.

    CLASS-METHODS applies
      IMPORTING name          TYPE string
                to            TYPE string
      RETURNING VALUE(result) TYPE abap_bool.

    "! All annotations of the service, checked and translated
    CLASS-METHODS terms_of
      IMPORTING service       TYPE zif_acap_model=>ty_service
      RETURNING VALUE(result) TYPE ty_terms
      RAISING   zcx_acap_declaration.

    "! Whether the terms use a vocabulary
    CLASS-METHODS uses
      IMPORTING terms         TYPE ty_terms
                vocabulary    TYPE string
      RETURNING VALUE(result) TYPE abap_bool.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_definition,
        name    TYPE string,
        applies TYPE string,
        type    TYPE string,
      END OF ty_definition,
      BEGIN OF ty_spelling,
        lower TYPE string,
        name  TYPE string,
      END OF ty_spelling,
      "! kind: E enumeration, F enumeration of flags, A abstract, O open; else a record.
      "! members: the values, or property:type. A type without a dot is of Edm, ~ stands for UI., * for a collection
      BEGIN OF ty_type,
        name    TYPE string,
        kind    TYPE string,
        base    TYPE string,
        members TYPE string,
      END OF ty_type,
      "! The values of an annotation as a tree: step is a property, [1], @UI.Hidden or $Type
      BEGIN OF ty_raw,
        parent TYPE i,
        id     TYPE i,
        step   TYPE string,
        kind   TYPE string,
        text   TYPE string,
        line   TYPE i,
      END OF ty_raw,
      ty_raws TYPE STANDARD TABLE OF ty_raw WITH EMPTY KEY,
      "! A value: as an XML attribute if it has such a form, as an XML element and as JSON
      BEGIN OF ty_out,
        attribute TYPE string,
        element   TYPE string,
        json      TYPE string,
      END OF ty_out,
      ty_outs TYPE STANDARD TABLE OF ty_out WITH EMPTY KEY.

    CONSTANTS any TYPE string VALUE `Edm.Untyped`.

    CLASS-DATA definitions TYPE SORTED TABLE OF ty_definition WITH UNIQUE KEY name.
    CLASS-DATA types TYPE SORTED TABLE OF ty_type WITH UNIQUE KEY name.
    CLASS-DATA spellings TYPE HASHED TABLE OF ty_spelling WITH UNIQUE KEY lower.

    DATA service TYPE zif_acap_model=>ty_service.
    DATA entity_name TYPE string.
    DATA operation TYPE zif_acap_model=>ty_operation.
    DATA where TYPE string.
    DATA raws TYPE SORTED TABLE OF ty_raw WITH UNIQUE KEY parent id.
    "! The words of an expression, and the position in it
    DATA words TYPE string_table.
    DATA at TYPE i.
    DATA line TYPE i.

    CLASS-METHODS load_definitions.
    "! terms: Name:applies:type; no type is a flag, a type without a dot is of Edm
    CLASS-METHODS add_terms
      IMPORTING vocabulary TYPE string
                terms      TYPE string.
    CLASS-METHODS load_types.
    CLASS-METHODS attr
      IMPORTING value         TYPE string
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS js
      IMPORTING value         TYPE string
      RETURNING VALUE(result) TYPE string.
    "! The type of a property, also of an inherited one; empty if there is none
    CLASS-METHODS property_type
      IMPORTING type          TYPE string
                property      TYPE string
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS property_names
      IMPORTING type          TYPE string
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS is_a
      IMPORTING type          TYPE string
                base          TYPE string
      RETURNING VALUE(result) TYPE abap_bool.

    METHODS fail
      IMPORTING message TYPE string
      RAISING   zcx_acap_declaration.
    "! The annotations of the entity and what ACAP knows by itself: what cannot be created, changed, deleted, searched, ...
    CLASS-METHODS with_restrictions
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_annotations.
    METHODS translate
      IMPORTING annotation TYPE zif_acap_model=>ty_annotation
                targets    TYPE string_table
      CHANGING  terms      TYPE ty_terms
      RAISING   zcx_acap_declaration.
    "! Turns the flat values of an annotation into the tree raws
    METHODS load
      IMPORTING annotation TYPE zif_acap_model=>ty_annotation
      RAISING   zcx_acap_declaration.
    METHODS children
      IMPORTING raw           TYPE ty_raw
      RETURNING VALUE(result) TYPE ty_raws.
    METHODS is_record
      IMPORTING raw           TYPE ty_raw
      RETURNING VALUE(result) TYPE abap_bool.
    "! An annotation or a property with its value and the annotations on it
    METHODS member
      IMPORTING tag           TYPE string
                close         TYPE string
                key           TYPE string
                raw           TYPE ty_raw
                type          TYPE string
      RETURNING VALUE(result) TYPE ty_out
      RAISING   zcx_acap_declaration.
    "! The annotations on a record, a property or an annotation. key: what they stand behind in JSON
    METHODS nested
      IMPORTING raw           TYPE ty_raw
                key           TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE ty_out
      RAISING   zcx_acap_declaration.
    METHODS convert
      IMPORTING raw           TYPE ty_raw
                type          TYPE string
      RETURNING VALUE(result) TYPE ty_out
      RAISING   zcx_acap_declaration.
    METHODS list
      IMPORTING raw           TYPE ty_raw
                type          TYPE string
      RETURNING VALUE(result) TYPE ty_out
      RAISING   zcx_acap_declaration.
    METHODS record
      IMPORTING raw           TYPE ty_raw
                type          TYPE string
      RETURNING VALUE(result) TYPE ty_out
      RAISING   zcx_acap_declaration.
    METHODS check_action
      IMPORTING name TYPE string
      RAISING   zcx_acap_declaration.
    METHODS constant
      IMPORTING raw           TYPE ty_raw
                type          TYPE string
      RETURNING VALUE(result) TYPE ty_out
      RAISING   zcx_acap_declaration.
    "! A path with the names in their own capitals. kind: Path, PropertyPath, NavigationPropertyPath or AnnotationPath
    METHODS path
      IMPORTING text          TYPE string
                kind          TYPE string DEFAULT `Path`
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_acap_declaration.
    METHODS path_value
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE ty_out
      RAISING   zcx_acap_declaration.
    METHODS simple
      IMPORTING name          TYPE string
                text          TYPE string
                json          TYPE string
      RETURNING VALUE(result) TYPE ty_out.
    "! What stands behind $edmJson
    METHODS edm_json
      IMPORTING raw           TYPE ty_raw
      RETURNING VALUE(result) TYPE ty_out
      RAISING   zcx_acap_declaration.
    METHODS collection
      IMPORTING values        TYPE ty_outs
      RETURNING VALUE(result) TYPE ty_out.
    METHODS call
      IMPORTING name          TYPE string
                arguments     TYPE ty_outs
                function      TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE ty_out.

    "! An expression like (status = 'A' and not done ? 1 : 2), as CAP writes it
    METHODS expression
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE ty_out
      RAISING   zcx_acap_declaration.
    METHODS peek
      RETURNING VALUE(result) TYPE string.
    METHODS expect
      IMPORTING word TYPE string
      RAISING   zcx_acap_declaration.
    METHODS choice
      RETURNING VALUE(result) TYPE ty_out
      RAISING   zcx_acap_declaration.
    "! level: 1 or, 2 and, 3 comparison, 4 plus, 5 times
    METHODS binary
      IMPORTING level         TYPE i
      RETURNING VALUE(result) TYPE ty_out
      RAISING   zcx_acap_declaration.
    METHODS operand
      RETURNING VALUE(result) TYPE ty_out
      RAISING   zcx_acap_declaration.
    "! What follows case
    METHODS when_then
      RETURNING VALUE(result) TYPE ty_out
      RAISING   zcx_acap_declaration.
    "! The list in parentheses that starts here
    METHODS arguments
      RETURNING VALUE(result) TYPE ty_outs
      RAISING   zcx_acap_declaration.
ENDCLASS.



CLASS zcl_acap_vocabulary IMPLEMENTATION.

  METHOD load_definitions.
    IF definitions IS NOT INITIAL.
      RETURN.
    ENDIF.
    " applies: see place; R a record or a value in one, A another annotation
    definitions = VALUE #(
      ( name = `Analytics.AggregatedProperty` applies = `E` type = `Analytics.AggregatedPropertyType` )
      ( name = `Common.Label` applies = `PMO` type = `Edm.String` )
      ( name = `Communication.Address` applies = `E` type = `Communication.AddressType` )
      ( name = `Communication.Contact` applies = `E` type = `Communication.ContactType` )
      ( name = `UI.AdaptationHidden` applies = `PSE` type = `Edm.Boolean` )
      ( name = `UI.Badge` applies = `E` type = `UI.BadgeType` )
      ( name = `UI.CardItem` applies = `E` type = `UI.CardItemType` )
      ( name = `UI.Chart` applies = `E` type = `UI.ChartDefinitionType` )
      ( name = `UI.ConnectedFields` applies = `E` type = `UI.ConnectedFieldsType` )
      ( name = `UI.Contacts` applies = `E` type = `Edm.AnnotationPath*` )
      ( name = `UI.CreateHidden` applies = `SE` type = `Edm.Boolean` )
      ( name = `UI.Criticality` applies = `A` type = `UI.CriticalityType` )
      ( name = `UI.CriticalityCalculation` applies = `A` type = `UI.CriticalityCalculationType` )
      ( name = `UI.CriticalityLabels` applies = `PE` type = `UI.CriticalityLabelType*` )
      ( name = `UI.DataFieldDefault` applies = `P` type = `UI.DataFieldAbstract` )
      ( name = `UI.DataPoint` applies = `E` type = `UI.DataPointType` )
      ( name = `UI.DateTimeStyle` applies = `PM` type = `Edm.String` )
      ( name = `UI.DeleteHidden` applies = `SE` type = `Edm.Boolean` )
      ( name = `UI.DoNotCheckScaleOfMeasuredQuantity` applies = `P` type = `Edm.Boolean` )
      ( name = `UI.Emphasized` applies = `R` type = `Edm.Boolean` )
      ( name = `UI.ExcludeFromNavigationContext` applies = `P` type = `Edm.Boolean` )
      ( name = `UI.Facets` applies = `E` type = `UI.Facet*` )
      ( name = `UI.FieldGroup` applies = `EO` type = `UI.FieldGroupType` )
      ( name = `UI.FilterFacets` applies = `E` type = `UI.ReferenceFacet*` )
      ( name = `UI.Gallery` applies = `R` type = `Edm.Boolean` )
      ( name = `UI.GeoLocation` applies = `E` type = `UI.GeoLocationType` )
      ( name = `UI.GeoLocations` applies = `E` type = `UI.GeoLocationType*` )
      ( name = `UI.HeaderFacets` applies = `E` type = `UI.Facet*` )
      ( name = `UI.HeaderInfo` applies = `E` type = `UI.HeaderInfoType` )
      ( name = `UI.Hidden` applies = `PNRM` type = `Edm.Boolean` )
      ( name = `UI.HiddenFilter` applies = `PN` type = `Edm.Boolean` )
      ( name = `UI.Identification` applies = `E` type = `UI.DataFieldAbstract*` )
      ( name = `UI.Importance` applies = `AR` type = `UI.ImportanceType` )
      ( name = `UI.InputMask` applies = `PM` type = `UI.InputMaskType` )
      ( name = `UI.IsAIOperation` applies = `O` type = `Edm.Boolean` )
      ( name = `UI.IsCopyAction` applies = `R` type = `Edm.Boolean` )
      ( name = `UI.IsImage` applies = `PE` type = `Edm.Boolean` )
      ( name = `UI.IsImageURL` applies = `P` type = `Edm.Boolean` )
      ( name = `UI.IsSummary` applies = `R` type = `Edm.Boolean` )
      ( name = `UI.KPI` applies = `SE` type = `UI.KPIType` )
      ( name = `UI.LeadingEntitySet` applies = `C` type = `Edm.String` )
      ( name = `UI.LineItem` applies = `E` type = `UI.DataFieldAbstract*` )
      ( name = `UI.Map` applies = `R` type = `Edm.Boolean` )
      ( name = `UI.MediaResource` applies = `E` type = `UI.MediaResourceType` )
      ( name = `UI.MultiLineText` applies = `PRM` type = `Edm.Boolean` )
      ( name = `UI.Note` applies = `E` type = `UI.NoteType` )
      ( name = `UI.OperationParameterFacets` applies = `O` type = `UI.ReferenceFacet*` )
      ( name = `UI.OrderBy` applies = `P` type = `Edm.PropertyPath` )
      ( name = `UI.ParameterDefaultValue` applies = `M` type = `Edm.PrimitiveType` )
      ( name = `UI.PartOfPreview` applies = `R` type = `Edm.Boolean` )
      ( name = `UI.Placeholder` applies = `PMR` type = `Edm.String` )
      ( name = `UI.PresentationVariant` applies = `SE` type = `UI.PresentationVariantType` )
      ( name = `UI.QuickCreateFacets` applies = `E` type = `UI.Facet*` )
      ( name = `UI.QuickViewFacets` applies = `E` type = `UI.Facet*` )
      ( name = `UI.RecommendationList` applies = `PM` type = `UI.RecommendationListType` )
      ( name = `UI.RecommendationState` applies = `P` type = `Edm.Byte` )
      ( name = `UI.Recommendations` applies = `E` type = `Edm.Untyped` )
      ( name = `UI.SelectionFields` applies = `E` type = `Edm.PropertyPath*` )
      ( name = `UI.SelectionPresentationVariant` applies = `SE` type = `UI.SelectionPresentationVariantType` )
      ( name = `UI.SelectionVariant` applies = `SE` type = `UI.SelectionVariantType` )
      ( name = `UI.StatusInfo` applies = `E` type = `UI.DataFieldAbstract*` )
      ( name = `UI.TextArrangement` applies = `AE` type = `UI.TextArrangementType` )
      ( name = `UI.ThingPerspective` applies = `` type = `Edm.Boolean` )
      ( name = `UI.UpdateHidden` applies = `SE` type = `Edm.Boolean` )
      ( name = `UI.ValueCriticality` applies = `P` type = `UI.ValueCriticalityType*` ) ).

    " left out: what ACAP writes itself (drafts, etag, media type, messages) and what only stands in answers
    add_terms( vocabulary = `Common`
               terms      = `Heading:PM:String QuickInfo:PMO:String DocumentationRef:EPMNOC:String TextFor:P:PropertyPath `
      && `ExternalID:PM:PrimitiveType IsLanguageIdentifier:P TextFormat:PM:Common.TextFormatType Timezone:PM:String IsTimezone:PM `
      && `IsDigitSequence:PM IsUpperCase:PM IsCurrency:PM IsUnit:PM UnitSpecificScale:P:PrimitiveType UnitSpecificPrecision:P:PrimitiveType `
      && `SecondaryKey:E:PropertyPath* MinOccurs:NPSM:Int64 MaxOccurs:NPSM:Int64 AssociationEntity:E:NavigationPropertyPath* `
      && `DerivedNavigation:N:NavigationPropertyPath Masked:P MaskedValue:P:String RevealOnDemand:P SemanticObject:SEPN:String `
      && `SemanticObjectMapping:SEP:Common.SemanticObjectMappingAbstract* SemanticObjectUnavailableActions:SEP:String* `
      && `FieldControl:PMRE:Common.FieldControlType IsActionCritical:O Attributes:P:PropertyPath* RelatedRecursiveHierarchy:P:AnnotationPath `
      && `Interval:E:Common.IntervalType ResultContext:E SAPObjectNodeType:E:Common.SAPObjectNodeTypeType Composition:N `
      && `SAPObjectNodeTypeReference:P:String IsNaturalPerson:EA ValueList:PM:Common.ValueListType ValueListRelevantQualifiers:PM:String* `
      && `ValueListWithFixedValues:PM ValueListShowValuesImmediately:A ValueListForValidation:PM:String ValueListReferences:PM:String* `
      && `ValueListMapping:PM:Common.ValueListMappingType EditableFieldFor:P:PropertyPath SemanticKey:E:PropertyPath* `
      && `DefaultValuesFunction:SNO:String DerivedDefaultValue:P:String FilterDefaultValue:P:PrimitiveType `
      && `FilterDefaultValueHigh:P:PrimitiveType DerivedFilterDefaultValue:P:String SortOrder:SE:Common.SortOrderType* `
      && `CreatedAt:E:DateTimeOffset CreatedBy:E:String ChangedAt:E:DateTimeOffset ChangedBy:E:String `
      && `IsCalendarYear:P IsCalendarHalfyear:P IsCalendarQuarter:P IsCalendarMonth:P IsCalendarWeek:P IsDayOfCalendarMonth:P `
      && `IsDayOfCalendarYear:P IsCalendarYearHalfyear:P IsCalendarYearQuarter:P IsCalendarYearMonth:P IsCalendarYearWeek:P IsCalendarDate:P `
      && `IsFiscalYear:P IsFiscalPeriod:P IsFiscalYearPeriod:P IsFiscalQuarter:P IsFiscalYearQuarter:P IsFiscalWeek:P IsFiscalYearWeek:P `
      && `IsDayOfFiscalYear:P IsFiscalYearVariant:P` ).
    add_terms( vocabulary = `HTML5` terms = `CssDefaults:R:HTML5.CssDefaultsType LinkTarget:PR:String RowSpanForDuplicateValues:R` ).
    add_terms( vocabulary = `Communication`
               terms      = `IsEmailAddress:PM IsPhoneNumber:PM Event:E:Communication.EventData Task:E:Communication.TaskData `
      && `Message:E:Communication.MessageData` ).
    add_terms( vocabulary = `PersonalData`
               terms      = `EntitySemantics:S:String DataSubjectRole:S:String DataSubjectRoleDescription:S:String FieldSemantics:P:String `
      && `IsPotentiallyPersonal:P IsPotentiallySensitive:PE RelatedDataCategoryID:PE:String*` ).
    add_terms( vocabulary = `Analytics`
               terms      = `Dimension:P Measure:P AccumulativeMeasure:P RolledUpPropertyCount:E:Int16 DrillURL:E:String PlanningAction:O `
      && `AggregatedProperties:E:Analytics.AggregatedPropertyType*` ).
    add_terms( vocabulary = `Core`
               terms      = `Description:MOC:String LongDescription:EPNMOC:String Links:EPNMOC:Core.Link* Example:EPNM:Core.PrimitiveExampleValue `
      && `IsLanguageDependent:P Permissions:PESNO:Core.Permission ComputedDefaultValue:P IsURL:P AlternateKeys:ESN:Core.AlternateKey* `
      && `OptionalParameter:M:Core.OptionalParameterType OperationAvailable:O` ).
    add_terms( vocabulary = `Capabilities`
               terms      = `SupportedFormats:C:String* AcceptableEncodings:C:String* CountRestrictions:S:Capabilities.CountRestrictionsType `
      && `NavigationRestrictions:S:Capabilities.NavigationRestrictionsType IndexableByKey:S TopSupported:S SkipSupported:S `
      && `ComputeSupported:S SelectSupport:CS:Capabilities.SelectSupportType BatchSupported:C BatchSupport:C:Capabilities.BatchSupportType `
      && `FilterFunctions:CS:String* FilterRestrictions:S:Capabilities.FilterRestrictionsType `
      && `SortRestrictions:S:Capabilities.SortRestrictionsType ExpandRestrictions:S:Capabilities.ExpandRestrictionsType `
      && `SearchRestrictions:S:Capabilities.SearchRestrictionsType InsertRestrictions:S:Capabilities.InsertRestrictionsType `
      && `DeepInsertSupport:CS:Capabilities.DeepInsertSupportType UpdateRestrictions:S:Capabilities.UpdateRestrictionsType `
      && `DeepUpdateSupport:CS:Capabilities.DeepUpdateSupportType DeleteRestrictions:S:Capabilities.DeleteRestrictionsType `
      && `OperationRestrictions:O:Capabilities.OperationRestrictionsType ReadRestrictions:S:Capabilities.ReadRestrictionsType `
      && `CustomHeaders:C:Capabilities.CustomParameter* CustomQueryOptions:C:Capabilities.CustomParameter*` ).
  ENDMETHOD.


  METHOD add_terms.
    SPLIT terms AT ` ` INTO TABLE DATA(all).
    LOOP AT all INTO DATA(one).
      SPLIT one AT `:` INTO DATA(name) DATA(applies) DATA(type).
      INSERT VALUE #( name    = |{ vocabulary }.{ name }|
                      applies = applies
                      type    = COND #( WHEN type IS INITIAL THEN `Edm.Boolean` WHEN type CS `.` THEN type ELSE `Edm.` && type ) )
        INTO TABLE definitions.
    ENDLOOP.
  ENDMETHOD.


  METHOD load_types.
    IF types IS NOT INITIAL.
      RETURN.
    ENDIF.
    " what the restrictions of Capabilities have in common
    DATA(http) = ` CustomHeaders:Capabilities.CustomParameter* CustomQueryOptions:Capabilities.CustomParameter* Description:String `
              && `LongDescription:String ErrorResponses:Capabilities.HttpResponse* Permissions:Capabilities.PermissionType*`.
    DATA(values) = `Label:String CollectionPath:String DistinctValuesSupported:Boolean FetchValues:Byte PresentationVariantQualifier:String `
                && `SelectionVariantQualifier:String Parameters:Common.ValueListParameter*`.
    types = VALUE #(
      ( name = `Analytics.AggregatedPropertyType` members = `AggregatableProperty:PropertyPath AggregationMethod:String Name:String` )
      ( name = `Capabilities.BatchSupportType`
        members = `Supported:Boolean ContinueOnErrorSupported:Boolean ReferencesInRequestBodiesSupported:Boolean `
               && `ReferencesAcrossChangeSetsSupported:Boolean EtagReferencesSupported:Boolean RequestDependencyConditionsSupported:Boolean `
               && `SupportedFormats:String*` )
      ( name = `Capabilities.CountRestrictionsType`
        members = `Countable:Boolean NonCountableProperties:PropertyPath* NonCountableNavigationProperties:NavigationPropertyPath*` )
      ( name = `Capabilities.CustomParameter`
        members = `Name:String Description:String DocumentationURL:String Required:Boolean ExampleValues:Core.PrimitiveExampleValue*` )
      ( name = `Capabilities.DeepInsertSupportType` members = `Supported:Boolean ContentIDSupported:Boolean` )
      ( name = `Capabilities.DeepUpdateSupportType` members = `Supported:Boolean ContentIDSupported:Boolean` )
      ( name = `Capabilities.DeleteRestrictionsType`
        members = `Deletable:Boolean MaxLevels:Int32 FilterSegmentSupported:Boolean TypecastSegmentSupported:Boolean `
               && `NonDeletableNavigationProperties:NavigationPropertyPath*` && http )
      ( name = `Capabilities.ExpandByKeyRestrictionsType` members = `Expandable:Boolean StreamsExpandable:Boolean MaxLevels:Int32` )
      ( name = `Capabilities.ExpandRestrictionsType`
        members = `Expandable:Boolean StreamsExpandable:Boolean MaxLevels:Int32 NonExpandableProperties:NavigationPropertyPath* `
               && `NonExpandableStreamProperties:PropertyPath* ExpandByKeyRestrictions:Capabilities.ExpandByKeyRestrictionsType` )
      ( name = `Capabilities.FilterExpressionRestrictionType` members = `Property:PropertyPath AllowedExpressions:String` )
      ( name = `Capabilities.FilterRestrictionsType`
        members = `Filterable:Boolean RequiresFilter:Boolean MaxLevels:Int32 RequiredProperties:PropertyPath* `
               && `NonFilterableProperties:PropertyPath* FilterExpressionRestrictions:Capabilities.FilterExpressionRestrictionType*` )
      ( name = `Capabilities.HttpMethod` kind = `F` members = `GET PATCH PUT POST DELETE OPTIONS HEAD` )
      ( name = `Capabilities.HttpResponse` members = `StatusCode:String Description:String` )
      ( name = `Capabilities.InsertRestrictionsType`
        members = `Insertable:Boolean MaxLevels:Int32 TypecastSegmentSupported:Boolean QueryOptions:Capabilities.ModificationQueryOptionsType `
               && `NonInsertableProperties:PropertyPath* NonInsertableNavigationProperties:NavigationPropertyPath* `
               && `RequiredProperties:PropertyPath*` && http )
      ( name = `Capabilities.ModificationQueryOptionsType`
        members = `ExpandSupported:Boolean SelectSupported:Boolean ComputeSupported:Boolean FilterSupported:Boolean SearchSupported:Boolean `
               && `SortSupported:Boolean` )
      ( name = `Capabilities.NavigationPropertyRestriction`
        members = `NavigationProperty:NavigationPropertyPath Navigability:Capabilities.NavigationType FilterFunctions:String* `
               && `FilterRestrictions:Capabilities.FilterRestrictionsType SearchRestrictions:Capabilities.SearchRestrictionsType `
               && `SortRestrictions:Capabilities.SortRestrictionsType TopSupported:Boolean SkipSupported:Boolean `
               && `SelectSupport:Capabilities.SelectSupportType IndexableByKey:Boolean OptimisticConcurrencyControl:Boolean `
               && `InsertRestrictions:Capabilities.InsertRestrictionsType DeepInsertSupport:Capabilities.DeepInsertSupportType `
               && `UpdateRestrictions:Capabilities.UpdateRestrictionsType DeepUpdateSupport:Capabilities.DeepUpdateSupportType `
               && `DeleteRestrictions:Capabilities.DeleteRestrictionsType ReadRestrictions:Capabilities.ReadRestrictionsType` )
      ( name = `Capabilities.NavigationRestrictionsType`
        members = `Navigability:Capabilities.NavigationType RestrictedProperties:Capabilities.NavigationPropertyRestriction*` )
      ( name = `Capabilities.NavigationType` kind = `E` members = `Recursive Single None` )
      ( name = `Capabilities.OperationRestrictionsType` members = `FilterSegmentSupported:Boolean` && http )
      ( name = `Capabilities.PermissionType` members = `SchemeName:String Scopes:Capabilities.ScopeType*` )
      ( name = `Capabilities.ReadByKeyRestrictionsType` members = `Readable:Boolean` && http )
      ( name = `Capabilities.ReadRestrictionsType`
        members = `Readable:Boolean TypecastSegmentSupported:Boolean ReadByKeyRestrictions:Capabilities.ReadByKeyRestrictionsType` && http )
      ( name = `Capabilities.ScopeType` members = `Scope:String RestrictedProperties:String` )
      ( name = `Capabilities.SearchExpressions` kind = `F` members = `none AND OR NOT phrase group` )
      ( name = `Capabilities.SearchRestrictionsType` members = `Searchable:Boolean UnsupportedExpressions:Capabilities.SearchExpressions` )
      ( name = `Capabilities.SelectSupportType`
        members = `Supported:Boolean InstanceAnnotationsSupported:Boolean Expandable:Boolean Filterable:Boolean Searchable:Boolean `
               && `TopSupported:Boolean SkipSupported:Boolean ComputeSupported:Boolean Countable:Boolean Sortable:Boolean` )
      ( name = `Capabilities.SortRestrictionsType`
        members = `Sortable:Boolean AscendingOnlyProperties:PropertyPath* DescendingOnlyProperties:PropertyPath* `
               && `NonSortableProperties:PropertyPath*` )
      ( name = `Capabilities.UpdateRestrictionsType`
        members = `Updatable:Boolean Upsertable:Boolean DeltaUpdateSupported:Boolean UpdateMethod:Capabilities.HttpMethod `
               && `FilterSegmentSupported:Boolean TypecastSegmentSupported:Boolean MaxLevels:Int32 `
               && `QueryOptions:Capabilities.ModificationQueryOptionsType NonUpdatableProperties:PropertyPath* `
               && `NonUpdatableNavigationProperties:NavigationPropertyPath* RequiredProperties:PropertyPath*` && http )
      ( name = `Common.FieldControlType` kind = `E` members = `Mandatory Optional ReadOnly Inapplicable Hidden` )
      ( name = `Common.IntervalType`
        members = `Label:String LowerBoundary:PropertyPath LowerBoundaryIncluded:Boolean UpperBoundary:PropertyPath `
               && `UpperBoundaryIncluded:Boolean` )
      ( name = `Common.SAPObjectNodeTypeType` members = `Name:String` )
      ( name = `Common.TextFormatType` kind = `E` members = `plain html` )
      ( name = `Common.ValueListMappingType` members = values )
      ( name = `Common.ValueListParameter` kind = `A` members = `ValueListProperty:String` )
      ( name = `Common.ValueListParameterConstant` base = `Common.ValueListParameter`
        members = `Constant:PrimitiveType InitialValueIsSignificant:Boolean` )
      ( name = `Common.ValueListParameterConstants` base = `Common.ValueListParameter` members = `Constants:PrimitiveType*` )
      ( name = `Common.ValueListParameterDisplayOnly` base = `Common.ValueListParameter` )
      ( name = `Common.ValueListParameterFilterOnly` base = `Common.ValueListParameter` )
      ( name = `Common.ValueListParameterIn` base = `Common.ValueListParameter`
        members = `LocalDataProperty:PropertyPath InitialValueIsSignificant:Boolean` )
      ( name = `Common.ValueListParameterInOut` base = `Common.ValueListParameter`
        members = `LocalDataProperty:PropertyPath InitialValueIsSignificant:Boolean` )
      ( name = `Common.ValueListParameterOut` base = `Common.ValueListParameter` members = `LocalDataProperty:PropertyPath` )
      ( name = `Common.ValueListType`
        members = values && ` SearchSupported:Boolean CollectionRoot:String RelativeCollectionPath:NavigationPropertyPath` )
      ( name = `Communication.EventData`
        members = `summary:String description:String categories:String* dtstart:DateTimeOffset dtend:DateTimeOffset duration:Duration `
               && `class:String status:String location:String transp:Boolean wholeday:Boolean fbtype:String` )
      ( name = `Communication.MessageData`
        members = `from:String sender:String to:String* cc:String* bcc:String* subject:String body:String keywords:String* `
               && `received:DateTimeOffset` )
      ( name = `Communication.TaskData`
        members = `summary:String description:String due:DateTimeOffset completed:DateTimeOffset percentcomplete:Byte priority:Byte` )
      ( name = `Core.AlternateKey` members = `Key:Core.PropertyRef*` )
      ( name = `Core.Link` members = `rel:String href:String` )
      ( name = `Core.OptionalParameterType` members = `DefaultValue:String` )
      ( name = `Core.Permission` kind = `F` members = `None Read Write ReadWrite Invoke` )
      ( name = `Core.PrimitiveExampleValue` members = `Description:String Value:PrimitiveType` )
      ( name = `Core.PropertyRef` members = `Name:PropertyPath Alias:String` )
      ( name = `HTML5.CssDefaultsType` members = `width:String` )
      ( name = `Common.SemanticObjectMappingAbstract` kind = `A` members = `SemanticObjectProperty:String` )
      ( name = `Common.SemanticObjectMappingConstant` base = `Common.SemanticObjectMappingAbstract` members = `Constant:PrimitiveType` )
      ( name = `Common.SemanticObjectMappingType` base = `Common.SemanticObjectMappingAbstract` members = `LocalProperty:PropertyPath` )
      ( name = `Common.SortOrderType`
        members = `Descending:Boolean DynamicProperty:AnnotationPath Expression:PrimitiveType Property:PropertyPath` )
      ( name = `Communication.AddressType`
        members = `building:String careof:String code:String country:String district:String ext:String label:String locality:String `
               && `pobox:String region:String street:String type:Communication.ContactInformationType` )
      ( name = `Communication.ContactInformationType` kind = `F` members = `work home preferred` )
      ( name = `Communication.ContactType`
        members = `adr:Communication.AddressType* anniversary:Date bday:Date email:Communication.EmailAddressType* fn:String `
               && `gender:Communication.GenderType geo:Communication.GeoDataType* kind:Communication.KindType n:Communication.NameType `
               && `nickname:String note:String org:String orgunit:String photo:String role:String `
               && `tel:Communication.PhoneNumberType* title:String url:Communication.UrlType*` )
      ( name = `Communication.EmailAddressType` members = `address:String type:Communication.ContactInformationType` )
      ( name = `Communication.GenderType` kind = `E` members = `M F O N U` )
      ( name = `Communication.GeoDataType` members = `type:Communication.ContactInformationType uri:String` )
      ( name = `Communication.KindType` kind = `E` members = `individual group org location` )
      ( name = `Communication.NameType` members = `additional:String given:String prefix:String suffix:String surname:String` )
      ( name = `Communication.PhoneNumberType` members = `type:Communication.PhoneType uri:String` )
      ( name = `Communication.PhoneType` kind = `F` members = `work home preferred voice cell fax video` )
      ( name = `Communication.UrlType` members = `type:Communication.ContactInformationType uri:String` )
      ( name = `Core.Dictionary` kind = `O` )
      ( name = `UI.BadgeType`
        members = `HeadLine:~DataField ImageUrl:String MainInfo:~DataField SecondaryInfo:~DataField Title:~DataField TypeImageUrl:String` )
      ( name = `UI.CardItemType` members = `Actions:~DataFieldAbstract* Details:~Facet* Header:AnnotationPath` )
      ( name = `UI.ChartAxisAutoScaleBehaviorType` members = `DataScope:~ChartAxisAutoScaleDataScopeType ZeroAlwaysVisible:Boolean` )
      ( name = `UI.ChartAxisAutoScaleDataScopeType` kind = `E` members = `DataSet VisibleData` )
      ( name = `UI.ChartAxisScaleBehaviorType` kind = `E` members = `AutoScale FixedScale` )
      ( name = `UI.ChartAxisScalingType`
        members = `AutoScaleBehavior:~ChartAxisAutoScaleBehaviorType ScaleBehavior:~ChartAxisScaleBehaviorType `
               && `FixedScaleMultipleStackedMeasuresBoundaryValues:~FixedScaleMultipleStackedMeasuresBoundaryValuesType` )
      ( name = `UI.ChartDefinitionType`
        members = `Actions:~DataFieldAbstract* AxisScaling:~ChartAxisScalingType ChartType:~ChartType Description:String `
               && `DimensionAttributes:~ChartDimensionAttributeType* Dimensions:PropertyPath* DynamicMeasures:AnnotationPath* `
               && `MeasureAttributes:~ChartMeasureAttributeType* Measures:PropertyPath* Title:String` )
      ( name = `UI.ChartDimensionAttributeType`
        members = `Dimension:PropertyPath EmphasisLabels:~EmphasisLabelType EmphasizedValues:String* HierarchyLevel:Int32 `
               && `Role:~ChartDimensionRoleType ValuesForSequentialColorLevels:String*` )
      ( name = `UI.ChartDimensionRoleType` kind = `E` members = `Category Series Category2` )
      ( name = `UI.ChartMeasureAttributeType`
        members = `DataPoint:AnnotationPath DynamicMeasure:AnnotationPath Measure:PropertyPath Role:~ChartMeasureRoleType `
               && `UseSequentialColorLevels:Boolean` )
      ( name = `UI.ChartMeasureRoleType` kind = `E` members = `Axis1 Axis2 Axis3` )
      ( name = `UI.ChartType` kind = `E`
        members = `Column ColumnStacked ColumnDual ColumnStackedDual ColumnStacked100 ColumnStackedDual100 Bar BarStacked BarDual `
               && `BarStackedDual BarStacked100 BarStackedDual100 Area AreaStacked AreaStacked100 HorizontalArea HorizontalAreaStacked `
               && `HorizontalAreaStacked100 Line LineDual Combination CombinationStacked CombinationDual CombinationStackedDual `
               && `HorizontalCombinationStacked Pie Donut Scatter Bubble Radar HeatMap TreeMap Waterfall Bullet VerticalBullet `
               && `HorizontalWaterfall HorizontalCombinationDual HorizontalCombinationStackedDual Donut100` )
      ( name = `UI.CollectionFacet` base = `UI.Facet` members = `Facets:~Facet*` )
      ( name = `UI.ConnectedFieldsType` members = `Data:Core.Dictionary Label:String Template:String` )
      ( name = `UI.CriticalityCalculationType` base = `UI.CriticalityThresholdsType`
        members = `ConstantThresholds:~LevelThresholdsType* ImprovementDirection:~ImprovementDirectionType `
               && `IsRelativeDifference:Boolean ReferenceValue:PrimitiveType` )
      ( name = `UI.CriticalityLabelType` members = `Criticality:~CriticalityType Label:String` )
      ( name = `UI.CriticalityRepresentationType` kind = `E` members = `WithIcon WithoutIcon OnlyIcon` )
      ( name = `UI.CriticalityThresholdsType`
        members = `AcceptanceRangeHighValue:PrimitiveType AcceptanceRangeLowValue:PrimitiveType DeviationRangeHighValue:PrimitiveType `
               && `DeviationRangeLowValue:PrimitiveType ToleranceRangeHighValue:PrimitiveType ToleranceRangeLowValue:PrimitiveType` )
      ( name = `UI.CriticalityType` kind = `E` members = `VeryNegative Neutral Negative Critical Positive VeryPositive Information` )
      ( name = `UI.DataField` base = `UI.DataFieldAbstract` members = `Value:Untyped` )
      ( name = `UI.DataFieldAbstract` kind = `A`
        members = `Criticality:~CriticalityType CriticalityRepresentation:~CriticalityRepresentationType IconUrl:String Label:String` )
      ( name = `UI.DataFieldForAction` base = `UI.DataFieldForActionAbstract`
        members = `Action:String InvocationGrouping:~OperationGroupingType` )
      ( name = `UI.DataFieldForActionAbstract` kind = `A` base = `UI.DataFieldAbstract` members = `Determining:Boolean Inline:Boolean` )
      ( name = `UI.DataFieldForActionGroup` base = `UI.DataFieldAbstract` members = `Actions:~DataFieldForActionAbstract* ID:String` )
      ( name = `UI.DataFieldForAnnotation` base = `UI.DataFieldAbstract` members = `Target:AnnotationPath` )
      ( name = `UI.DataFieldForIntentBasedNavigation` base = `UI.DataFieldForActionAbstract`
        members = `Action:String Mapping:Common.SemanticObjectMappingAbstract* NavigationAvailable:Boolean RequiresContext:Boolean `
               && `SemanticObject:String` )
      ( name = `UI.DataFieldWithAction` base = `UI.DataField` members = `Action:String` )
      ( name = `UI.DataFieldWithActionGroup` base = `UI.DataField` members = `Actions:~DataField*` )
      ( name = `UI.DataFieldWithIntentBasedNavigation` base = `UI.DataField`
        members = `Action:String Mapping:Common.SemanticObjectMappingAbstract* SemanticObject:String` )
      ( name = `UI.DataFieldWithNavigationPath` base = `UI.DataField` members = `Target:NavigationPropertyPath` )
      ( name = `UI.DataFieldWithUrl` base = `UI.DataField` members = `Url:String UrlContentType:String` )
      ( name = `UI.DataPointType`
        members = `Criticality:~CriticalityType CriticalityCalculation:~CriticalityCalculationType CriticalityLabels:AnnotationPath `
               && `CriticalityRepresentation:~CriticalityRepresentationType Description:String ForecastValue:PrimitiveType `
               && `LongDescription:String MaximumValue:Decimal MinimumValue:Decimal ReferencePeriod:~ReferencePeriod `
               && `Responsible:Communication.ContactType SampleSize:PrimitiveType TargetValue:PrimitiveType Title:String `
               && `Trend:~TrendType TrendCalculation:~TrendCalculationType Value:PrimitiveType ValueFormat:~NumberFormat `
               && `Visualization:~VisualizationType` )
      ( name = `UI.EmphasisLabelType` members = `EmphasizedValuesLabel:String NonEmphasizedValuesLabel:String` )
      ( name = `UI.Facet` kind = `A` members = `ID:String Label:String` )
      ( name = `UI.FieldGroupType` members = `Data:~DataFieldAbstract* Label:String` )
      ( name = `UI.FixedScaleMultipleStackedMeasuresBoundaryValuesType` members = `MaximumValue:Decimal MinimumValue:Decimal` )
      ( name = `UI.GeoLocationType`
        members = `Address:Communication.AddressType Latitude:Double Location:GeographyPoint Longitude:Double` )
      ( name = `UI.HeaderInfoType`
        members = `Description:~DataFieldAbstract Image:Stream ImageUrl:String Initials:String Title:~DataFieldAbstract `
               && `TypeImageUrl:String TypeName:String TypeNamePlural:String` )
      ( name = `UI.ImageType` members = `Height:String Stream:Stream Url:String Width:String` )
      ( name = `UI.ImportanceType` kind = `E` members = `High Medium Low` )
      ( name = `UI.ImprovementDirectionType` kind = `E` members = `Minimize Target Maximize` )
      ( name = `UI.InputMaskRuleType` members = `MaskSymbol:String RegExp:String` )
      ( name = `UI.InputMaskType` members = `Mask:String PlaceholderSymbol:String Rules:~InputMaskRuleType*` )
      ( name = `UI.IntervalParameter` base = `UI.ParameterAbstract`
        members = `PropertyNameFrom:PropertyPath PropertyNameTo:PropertyPath PropertyValueFrom:PrimitiveType PropertyValueTo:PrimitiveType` )
      ( name = `UI.KPIDetailType`
        members = `Action:String AlternativePresentationVariants:~PresentationVariantType* `
               && `DefaultPresentationVariant:~PresentationVariantType SemanticObject:String` )
      ( name = `UI.KPIType`
        members = `AdditionalDataPoints:~DataPointType* DataPoint:~DataPointType Detail:~KPIDetailType ID:String `
               && `SelectionVariant:~SelectionVariantType ShortDescription:String` )
      ( name = `UI.LevelThresholdsType` base = `UI.CriticalityThresholdsType` members = `AggregationLevel:PropertyPath*` )
      ( name = `UI.MediaResourceType`
        members = `ByteSize:Int64 ChangedAt:DateTimeOffset ContentType:String Description:~DataField Stream:Stream `
               && `Thumbnail:~ImageType Title:~DataField Url:String` )
      ( name = `UI.NoteType` members = `Content:String MaximalLength:Int32 MultipleNotes:Boolean Title:String Type:String` )
      ( name = `UI.NumberFormat` members = `NumberOfFractionalDigits:Byte ScaleFactor:Decimal` )
      ( name = `UI.OperationGroupingType` kind = `E` members = `Isolated ChangeSet` )
      ( name = `UI.Parameter` base = `UI.ParameterAbstract` members = `PropertyName:PropertyPath PropertyValue:PrimitiveType` )
      ( name = `UI.ParameterAbstract` kind = `A` )
      ( name = `UI.PresentationVariantType`
        members = `DynamicTotal:AnnotationPath* GroupBy:PropertyPath* ID:String IncludeGrandTotal:Boolean InitialExpansionLevel:Int32 `
               && `MaxItems:Int32 RecursiveHierarchyQualifier:String RequestAtLeast:PropertyPath* SelectionFields:PropertyPath* `
               && `SortOrder:Common.SortOrderType* Text:String Total:PropertyPath* TotalBy:PropertyPath* Visualizations:AnnotationPath*` )
      ( name = `UI.RecommendationBinding` members = `LocalDataProperty:PropertyPath ValueListProperty:String` )
      ( name = `UI.RecommendationListType` members = `Binding:~RecommendationBinding* CollectionPath:String RankProperty:String` )
      ( name = `UI.ReferenceFacet` base = `UI.Facet` members = `Target:AnnotationPath` )
      ( name = `UI.ReferencePeriod` members = `Description:String End:DateTimeOffset Start:DateTimeOffset` )
      ( name = `UI.ReferenceURLFacet` base = `UI.Facet` members = `Url:String UrlContentType:String` )
      ( name = `UI.SelectOptionType`
        members = `DynamicPropertyName:AnnotationPath PropertyName:PropertyPath Ranges:~SelectionRangeType*` )
      ( name = `UI.SelectionPresentationVariantType`
        members = `ID:String PresentationVariant:~PresentationVariantType SelectionVariant:~SelectionVariantType Text:String` )
      ( name = `UI.SelectionRangeOptionType` kind = `E` members = `EQ BT CP LE GE NE NB NP GT LT` )
      ( name = `UI.SelectionRangeSignType` kind = `E` members = `I E` )
      ( name = `UI.SelectionRangeType`
        members = `High:PrimitiveType Low:PrimitiveType Option:~SelectionRangeOptionType Sign:~SelectionRangeSignType` )
      ( name = `UI.SelectionVariantType`
        members = `FilterExpression:String ID:String Parameters:~ParameterAbstract* SelectOptions:~SelectOptionType* Text:String` )
      ( name = `UI.TextArrangementType` kind = `E` members = `TextFirst TextLast TextSeparate TextOnly` )
      ( name = `UI.TrendCalculationType`
        members = `DownDifference:Decimal IsRelativeDifference:Boolean ReferenceValue:PrimitiveType StrongDownDifference:Decimal `
               && `StrongUpDifference:Decimal UpDifference:Decimal` )
      ( name = `UI.TrendType` kind = `E` members = `StrongUp Up Sideways Down StrongDown` )
      ( name = `UI.ValueCriticalityType` members = `Criticality:~CriticalityType Value:PrimitiveType` )
      ( name = `UI.VisualizationType` kind = `E` members = `Number BulletChart Progress Rating Donut DeltaBulletChart` ) ).
  ENDMETHOD.


  METHOD spelled.
    FIND PCRE `^\w+\.\w+` IN path MATCH LENGTH DATA(length).
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    load_definitions( ).
    DATA(wanted) = to_lower( substring( val = path len = length ) ).
    IF spellings IS INITIAL.
      spellings = VALUE #( FOR one IN definitions ( lower = to_lower( one-name ) name = one-name ) ).
    ENDIF.
    result = VALUE #( spellings[ lower = wanted ]-name OPTIONAL ).
  ENDMETHOD.


  METHOD applies.
    load_definitions( ).
    READ TABLE definitions REFERENCE INTO DATA(definition) WITH TABLE KEY name = name.
    result = xsdbool( sy-subrc = 0 AND find( val = definition->applies sub = to ) >= 0 ).
  ENDMETHOD.


  METHOD uses.
    DATA(sign) = |"{ vocabulary }.|.
    LOOP AT terms INTO DATA(term).
      IF find( val = term-xml sub = sign ) >= 0.
        result = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD attr.
    result = escape( val = value format = cl_abap_format=>e_xml_attr ).
  ENDMETHOD.


  METHOD js.
    result = |"{ escape( val = value format = cl_abap_format=>e_json_string ) }"|.
  ENDMETHOD.


  METHOD property_type.
    DATA(current) = type.
    WHILE current IS NOT INITIAL.
      READ TABLE types INTO DATA(definition) WITH KEY name = current.
      IF sy-subrc <> 0.
        RETURN.
      ENDIF.
      DATA(members) = ` ` && definition-members && ` `.
      DATA(sign) = | { property }:|.
      DATA(from) = find( val = members sub = sign ).
      IF from >= 0.
        result = substring_before( val = substring( val = members off = from + strlen( sign ) ) sub = ` ` ).
        IF substring( val = result len = 1 ) = `~`.
          result = `UI.` && substring( val = result off = 1 ).
        ELSEIF find( val = result sub = `.` ) < 0.
          result = `Edm.` && result.
        ENDIF.
        RETURN.
      ENDIF.
      IF definition-kind = `O`.
        result = any.
        RETURN.
      ENDIF.
      current = definition-base.
    ENDWHILE.
  ENDMETHOD.


  METHOD property_names.
    DATA(current) = type.
    WHILE current IS NOT INITIAL.
      DATA(definition) = types[ name = current ].
      result = definition-members && ` ` && result.
      current = definition-base.
    ENDWHILE.
    result = replace( val = condense( replace( val = result pcre = `:\S+` with = `` occ = 0 ) ) sub = ` ` with = `, ` occ = 0 ).
  ENDMETHOD.


  METHOD is_a.
    DATA(current) = type.
    WHILE current IS NOT INITIAL AND current <> base.
      current = VALUE #( types[ name = current ]-base OPTIONAL ).
    ENDWHILE.
    result = xsdbool( current = base ).
  ENDMETHOD.


  METHOD fail.
    RAISE EXCEPTION NEW zcx_acap_declaration( message = |{ where }: { message }| line = line ).
  ENDMETHOD.


  METHOD terms_of.
    load_definitions( ).
    DATA(reader) = NEW zcl_acap_vocabulary( ).
    reader->service = service.
    LOOP AT service-annotations INTO DATA(annotation).
      reader->translate( EXPORTING annotation = annotation targets = VALUE #( ( |{ service-name }.EntityContainer| ) )
                         CHANGING  terms      = result ).
    ENDLOOP.

    LOOP AT service-entities INTO DATA(entity) WHERE internal = abap_false.
      reader->entity_name = entity-name.
      LOOP AT with_restrictions( entity ) INTO annotation.
        DATA(targets) = VALUE string_table( ( |{ service-name }.{ entity-name }| ) ).
        IF annotation-field IS NOT INITIAL.
          DATA(name) = ``.
          READ TABLE entity-fields INTO DATA(field) WITH KEY name = annotation-field.
          IF sy-subrc <> 0.
            READ TABLE entity-streams INTO field WITH KEY name = annotation-field.
          ENDIF.
          IF sy-subrc = 0.
            name = field-prop.
          ELSEIF line_exists( entity-associations[ name = annotation-field ] )
              OR line_exists( entity-collections[ name = annotation-field ] ).
            name = annotation-field.
          ELSE.
            RAISE EXCEPTION NEW zcx_acap_declaration(
              message = |@{ annotation-name }: { annotation-field } is no property of { entity-name }| line = annotation-line ).
          ENDIF.
          targets = VALUE #( ( |{ service-name }.{ entity-name }/{ name }| ) ).
        ELSEIF applies( name = annotation-name to = place-entity ) = abap_false.
          targets = VALUE #( ( |{ service-name }.EntityContainer/{ entity-name }| ) ).
        ELSEIF entity-singleton = abap_false AND applies( name = annotation-name to = place-entity_set ).
          " as CAP: on the type and on the set
          APPEND |{ service-name }.EntityContainer/{ entity-name }| TO targets.
        ENDIF.
        reader->translate( EXPORTING annotation = annotation targets = targets CHANGING terms = result ).
      ENDLOOP.
    ENDLOOP.

    CLEAR reader->entity_name.
    LOOP AT service-operations INTO DATA(operation) WHERE annotations IS NOT INITIAL.
      reader->operation = operation.
      DATA(signature) = VALUE string_table( ).
      IF operation-entity IS NOT INITIAL.
        APPEND |{ service-name }.{ operation-entity }| TO signature.
        IF operation-collection = abap_true.
          signature[ 1 ] = |Collection({ signature[ 1 ] })|.
        ENDIF.
      ENDIF.
      IF operation-is_function = abap_true.
        LOOP AT operation-params INTO DATA(param).
          APPEND param-edm TO signature.
        ENDLOOP.
      ENDIF.
      DATA(target) = |{ service-name }.{ operation-name }({ concat_lines_of( table = signature sep = `,` ) })|.
      LOOP AT operation-annotations INTO annotation.
        targets = VALUE #( ( COND #( WHEN annotation-field IS INITIAL THEN target ELSE |{ target }/{ annotation-field }| ) ) ).
        reader->translate( EXPORTING annotation = annotation targets = targets CHANGING terms = result ).
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD with_restrictions.
    TYPES: BEGIN OF ty_limit,
             term  TYPE string,
             path  TYPE string,
             kind  TYPE string,
             texts TYPE string_table,
           END OF ty_limit.
    DATA limits TYPE STANDARD TABLE OF ty_limit WITH EMPTY KEY.
    result = entity-annotations.
    IF entity-insertable = abap_false.
      APPEND VALUE #( term = `Insert` path = `.Insertable` ) TO limits.
    ENDIF.
    IF entity-updatable = abap_false.
      APPEND VALUE #( term = `Update` path = `.Updatable` ) TO limits.
    ENDIF.
    IF entity-deletable = abap_false.
      APPEND VALUE #( term = `Delete` path = `.Deletable` ) TO limits.
    ENDIF.
    IF entity-singleton = abap_false AND zcl_acap_search=>fields_of( entity ) IS INITIAL AND entity-search_paths IS INITIAL.
      APPEND VALUE #( term = `Search` path = `.Searchable` ) TO limits.
    ENDIF.
    " the values of the tree exist only while $apply works on it
    IF entity-hierarchy IS NOT INITIAL.
      DATA(tree) = VALUE string_table( FOR field IN entity-fields WHERE ( of_tree = abap_true ) ( field-prop ) ).
      APPEND VALUE #( term = `Filter` path = `.NonFilterableProperties` texts = tree ) TO limits.
      APPEND VALUE #( term = `Sort` path = `.NonSortableProperties` texts = tree ) TO limits.
    ENDIF.

    LOOP AT limits INTO DATA(limit).
      DATA(name) = |Capabilities.{ limit-term }Restrictions|.
      READ TABLE result ASSIGNING FIELD-SYMBOL(<annotation>) WITH KEY field = `` name = name qualifier = ``.
      IF sy-subrc <> 0.
        APPEND VALUE #( name = name ) TO result ASSIGNING <annotation>.
      ENDIF.
      IF limit-texts IS INITIAL.
        LOOP AT <annotation>-values TRANSPORTING NO FIELDS WHERE path = limit-path.
          EXIT.
        ENDLOOP.
        IF sy-subrc <> 0.
          APPEND VALUE #( path = limit-path kind = zcl_acap_annotation=>kind-boolean text = `false` line = <annotation>-line )
            TO <annotation>-values.
        ENDIF.
        CONTINUE.
      ENDIF.
      " behind those that the declaration lists
      DATA(count) = lines( VALUE string_table( FOR value IN <annotation>-values WHERE ( path CP |{ limit-path }[*| ) ( value-path ) ) ).
      LOOP AT limit-texts INTO DATA(text).
        count = count + 1.
        APPEND VALUE #( path = |{ limit-path }[{ count }]| kind = zcl_acap_annotation=>kind-reference text = text
                        line = <annotation>-line ) TO <annotation>-values.
      ENDLOOP.
    ENDLOOP.
  ENDMETHOD.


  METHOD translate.
    load_types( ).
    where = |@{ annotation-name }|.
    line = annotation-line.
    load( annotation ).
    DATA(root) = raws[ parent = -1 id = 0 ].
    IF root-kind = zcl_acap_annotation=>kind-nothing AND root-text = `null`.
      " as in CAP: null takes an annotation away
      RETURN.
    ENDIF.
    DATA(out) = member( tag   = |Annotation Term="{ annotation-name }"|
                             && COND string( WHEN annotation-qualifier IS NOT INITIAL THEN | Qualifier="{ annotation-qualifier }"| )
                        close = `Annotation`
                        key   = |@{ annotation-name }|
                             && COND string( WHEN annotation-qualifier IS NOT INITIAL THEN |#{ annotation-qualifier }| )
                        raw   = root
                        type  = definitions[ name = annotation-name ]-type ).
    LOOP AT targets INTO DATA(target).
      APPEND VALUE #( target = target term = annotation-name xml = out-element json = out-json ) TO terms.
    ENDLOOP.
  ENDMETHOD.


  METHOD load.
    DATA last TYPE i.
    raws = VALUE #( ( parent = -1 id = 0 line = annotation-line ) ).
    LOOP AT annotation-values INTO DATA(value).
      line = value-line.
      DATA(parent) = -1.
      DATA(id) = 0.
      DATA(is_new) = xsdbool( value-path IS INITIAL AND last = 0 AND raws[ 1 ]-kind IS INITIAL ).
      FIND ALL OCCURRENCES OF PCRE `\[\d+\]|@\w+\.\w+(?:\#\w+)?|[\w$]+` IN value-path RESULTS DATA(steps).
      LOOP AT steps INTO DATA(hit).
        DATA(step) = substring( val = value-path off = hit-offset len = hit-length ).
        parent = id.
        is_new = abap_true.
        LOOP AT raws INTO DATA(raw) WHERE parent = parent AND step = step.
          id = raw-id.
          is_new = abap_false.
        ENDLOOP.
        IF is_new = abap_true.
          last = last + 1.
          id = last.
          INSERT VALUE #( parent = parent id = id step = step line = value-line ) INTO TABLE raws.
        ENDIF.
      ENDLOOP.
      IF is_new = abap_false.
        fail( |{ condense( val = value-path del = `.` ) } is written twice| ).
      ENDIF.
      ASSIGN raws[ parent = parent id = id ] TO FIELD-SYMBOL(<raw>).
      <raw>-kind = value-kind.
      <raw>-text = value-text.
    ENDLOOP.
  ENDMETHOD.


  METHOD children.
    LOOP AT raws INTO DATA(child) WHERE parent = raw-id.
      APPEND child TO result.
    ENDLOOP.
  ENDMETHOD.


  METHOD is_record.
    IF raw-kind IS NOT INITIAL.
      RETURN.
    ENDIF.
    result = abap_true.
    LOOP AT raws INTO DATA(child) WHERE parent = raw-id.
      IF child-step CP `[*` OR child-step = `$value` OR child-step = `$edmJson`.
        result = abap_false.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD member.
    DATA(out) = convert( raw = raw type = type ).
    IF is_record( raw ) = abap_false.
      DATA(more) = nested( raw = raw key = key ).
    ENDIF.
    DATA(content) = COND string( WHEN out-attribute IS INITIAL THEN out-element ) && more-element.
    result-element = |<{ tag }|
                  && COND string( WHEN out-attribute IS NOT INITIAL THEN ` ` && out-attribute )
                  && COND string( WHEN content IS INITIAL THEN `/>` ELSE |>{ content }</{ close }>| ).
    result-json = |{ js( key ) }:{ out-json }| && COND string( WHEN more-json IS NOT INITIAL THEN `,` && more-json ).
  ENDMETHOD.


  METHOD nested.
    LOOP AT children( raw ) INTO DATA(child).
      IF substring( val = child-step len = 1 ) <> `@`.
        CONTINUE.
      ENDIF.
      SPLIT substring( val = child-step off = 1 ) AT `#` INTO DATA(written) DATA(qualifier).
      DATA(name) = spelled( written ).
      line = child-line.
      IF name IS INITIAL.
        fail( |unknown annotation @{ written }| ).
      ENDIF.
      DATA(out) = member( tag   = |Annotation Term="{ name }"|
                               && COND string( WHEN qualifier IS NOT INITIAL THEN | Qualifier="{ qualifier }"| )
                          close = `Annotation`
                          key   = |{ key }@{ name }| && COND string( WHEN qualifier IS NOT INITIAL THEN |#{ qualifier }| )
                          raw   = child
                          type  = definitions[ name = name ]-type ).
      result-element = result-element && out-element.
      result-json = result-json && COND string( WHEN result-json IS NOT INITIAL THEN `,` ) && out-json.
    ENDLOOP.
  ENDMETHOD.


  METHOD convert.
    line = raw-line.
    DATA(is_list) = abap_false.
    LOOP AT children( raw ) INTO DATA(child).
      IF substring( val = child-step len = 1 ) = `@`.
        CONTINUE.
      ENDIF.
      IF raw-kind IS NOT INITIAL.
        fail( |{ child-step } is set beside a value| ).
      ENDIF.
      CASE child-step.
        WHEN `$value`.
          result = convert( raw = child type = type ).
          RETURN.
        WHEN `$edmJson`.
          result = edm_json( child ).
          RETURN.
        WHEN OTHERS.
          is_list = xsdbool( is_list = abap_true OR child-step CP `[*` ).
      ENDCASE.
    ENDLOOP.
    IF raw-kind IS NOT INITIAL.
      result = constant( raw = raw type = type ).
    ELSEIF is_list = abap_true.
      result = list( raw = raw type = type ).
    ELSE.
      result = record( raw = raw type = type ).
    ENDIF.
  ENDMETHOD.


  METHOD list.
    DATA elements TYPE string.
    DATA parts TYPE string_table.
    DATA(is_any) = xsdbool( type = any OR type = `Edm.PrimitiveType` ).
    DATA(is_flags) = xsdbool( VALUE string( types[ name = type ]-kind OPTIONAL ) = `F` ).
    IF is_any = abap_false AND is_flags = abap_false AND type NP `*#*`.
      fail( `one value is wanted here, not a list` ).
    ENDIF.
    DATA(item_type) = COND string( WHEN is_any = abap_true OR is_flags = abap_true THEN type
                                   ELSE substring( val = type len = strlen( type ) - 1 ) ).
    LOOP AT children( raw ) INTO DATA(child).
      IF child-step CP `@*`.
        " an annotation on the list, see member
        CONTINUE.
      ELSEIF child-step NP `[*`.
        fail( |{ child-step } is set beside a list| ).
      ENDIF.
      DATA(out) = convert( raw = child type = item_type ).
      IF is_flags = abap_true.
        elements = elements && COND string( WHEN elements IS NOT INITIAL THEN ` ` ) && |{ type }/{ child-text }|.
        APPEND child-text TO parts.
      ELSE.
        elements = elements && out-element.
        APPEND out-json TO parts.
      ENDIF.
    ENDLOOP.
    IF is_flags = abap_true.
      result = simple( name = `EnumMember` text = elements json = js( concat_lines_of( table = parts sep = `,` ) ) ).
    ELSE.
      result-element = |<Collection>{ elements }</Collection>|.
      result-json = |[{ concat_lines_of( table = parts sep = `,` ) }]|.
    ENDIF.
  ENDMETHOD.


  METHOD record.
    DATA parts TYPE string_table.
    DATA content TYPE string.
    DATA(kids) = children( raw ).
    DATA(is_any) = xsdbool( type = any OR type = `Edm.PrimitiveType` ).
    DATA(actual) = COND string( WHEN type = `UI.DataFieldAbstract` THEN `UI.DataField` WHEN is_any = abap_false THEN type ).
    READ TABLE kids INTO DATA(kid) WITH KEY step = `$Type`.
    IF sy-subrc = 0.
      actual = kid-text.
      DATA(kind) = VALUE string( types[ name = actual ]-kind DEFAULT `?` ).
      IF kind = `?` OR kind = `E` OR kind = `F` OR ( is_any = abap_false AND is_a( type = actual base = type ) = abap_false ).
        fail( |$Type '{ actual }' does not fit here| ).
      ENDIF.
    ENDIF.
    IF actual IS NOT INITIAL.
      READ TABLE types INTO DATA(definition) WITH KEY name = actual.
      IF sy-subrc <> 0 OR definition-kind = `E` OR definition-kind = `F`.
        fail( COND #( WHEN type CP `*#*` THEN `a list is wanted: [ ... ]` ELSE `one value is wanted here, not { ... }` ) ).
      ENDIF.
      IF definition-kind = `A`.
        DATA(choices) = ``.
        LOOP AT types INTO DATA(other) WHERE kind = ``.
          IF is_a( type = other-name base = actual ).
            choices = choices && COND string( WHEN choices IS NOT INITIAL THEN `, ` ) && other-name.
          ENDIF.
        ENDLOOP.
        fail( |write $Type, one of { choices }| ).
      ENDIF.
    ENDIF.

    LOOP AT kids INTO kid.
      IF kid-step = `$Type` OR substring( val = kid-step len = 1 ) = `@`.
        CONTINUE.
      ENDIF.
      line = kid-line.
      DATA(wanted) = COND string( WHEN actual IS INITIAL THEN any ELSE property_type( type = actual property = kid-step ) ).
      IF wanted IS INITIAL.
        fail( |{ kid-step } is no property of { actual }: { property_names( actual ) }| ).
      ENDIF.
      IF kid-step = `Action` AND kid-kind = zcl_acap_annotation=>kind-text
          AND ( actual = `UI.DataFieldForAction` OR actual = `UI.DataFieldWithAction` ).
        check_action( kid-text ).
      ENDIF.
      DATA(out) = member( tag   = |PropertyValue Property="{ attr( kid-step ) }"|
                          close = `PropertyValue`
                          key   = kid-step
                          raw   = kid
                          type  = wanted ).
      content = content && out-element.
      APPEND out-json TO parts.
    ENDLOOP.
    out = nested( raw ).
    content = content && out-element.
    IF out-json IS NOT INITIAL.
      APPEND out-json TO parts.
    ENDIF.

    result-element = |<Record{ COND string( WHEN actual IS NOT INITIAL THEN | Type="{ actual }"| ) }|
                  && COND string( WHEN content IS INITIAL THEN `/>` ELSE |>{ content }</Record>| ).
    " JSON names the type only where it is not the declared one
    IF actual <> type AND actual IS NOT INITIAL.
      SPLIT actual AT `.` INTO DATA(alias) DATA(type_name).
      INSERT |"@type":"https://sap.github.io/odata-vocabularies/vocabularies/{ alias }.json#com.sap.vocabularies.{ alias }.v1.{ type_name }"|
        INTO parts INDEX 1.
    ENDIF.
    result-json = |\{{ concat_lines_of( table = parts sep = `,` ) }\}|.
  ENDMETHOD.


  METHOD check_action.
    FIND PCRE `^(\w+)\.(?:EntityContainer/)?(\w+)` IN name SUBMATCHES DATA(namespace) DATA(action).
    IF sy-subrc <> 0.
      fail( |write the action with the service: '{ service-name }.{ name }'| ).
    ENDIF.
    IF namespace = service-name AND NOT line_exists( service-operations[ name = action ] ).
      fail( |the service has no action { action }| ).
    ENDIF.
  ENDMETHOD.


  METHOD simple.
    result = VALUE #( attribute = |{ name }="{ attr( text ) }"|
                      element   = |<{ name }>{ escape( val = text format = cl_abap_format=>e_xml_text ) }</{ name }>|
                      json      = json ).
  ENDMETHOD.


  METHOD path_value.
    DATA(found) = path( text ).
    result = simple( name = `Path` text = found json = |\{"$Path":{ js( found ) }\}| ).
  ENDMETHOD.


  METHOD constant.
    DATA(definition) = VALUE #( types[ name = type ] OPTIONAL ).
    DATA(is_enum) = xsdbool( definition-kind = `E` OR definition-kind = `F` ).
    DATA(is_any) = xsdbool( type = any OR type = `Edm.PrimitiveType` ).
    IF raw-kind = zcl_acap_annotation=>kind-nothing.
      IF raw-text = `null`.
        result = VALUE #( element = `<Null/>` json = `null` ).
      ELSEIF definition IS NOT INITIAL AND is_enum = abap_false.
        result = record( raw = raw type = type ).
      ELSE.
        result = VALUE #( element = `<Collection/>` json = `[]` ).
      ENDIF.
      RETURN.
    ENDIF.
    IF type CP `*#*`.
      fail( `a list is wanted: [ ... ]` ).
    ENDIF.

    IF type = `Edm.PropertyPath` OR type = `Edm.NavigationPropertyPath` OR type = `Edm.AnnotationPath`.
      IF raw-kind <> zcl_acap_annotation=>kind-reference AND raw-kind <> zcl_acap_annotation=>kind-text.
        fail( `the name of a property, navigation property or annotation is wanted` ).
      ENDIF.
      DATA(kind) = substring( val = type off = 4 ).
      DATA(found) = path( text = raw-text kind = kind ).
      result = simple( name = kind text = found json = js( found ) ).
      RETURN.
    ENDIF.

    CASE raw-kind.
      WHEN zcl_acap_annotation=>kind-expression.
        result = expression( raw-text ).
        RETURN.
      WHEN zcl_acap_annotation=>kind-reference.
        IF definition IS NOT INITIAL AND is_enum = abap_false.
          fail( |write a record: \{ { COND string( WHEN type CP `UI.DataField*` THEN |Value: { raw-text }| ELSE `...` ) } \}| ).
        ENDIF.
        result = path_value( raw-text ).
        RETURN.
    ENDCASE.

    IF is_enum = abap_true.
      IF raw-kind <> zcl_acap_annotation=>kind-symbol OR NOT ` ` && definition-members && ` ` CS | { raw-text } |.
        fail( |'{ raw-text }' is none of #{ replace( val = definition-members sub = ` ` with = `, #` occ = 0 ) }| ).
      ENDIF.
      result = simple( name = `EnumMember` text = |{ type }/{ raw-text }| json = js( raw-text ) ).
      RETURN.
    ENDIF.
    IF definition IS NOT INITIAL.
      fail( `a record is wanted: { ... }` ).
    ENDIF.

    DATA(as_number) = xsdbool( matches( val = raw-text pcre = `-?[0-9]+(?:\.[0-9]+)?` ) ).
    CASE raw-kind.
      WHEN zcl_acap_annotation=>kind-boolean.
        IF type = `Edm.Boolean` OR is_any = abap_true.
          result = simple( name = `Bool` text = raw-text json = raw-text ).
          RETURN.
        ENDIF.
      WHEN zcl_acap_annotation=>kind-number.
        IF is_any = abap_true.
          result = simple( name = COND #( WHEN raw-text CS `.` THEN `Decimal` ELSE `Int` ) text = raw-text json = raw-text ).
          RETURN.
        ENDIF.
      WHEN OTHERS.
        IF type = `Edm.String` OR is_any = abap_true.
          result = simple( name = `String` text = raw-text json = js( raw-text ) ).
          RETURN.
        ENDIF.
    ENDCASE.
    CASE type.
      WHEN `Edm.Decimal` OR `Edm.Double` OR `Edm.Byte` OR `Edm.Int16` OR `Edm.Int32` OR `Edm.Int64`.
        IF as_number = abap_true.
          result = simple( name = SWITCH #( type WHEN `Edm.Decimal` THEN `Decimal` WHEN `Edm.Double` THEN `Float` ELSE `Int` )
                           text = raw-text
                           json = raw-text ).
          RETURN.
        ENDIF.
      WHEN `Edm.Date` OR `Edm.DateTimeOffset` OR `Edm.Duration`.
        IF raw-kind = zcl_acap_annotation=>kind-text.
          result = simple( name = substring( val = type off = 4 ) text = raw-text json = js( raw-text ) ).
          RETURN.
        ENDIF.
    ENDCASE.
    fail( |'{ raw-text }' does not fit: { SWITCH string( type WHEN `Edm.Stream` THEN `the name of a stream property`
                                                             ELSE substring( val = type off = 4 ) ) } is wanted| ).
  ENDMETHOD.


  METHOD path.
    DATA done TYPE string_table.
    DATA(head) = text.
    DATA(tail) = ``.
    DATA(sign) = find( val = text sub = `@` ).
    IF sign >= 0.
      head = substring( val = text len = sign ).
      tail = substring( val = text off = sign ).
      IF to_lower( tail ) CP `@ui.*` AND spelled( substring( val = tail off = 1 ) ) IS INITIAL.
        fail( |unknown annotation { tail }| ).
      ENDIF.
    ELSEIF kind = `AnnotationPath`.
      fail( |'{ text }' names no annotation; write '@UI.<Term>' or '<Navigation>/@UI.<Term>'| ).
    ENDIF.
    head = replace( val = head sub = `.` with = `/` occ = 0 ).
    DATA(slash) = COND string( WHEN head CP `*/` THEN `/` ).
    head = condense( val = head del = `/` ).
    IF head CP `$self/*`.
      head = substring( val = head off = 6 ).
    ENDIF.
    IF head IS INITIAL.
      result = tail.
      RETURN.
    ENDIF.

    SPLIT head AT `/` INTO TABLE DATA(steps).
    DATA(current) = entity_name.
    IF operation IS NOT INITIAL.
      IF line_exists( operation-params[ name = steps[ 1 ] ] ) AND lines( steps ) = 1.
        result = head && slash && tail.
        RETURN.
      ENDIF.
      " as CAP: in is the entity the operation is bound to
      IF steps[ 1 ] <> `in` OR operation-entity IS INITIAL.
        fail( |{ operation-name } has no parameter { steps[ 1 ] }| ).
      ENDIF.
      APPEND steps[ 1 ] TO done.
      DELETE steps INDEX 1.
      current = operation-entity.
    ENDIF.
    IF current IS INITIAL.
      fail( |{ text }: a service has no properties| ).
    ENDIF.

    DATA(is_property) = abap_false.
    LOOP AT steps INTO DATA(step).
      DATA(lower) = to_lower( step ).
      DATA(name) = ``.
      IF is_property = abap_false.
        DATA(entity) = service-entities[ name = current ].
        DATA(fields) = VALUE zif_acap_model=>ty_fields( ( LINES OF entity-fields ) ( LINES OF entity-streams ) ).
        " the capitals only matter where a property and an association differ in nothing else: status and Status
        DATA(exact) = xsdbool( line_exists( fields[ prop = step ] ) ).
        IF exact = abap_false.
          LOOP AT VALUE zif_acap_model=>ty_compositions( ( LINES OF entity-associations ) ( LINES OF entity-collections ) ) INTO DATA(link).
            IF to_lower( link-name ) = lower.
              name = link-name.
              current = link-target.
            ENDIF.
          ENDLOOP.
        ENDIF.
        IF name IS INITIAL.
          is_property = abap_true.
          LOOP AT fields INTO DATA(field).
            IF to_lower( field-prop ) = lower.
              name = field-prop.
            ENDIF.
          ENDLOOP.
          IF step = `$count` AND done IS NOT INITIAL.
            name = step.
          ENDIF.
        ENDIF.
      ENDIF.
      IF name IS INITIAL.
        fail( |{ current } has no { step }| ).
      ENDIF.
      APPEND name TO done.
    ENDLOOP.
    IF kind = `PropertyPath` AND is_property = abap_false OR kind = `NavigationPropertyPath` AND is_property = abap_true.
      fail( |{ text } is { COND string( WHEN is_property = abap_true THEN `a property, not` ELSE `not a property but` ) } a navigation property| ).
    ENDIF.
    result = concat_lines_of( table = done sep = `/` ) && slash && tail.
  ENDMETHOD.


  METHOD edm_json.
    DATA arguments TYPE ty_outs.
    line = raw-line.
    IF raw-kind IS NOT INITIAL.
      result = constant( raw = raw type = any ).
      RETURN.
    ENDIF.
    DATA(kids) = children( raw ).
    READ TABLE kids INTO DATA(kid) INDEX 1.
    IF sy-subrc = 0 AND kid-step CP `[*`.
      LOOP AT kids INTO kid.
        APPEND edm_json( kid ) TO arguments.
      ENDLOOP.
      result = collection( arguments ).
      RETURN.
    ENDIF.
    DATA(function) = VALUE string( kids[ step = `$Function` ]-text OPTIONAL ).
    DELETE kids WHERE step = `$Function`.
    READ TABLE kids INTO kid INDEX 1.
    DATA(name) = COND string( WHEN strlen( kid-step ) > 1 THEN substring( val = kid-step off = 1 ) ).
    IF name = `Path` AND kid-text IS NOT INITIAL.
      result = path_value( kid-text ).
      RETURN.
    ENDIF.
    IF lines( kids ) <> 1 OR NOT ` And Or Not Eq Ne Gt Ge Lt Le Has In Neg Add Sub Mul Div DivBy Mod If Apply ` CS | { name } |
        OR ( name = `Apply` AND function IS INITIAL ).
      fail( |$edmJson does not take { kid-step } here| ).
    ENDIF.
    DATA(operands) = children( kid ).
    IF VALUE string( operands[ 1 ]-step OPTIONAL ) CP `[*`.
      LOOP AT operands INTO DATA(operand).
        APPEND edm_json( operand ) TO arguments.
      ENDLOOP.
    ELSE.
      APPEND edm_json( kid ) TO arguments.
    ENDIF.
    result = call( name = name arguments = arguments function = function ).
  ENDMETHOD.


  METHOD collection.
    result = VALUE #(
      element = |<Collection>{ concat_lines_of( VALUE string_table( FOR value IN values ( value-element ) ) ) }</Collection>|
      json    = |[{ concat_lines_of( table = VALUE string_table( FOR value IN values ( value-json ) ) sep = `,` ) }]| ).
  ENDMETHOD.


  METHOD call.
    DATA parts TYPE string_table.
    LOOP AT arguments INTO DATA(argument).
      result-element = result-element && argument-element.
      APPEND argument-json TO parts.
    ENDLOOP.
    result-element = |<{ name }{ COND string( WHEN function IS NOT INITIAL THEN | Function="{ attr( function ) }"| ) }>|
                  && |{ result-element }</{ name }>|.
    DATA(json) = concat_lines_of( table = parts sep = `,` ).
    IF name <> `Not` AND name <> `Neg`.
      json = |[{ json }]|.
    ENDIF.
    result-json = |\{"${ name }":{ json }{ COND string( WHEN function IS NOT INITIAL THEN |,"$Function":{ js( function ) }| ) }\}|.
  ENDMETHOD.


  METHOD expression.
    CLEAR words.
    FIND ALL OCCURRENCES OF PCRE `'[^']*(?:''[^']*)*'|[0-9]+(?:\.[0-9]+)?|[A-Za-z_$][\w$]*(?:\.[\w$]+)*|<=|>=|<>|!=|==|\|\||[^\s]`
      IN text RESULTS DATA(found).
    LOOP AT found INTO DATA(hit).
      APPEND substring( val = text off = hit-offset len = hit-length ) TO words.
    ENDLOOP.
    at = 1.
    result = choice( ).
    IF at <= lines( words ).
      fail( |unexpected '{ peek( ) }' in ({ text })| ).
    ENDIF.
  ENDMETHOD.


  METHOD peek.
    result = VALUE #( words[ at ] OPTIONAL ).
    IF result NP `'*`.
      DATA(lower) = to_lower( result ).
      IF ` or and not is null in case when then else end true false ` CS | { lower } |.
        result = lower.
      ENDIF.
    ENDIF.
  ENDMETHOD.


  METHOD expect.
    IF peek( ) <> word.
      fail( |expected '{ word }' in the expression, not '{ peek( ) }'| ).
    ENDIF.
    at = at + 1.
  ENDMETHOD.


  METHOD choice.
    result = binary( 1 ).
    IF peek( ) = `?`.
      at = at + 1.
      DATA(yes) = choice( ).
      expect( `:` ).
      result = call( name = `If` arguments = VALUE #( ( result ) ( yes ) ( choice( ) ) ) ).
    ENDIF.
  ENDMETHOD.


  METHOD binary.
    IF level > 5.
      result = operand( ).
      RETURN.
    ENDIF.
    IF level = 3 AND peek( ) = `not`.
      at = at + 1.
      result = call( name = `Not` arguments = VALUE #( ( binary( 3 ) ) ) ).
      RETURN.
    ENDIF.
    result = binary( level + 1 ).
    DO.
      DATA(sign) = peek( ).
      DATA(name) = SWITCH string( level
        WHEN 1 THEN COND #( WHEN sign = `or` THEN `Or` )
        WHEN 2 THEN COND #( WHEN sign = `and` THEN `And` )
        WHEN 3 THEN SWITCH #( sign WHEN `=` OR `==` OR `is` THEN `Eq` WHEN `!=` OR `<>` THEN `Ne` WHEN `<` THEN `Lt` WHEN `<=` THEN `Le`
                                   WHEN `>` THEN `Gt` WHEN `>=` THEN `Ge` WHEN `in` THEN `In` )
        WHEN 4 THEN SWITCH #( sign WHEN `+` THEN `Add` WHEN `-` THEN `Sub` WHEN `||` THEN `Apply` )
        WHEN 5 THEN SWITCH #( sign WHEN `*` THEN `Mul` WHEN `/` THEN `DivBy` ) ).
      IF name IS INITIAL.
        EXIT.
      ENDIF.
      at = at + 1.
      IF sign = `is`.
        IF peek( ) = `not`.
          at = at + 1.
          name = `Ne`.
        ENDIF.
        IF peek( ) <> `null`.
          fail( `write is null or is not null` ).
        ENDIF.
      ENDIF.
      IF sign = `in`.
        DATA(options) = arguments( ).
        DATA(right) = collection( options ).
      ELSE.
        right = binary( level + 1 ).
      ENDIF.
      result = call( name      = name
                     arguments = VALUE #( ( result ) ( right ) )
                     function  = COND #( WHEN name = `Apply` THEN `odata.concat` ) ).
    ENDDO.
  ENDMETHOD.


  METHOD operand.
    DATA(word) = peek( ).
    at = at + 1.
    CASE word.
      WHEN ``.
        fail( `the expression is not complete` ).
      WHEN `(`.
        result = choice( ).
        expect( `)` ).
      WHEN `-`.
        DATA(number) = peek( ).
        IF matches( val = number pcre = `[0-9]+(?:\.[0-9]+)?` ).
          words[ at ] = `-` && number.
          result = operand( ).
        ELSE.
          result = call( name = `Neg` arguments = VALUE #( ( operand( ) ) ) ).
        ENDIF.
      WHEN `true` OR `false`.
        result = simple( name = `Bool` text = word json = word ).
      WHEN `null`.
        result = VALUE #( element = `<Null/>` json = `null` ).
      WHEN `:`.
        " as CAP writes the entity an operation is bound to: (:in.status = 'A')
        result = operand( ).
      WHEN `case`.
        result = when_then( ).
      WHEN OTHERS.
        IF word CP `'*`.
          word = replace( val = substring( val = word off = 1 len = strlen( word ) - 2 ) sub = `''` with = `'` occ = 0 ).
          result = simple( name = `String` text = word json = js( word ) ).
        ELSEIF matches( val = word pcre = `-?[0-9]+(?:\.[0-9]+)?` ).
          result = simple( name = COND #( WHEN word CS `.` THEN `Decimal` ELSE `Int` ) text = word json = word ).
        ELSEIF NOT matches( val = word pcre = `[A-Za-z_$][\w$]*(?:\.[\w$]+)*` ).
          fail( |unexpected '{ word }' in the expression| ).
        ELSEIF peek( ) = `(`.
          result = call( name = `Apply` arguments = arguments( ) function = `odata.` && word ).
        ELSE.
          result = path_value( word ).
        ENDIF.
    ENDCASE.
  ENDMETHOD.


  METHOD when_then.
    expect( `when` ).
    DATA(condition) = choice( ).
    expect( `then` ).
    DATA(yes) = choice( ).
    DATA(no) = VALUE ty_out( element = `<Null/>` json = `null` ).
    CASE peek( ).
      WHEN `when`.
        no = when_then( ).
      WHEN `else`.
        at = at + 1.
        no = choice( ).
        expect( `end` ).
      WHEN OTHERS.
        expect( `end` ).
    ENDCASE.
    result = call( name = `If` arguments = VALUE #( ( condition ) ( yes ) ( no ) ) ).
  ENDMETHOD.


  METHOD arguments.
    expect( `(` ).
    WHILE peek( ) <> `)`.
      APPEND choice( ) TO result.
      IF peek( ) <> `)`.
        expect( `,` ).
      ENDIF.
    ENDWHILE.
    at = at + 1.
  ENDMETHOD.

ENDCLASS.
