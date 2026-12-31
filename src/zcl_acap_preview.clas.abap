"! Fiori elements preview of the entities of ACAP services, as the preview of a service binding offers it for RAP.
"! A list report with object pages, generated from the declaration; for development, not a deployed app:
"! app->subtree( path    = `/preview`
"!               handler = NEW zcl_acap_preview( systems = VALUE #( ( `DEV` ) ) )->add( path = `/projects` service = service ) )
CLASS zcl_acap_preview DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES zif_axp_handler.

    "! Where an ABAP system serves UI5. sap-ui-cachebuster is a placeholder that UI5 replaces
    CONSTANTS system_ui5 TYPE string VALUE `/sap/public/bc/ui5_ui5/1/resources/sap-ui-cachebuster/`.

    "! In systems: the preview runs everywhere, in productive systems too. Meant for demos; list your systems instead
    CONSTANTS every_system TYPE string VALUE `*`.

    "! systems: the IDs of the systems that have the preview (SY-SYSID); all others answer 404, so a productive system
    "! is safe without doing anything. No released API tells whether a system or client is productive. * is every system.
    "! ui5: the folder of the UI5 resources, ending with /
    METHODS constructor
      IMPORTING systems TYPE string_table
                ui5     TYPE string DEFAULT system_ui5.

    "! Offers the entities of a service. path: where the same app mounts it (/projects, or / for the root)
    METHODS add
      IMPORTING path          TYPE string
                service       TYPE REF TO zcl_acap_service
      RETURNING VALUE(result) TYPE REF TO zcl_acap_preview.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_mounted,
        path    TYPE string,
        service TYPE REF TO zcl_acap_service,
      END OF ty_mounted,
      "! An object page. name: unique in the app; path: from the entity set over compositions; via: the composition
      BEGIN OF ty_page,
        name    TYPE string,
        parent  TYPE string,
        via     TYPE string,
        entity  TYPE string,
        path    TYPE string,
        pattern TYPE string,
      END OF ty_page,
      ty_pages TYPE STANDARD TABLE OF ty_page WITH EMPTY KEY.

    CONSTANTS:
      "! Object pages below each other
      max_depth  TYPE i VALUE 3,
      line_items TYPE string VALUE `@com.sap.vocabularies.UI.v1.LineItem`.

    DATA systems TYPE string_table.
    DATA ui5 TYPE string.
    DATA mounted TYPE STANDARD TABLE OF ty_mounted WITH EMPTY KEY.

    METHODS model_of
      IMPORTING service       TYPE REF TO zcl_acap_service
      RETURNING VALUE(result) TYPE zif_acap_model=>ty_service
      RAISING   zcx_axp_http_error.
    "! A list report needs an entity set
    METHODS is_offered
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE abap_bool.
    METHODS app_id
      IMPORTING service       TYPE zif_acap_model=>ty_service
                entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE string.

    "! The list of all previews. root: the path of the HTTP service; own: that of the preview below it
    METHODS index_html
      IMPORTING root          TYPE string
                own           TYPE string
                query         TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_axp_http_error.
    "! One entity in the list
    METHODS index_tile
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                link          TYPE string
      RETURNING VALUE(result) TYPE string.
    METHODS index_style
      RETURNING VALUE(result) TYPE string.
    METHODS html
      IMPORTING value         TYPE string
      RETURNING VALUE(result) TYPE string.
    METHODS flp_html
      IMPORTING id            TYPE string
                title         TYPE string
      RETURNING VALUE(result) TYPE string.
    METHODS cdm_json
      IMPORTING id            TYPE string
                title         TYPE string
      RETURNING VALUE(result) TYPE string.
    METHODS component_js
      IMPORTING id            TYPE string
      RETURNING VALUE(result) TYPE string.
    METHODS manifest_json
      IMPORTING id            TYPE string
                url           TYPE string
                service       TYPE zif_acap_model=>ty_service
                entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE string.
    "! The columns, groups and headers that the declaration, and so $metadata, does not have
    METHODS annotation_xml
      IMPORTING url           TYPE string
                service       TYPE zif_acap_model=>ty_service
                entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE string.
    METHODS annotations_of
      IMPORTING service       TYPE zif_acap_model=>ty_service
                entity        TYPE zif_acap_model=>ty_entity
                links         TYPE zif_acap_model=>ty_links OPTIONAL
      RETURNING VALUE(result) TYPE string.

    "! Whether the declaration of the entity has the term itself, so that $metadata has it
    METHODS declares
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                term          TYPE string
                qualifier     TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE abap_bool.

    "! The object page of an entity, followed by those of its compositions
    METHODS pages_of
      IMPORTING service       TYPE zif_acap_model=>ty_service
                page          TYPE ty_page
                trail         TYPE string_table OPTIONAL
      RETURNING VALUE(result) TYPE ty_pages.
    "! The rule of the SAP Fiori generator: AnalyticalTable for an entity that can be aggregated, TreeTable for a
    "! hierarchy, else empty, which is the responsive table. A list inside an object page is never analytical
    METHODS table_type
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                in_page       TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(result) TYPE string.
    "! The member of controlConfiguration that sets the type of a table; empty for the responsive table
    METHODS table_settings
      IMPORTING entity        TYPE zif_acap_model=>ty_entity
                via           TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE string.
    "! The first text that is no key, no code and no link to another entity; else the key
    METHODS title_field
      IMPORTING service       TYPE zif_acap_model=>ty_service
                entity        TYPE zif_acap_model=>ty_entity
      RETURNING VALUE(result) TYPE string.
    "! The properties to show; a text is left out, as Fiori elements shows it with its code.
    "! links: those of the composition a list belongs to, whose fields are the same in every row
    METHODS shown
      IMPORTING service       TYPE zif_acap_model=>ty_service
                entity        TYPE zif_acap_model=>ty_entity
                as_list       TYPE abap_bool
                links         TYPE zif_acap_model=>ty_links OPTIONAL
      RETURNING VALUE(result) TYPE string_table.
    METHODS data_fields
      IMPORTING props         TYPE string_table
      RETURNING VALUE(result) TYPE string.
    METHODS attr
      IMPORTING value         TYPE string
      RETURNING VALUE(result) TYPE string.
    METHODS js
      IMPORTING value         TYPE string
      RETURNING VALUE(result) TYPE string.
ENDCLASS.



CLASS zcl_acap_preview IMPLEMENTATION.

  METHOD constructor.
    me->systems = systems.
    me->ui5 = ui5.
  ENDMETHOD.


  METHOD add.
    " a service at the root (/) has no path of its own
    APPEND VALUE #( path = COND #( WHEN path <> `/` THEN path ) service = service ) TO mounted.
    result = me.
  ENDMETHOD.


  METHOD zif_axp_handler~handle.
    " as if it were not mounted
    IF NOT line_exists( systems[ table_line = sy-sysid ] ) AND NOT line_exists( systems[ table_line = every_system ] ).
      RAISE EXCEPTION zcx_axp_http_error=>not_found( ).
    ENDIF.
    IF req->get_method( ) <> `GET` AND req->get_method( ) <> `HEAD`.
      res->set( name = `allow` value = `GET, HEAD` ).
      RAISE EXCEPTION zcx_axp_http_error=>method_not_allowed( ).
    ENDIF.
    res->set( name = `cache-control` value = `no-cache` ).
    DATA(own) = req->get_base_url( ).
    " ~request_uri is the platform's full path; what comes before the preview is the path of the HTTP service
    DATA(root) = substring_before( val = substring_before( val = req->header( `~request_uri` ) && `?` sub = `?` ) && `/`
                                   sub = own && `/` ).
    DATA(path) = `/` && condense( val = req->get_path( ) del = `/` ).
    " the client is a number; nothing else of the query is passed on
    DATA(client) = req->query( `sap-client` ).
    DATA(query) = COND string( WHEN matches( val = client pcre = `[0-9]{3}` ) THEN |?sap-client={ client }| ).
    IF path = `/`.
      res->type( `text/html; charset=utf-8` )->send( index_html( root = root own = own query = query ) ).
      RETURN.
    ENDIF.

    LOOP AT mounted INTO DATA(mount).
      DATA(prefix) = mount-path && `/`.
      IF NOT path CP |{ prefix }*|.
        CONTINUE.
      ENDIF.
      SPLIT substring( val = path off = strlen( prefix ) ) AT `/` INTO DATA(name) DATA(file).
      DATA(service) = model_of( mount-service ).
      READ TABLE service-entities INTO DATA(entity) WITH KEY name = name.
      IF sy-subrc <> 0 OR is_offered( entity ) = abap_false.
        CONTINUE.
      ENDIF.
      DATA(url) = root && mount-path && `/`.
      DATA(id) = app_id( service = service entity = entity ).
      DATA(title) = COND string( WHEN entity-title IS INITIAL THEN entity-name ELSE |{ entity-title } ({ entity-name })| ).
      CASE file.
        WHEN ``.
          res->redirect( |{ root }{ own }{ mount-path }/{ entity-name }/flp.html{ query }| ).
        WHEN `flp.html`.
          " a mistake in an annotation is shown here; the page itself would only say that $metadata failed
          TRY.
              zcl_acap_vocabulary=>terms_of( service ).
            CATCH zcx_acap_declaration INTO DATA(error).
              RAISE EXCEPTION zcx_axp_http_error=>internal( message = error->get_text( ) ).
          ENDTRY.
          res->type( `text/html; charset=utf-8` )->send( flp_html( id = id title = title ) ).
        WHEN `cdm.json`.
          res->type( `application/json; charset=utf-8` )->send( cdm_json( id = id title = title ) ).
        WHEN `Component.js`.
          res->type( `text/javascript; charset=utf-8` )->send( component_js( id ) ).
        WHEN `manifest.json`.
          res->type( `application/json; charset=utf-8` )->send( manifest_json( id = id url = url service = service entity = entity ) ).
        WHEN `annotation.xml`.
          res->type( `application/xml; charset=utf-8` )->send( annotation_xml( url = url service = service entity = entity ) ).
        WHEN `i18n/i18n.properties`.
          res->type( `text/plain; charset=utf-8` )->send(
            |appTitle={ replace( val = title sub = `\` with = `\\` occ = 0 ) }\nappDescription={ service-name }\n| ).
        WHEN OTHERS.
          RAISE EXCEPTION zcx_axp_http_error=>not_found( ).
      ENDCASE.
      RETURN.
    ENDLOOP.
    RAISE EXCEPTION zcx_axp_http_error=>not_found( message = `There is no preview of this entity` ).
  ENDMETHOD.


  METHOD model_of.
    TRY.
        result = service->get_model( ).
      CATCH zcx_acap_declaration INTO DATA(error).
        RAISE EXCEPTION zcx_axp_http_error=>internal( message = error->get_text( ) ).
    ENDTRY.
  ENDMETHOD.


  METHOD is_offered.
    result = xsdbool( entity-internal = abap_false AND entity-singleton = abap_false ).
  ENDMETHOD.


  METHOD app_id.
    " user interface settings are kept per app
    result = |acap.preview.{ service-name }.{ entity-name }|.
  ENDMETHOD.


  METHOD index_html.
    LOOP AT mounted INTO DATA(mount).
      DATA(service) = model_of( mount-service ).
      DATA(metadata) = |{ root }{ mount-path }/$metadata{ query }|.
      result = result
            && |<section><header><h2>{ html( service-name ) }</h2><code>{ html( mount-path ) }</code>|
            && |<a href="{ escape( val = metadata format = cl_abap_format=>e_html_attr ) }">$metadata</a></header><ul>|.
      LOOP AT service-entities INTO DATA(entity).
        IF is_offered( entity ) = abap_true.
          result = result && index_tile( entity = entity
                                         link   = |{ root }{ own }{ mount-path }/{ entity-name }/flp.html{ query }| ).
        ENDIF.
      ENDLOOP.
      result = result && `</ul></section>`.
    ENDLOOP.
    result = `<!DOCTYPE html><html lang="en"><head><meta charset="UTF-8"/>`
          && `<meta name="viewport" content="width=device-width, initial-scale=1"/><title>Fiori elements preview</title>`
          && `<style>` && index_style( ) && `</style></head><body>`
          " one drawing for each table type
          && `<svg hidden width="0" height="0"><symbol id="list" viewBox="0 0 24 24"><path d="M3 5h18M3 12h18M3 19h18"/></symbol>`
          && `<symbol id="tree" viewBox="0 0 24 24"><path d="M3 5h12M9 12h12M9 19h12M5 5v14h4M5 12h4"/></symbol>`
          && `<symbol id="chart" viewBox="0 0 24 24"><path d="M3 21h18M6 21v-7M12 21V4M18 21V10"/></symbol></svg>`
          && |<div class="top"><div><h1>Fiori elements preview</h1><p>System { html( |{ sy-sysid }| ) }, for development only</p></div>|
          && `<input id="find" type="search" placeholder="Filter entities" aria-label="Filter entities" autocomplete="off"/></div>`
          && `<main>` && result && `<p id="none" hidden>No entity matches the filter.</p></main>`
          && `<script>var f=document.getElementById("find");f.addEventListener("input",function(){`
          && `var t=f.value.trim().toLowerCase(),any=false;document.querySelectorAll("section").forEach(function(s){var n=0;`
          && `s.querySelectorAll("li").forEach(function(l){l.hidden=l.textContent.toLowerCase().indexOf(t)<0;if(!l.hidden){n++;}});`
          && `s.hidden=!n;any=any||n>0;});document.getElementById("none").hidden=any;});</script></body></html>`.
  ENDMETHOD.


  METHOD index_tile.
    DATA(type) = table_type( entity ).
    DATA(icon) = SWITCH string( type WHEN `AnalyticalTable` THEN `chart` WHEN `TreeTable` THEN `tree` ELSE `list` ).
    DATA(kind) = SWITCH string( type
                   WHEN `AnalyticalTable`
                     THEN COND #( WHEN declares( entity = entity term = `UI.Chart` ) = abap_true
                                  THEN `Chart and analytical table` ELSE `Analytical table` )
                   WHEN `TreeTable` THEN `Tree table`
                   ELSE `Table` ).
    result = |<li><a href="{ escape( val = link format = cl_abap_format=>e_html_attr ) }">|
          && |<svg class="{ icon }" aria-hidden="true"><use href="#{ icon }"/></svg>|
          && |<strong>{ html( entity-name ) }</strong>|
          && COND string( WHEN entity-title IS NOT INITIAL THEN |<em>{ html( entity-title ) }</em>| )
          && |<span>{ kind }{ COND string( WHEN entity-draft-root IS NOT INITIAL THEN `, drafts` ) }</span></a></li>|.
  ENDMETHOD.


  METHOD index_style.
    " the colours of SAP Horizon, morning and evening
    result = `:root{color-scheme:light dark;--page:#f5f6f7;--tile:#fff;--text:#131e29;--soft:#556b82;--line:#d9d9d9;--link:#0064d9;`
          && `--tree:#256f3a;--chart:#7800a4}`
          && `@media(prefers-color-scheme:dark){:root{--page:#12171c;--tile:#1d232a;--text:#f5f6f7;--soft:#8396a8;--line:#3a4552;`
          && `--link:#4db1ff;--tree:#6dad1f;--chart:#c17bf7}}`
          && `*{box-sizing:border-box}[hidden]{display:none!important}`
          && `body{margin:0;background:var(--page);color:var(--text);font:14px/1.4 "72",system-ui,"Segoe UI",Arial,sans-serif}`
          && `.top{position:sticky;top:0;z-index:1;display:flex;flex-wrap:wrap;gap:12px 24px;align-items:center;justify-content:space-between;`
          && `padding:16px max(24px,calc(50% - 600px));background:var(--tile);border-bottom:1px solid var(--line)}`
          && `h1{margin:0;font-size:20px}.top p{margin:2px 0 0;color:var(--soft)}`
          && `input{width:280px;max-width:100%;padding:8px 12px;border:1px solid var(--soft);border-radius:8px;`
          && `background:var(--page);color:inherit;font:inherit}`
          && `main{max-width:1248px;margin:0 auto;padding:8px 24px 48px}`
          && `section>header{display:flex;flex-wrap:wrap;gap:4px 16px;align-items:baseline;margin:28px 0 12px}h2{margin:0;font-size:16px}`
          && `code{font:12px/1.4 "72Mono",ui-monospace,Consolas,monospace;color:var(--soft);overflow-wrap:anywhere}header a{color:var(--link)}`
          && `ul{display:grid;grid-template-columns:repeat(auto-fill,minmax(220px,1fr));gap:12px;margin:0;padding:0;list-style:none}`
          && `li a{display:flex;flex-direction:column;gap:2px;height:100%;min-height:136px;padding:16px;border:1px solid var(--line);`
          && `border-radius:12px;background:var(--tile);color:inherit;text-decoration:none}`
          && `li a:hover{border-color:var(--link)}a:focus-visible,input:focus-visible{outline:2px solid var(--link);outline-offset:2px}`
          && `li svg{width:24px;height:24px;margin-bottom:10px;fill:none;stroke:var(--link);stroke-width:2;stroke-linecap:round}`
          && `li svg.tree{stroke:var(--tree)}li svg.chart{stroke:var(--chart)}`
          && `strong{font-size:15px;overflow-wrap:anywhere}em{color:var(--soft);font-style:normal}li span{margin-top:auto;padding-top:8px;color:var(--soft);font-size:12px}`.
  ENDMETHOD.


  METHOD html.
    result = escape( val = value format = cl_abap_format=>e_html_text ).
  ENDMETHOD.


  METHOD flp_html.
    DATA(user) = js( |{ cl_abap_context_info=>get_user_technical_name( ) }| ).
    DATA(config) = `{"defaultRenderer":"fiori2",`
                && `"renderers":{"fiori2":{"componentData":{"config":{"enableSearch":false,"rootIntent":"app-preview"}}}},`
                && `"services":{"Container":{"adapter":{"config":{"userProfile":{"defaults":{"id":` && user && `,"fullName":` && user && `}},`
                && `"userProfilePersonalization":{"theme":"sap_horizon"}}}},`
                && `"CommonDataModel":{"adapter":{"config":{"ignoreSiteDataPersonalization":true,"siteDataUrl":"./cdm.json"}}}}}`.
    " LocalStorageConnector: views that a user saves stay in the browser
    result = |<!DOCTYPE html>\n<html>\n<head>\n<meta charset="UTF-8"/>\n|
          && |<meta name="viewport" content="width=device-width, initial-scale=1.0"/>\n|
          && |<meta name="sap.ushellConfig.crossPlatformDefaults" content="{ escape( val = config format = cl_abap_format=>e_html_attr ) }"/>\n|
          && |<title>{ escape( val = title format = cl_abap_format=>e_html_text ) }</title>\n|
          && |<script id="sap-ui-bootstrap" src="{ escape( val = ui5 format = cl_abap_format=>e_html_attr ) }sap/ushell/bootstrap/cdm.js"\n|
          && |  data-sap-ui-libs="sap.ui.core,sap.m,sap.fe.templates,sap.uxap" data-sap-ui-async="true" data-sap-ui-preload="async"\n|
          && |  data-sap-ui-flexibilityServices='[\{"connector":"LocalStorageConnector"\}]'\n|
          && |  data-sap-ui-resourceroots='\{"{ id }":"."\}'></script>\n|
          && |</head>\n<body class="sapUiBody"><div id="canvas"></div></body>\n</html>\n|.
  ENDMETHOD.


  METHOD cdm_json.
    DATA(text) = js( title ).
    result = `{"_version":"3.1.0","site":{"identification":{"namespace":"","title":` && text && `},"payload":{}},`
          && `"groups":{},"catalogs":{},"visualizations":{},"vizTypes":{},"pages":{},"menus":{},`
          && `"applications":{"` && id && `":{"sap.app":{"id":"` && id && `","title":` && text && `,"crossNavigation":{"inbounds":{"app-preview":{`
          && `"semanticObject":"app","action":"preview","title":` && text && `,"signature":{"parameters":{},"additionalParameters":"allowed"}}}}},`
          && `"sap.ui5":{"componentName":"` && id && `"},"sap.flp":{"type":"application"},`
          && `"sap.ui":{"technology":"UI5","deviceTypes":{"desktop":true,"tablet":true,"phone":true}},`
          && `"sap.platform.runtime":{"componentProperties":{"url":"./","asyncHints":{}}}}}}`.
  ENDMETHOD.


  METHOD component_js.
    result = |sap.ui.define(["sap/fe/core/AppComponent"], function (Component) \{\n  "use strict";\n|
          && |  return Component.extend("{ id }.Component", \{ metadata: \{ manifest: "json" \} \});\n\});\n|.
  ENDMETHOD.


  METHOD manifest_json.
    DATA navigation TYPE string_table.
    DATA settings TYPE string_table.
    DATA(list) = entity-name && `List`.
    DATA(routes) = |\{"pattern":":?query:","name":"{ list }","target":"{ list }"\}|.
    DATA(targets) = |"{ list }":\{"type":"Component","id":"{ list }","name":"sap.fe.templates.ListReport","options":\{"settings":\{|
                 && |"contextPath":"/{ entity-name }","initialLoad":"Enabled","variantManagement":"Page",|
                 " without it Fiori elements shows the chart alone
                 && COND string( WHEN entity-analytical = abap_true AND declares( entity = entity term = `UI.Chart` ) = abap_true
                                 THEN `"views":{"paths":[{"primary":[{"annotationPath":"com.sap.vocabularies.UI.v1.Chart"}],`
                                   && `"secondary":[{"annotationPath":"com.sap.vocabularies.UI.v1.LineItem"}],"defaultPath":"both"}]},` )
                 && |"navigation":\{"{ entity-name }":\{"detail":\{"route":"{ entity-name }ObjectPage"\}\}\},|
                 && |"controlConfiguration":\{{ table_settings( entity ) }\}\}\}\}|.
    DATA(pages) = pages_of( service = service
                            page    = VALUE #( name    = entity-name
                                               entity  = entity-name
                                               path    = |/{ entity-name }|
                                               pattern = |{ entity-name }(\{{ entity-name }Key\})| ) ).
    LOOP AT pages INTO DATA(page).
      CLEAR: navigation, settings.
      LOOP AT pages INTO DATA(child) WHERE parent = page-name.
        APPEND |"{ child-via }":\{"detail":\{"route":"{ child-name }ObjectPage"\}\}| TO navigation.
      ENDLOOP.
      LOOP AT service-entities[ name = page-entity ]-compositions INTO DATA(composition) WHERE many = abap_true.
        DATA(setting) = table_settings( entity = service-entities[ name = composition-target ] via = composition-name ).
        IF setting IS NOT INITIAL.
          APPEND setting TO settings.
        ENDIF.
      ENDLOOP.
      routes = routes && |,\{"pattern":"{ page-pattern }:?query:","name":"{ page-name }ObjectPage","target":"{ page-name }ObjectPage"\}|.
      targets = targets
             && |,"{ page-name }ObjectPage":\{"type":"Component","id":"{ page-name }ObjectPage","name":"sap.fe.templates.ObjectPage",|
             && |"options":\{"settings":\{"contextPath":"{ page-path }","editableHeaderContent":false,|
             && |"navigation":\{{ concat_lines_of( table = navigation sep = `,` ) }\},|
             && |"controlConfiguration":\{{ concat_lines_of( table = settings sep = `,` ) }\}\}\}\}|.
    ENDLOOP.
    " no minUI5Version: the preview runs with the UI5 of the system
    result = `{"_version":"1.65.0","sap.app":{"id":"` && id && `","type":"application",`
          && `"i18n":{"bundleUrl":"i18n/i18n.properties","supportedLocales":[""],"fallbackLocale":""},`
          && `"applicationVersion":{"version":"0.0.1"},"title":"{{appTitle}}","description":"{{appDescription}}","dataSources":{`
          && `"mainService":{"uri":` && js( url ) && `,"type":"OData","settings":{"odataVersion":"4.0","annotations":["preview"]}},`
          && `"preview":{"uri":"annotation.xml","type":"ODataAnnotation","settings":{"localUri":"annotation.xml"}}}},`
          && `"sap.ui":{"technology":"UI5"},"sap.ui5":{"flexEnabled":true,"dependencies":{"libs":{"sap.fe.templates":{}}},`
          && `"models":{"":{"dataSource":"mainService","preload":true,`
          && `"settings":{"operationMode":"Server","autoExpandSelect":true,"earlyRequests":true}}},`
          && `"routing":{"config":{},"routes":[` && routes && `],"targets":{` && targets && `}}},`
          && `"sap.fiori":{"registrationIds":[],"archeType":"` && COND string( WHEN entity-analytical = abap_true THEN `analytical` ELSE `transactional` )
          && `"}}`.
  ENDMETHOD.


  METHOD pages_of.
    APPEND page TO result.
    DATA(on_way) = trail.
    APPEND page-entity TO on_way.
    IF lines( on_way ) >= max_depth.
      RETURN.
    ENDIF.
    LOOP AT service-entities[ name = page-entity ]-compositions INTO DATA(composition) WHERE many = abap_true.
      IF line_exists( on_way[ table_line = composition-target ] ).
        CONTINUE.
      ENDIF.
      DATA(name) = |{ page-name }_{ composition-name }|.
      APPEND LINES OF pages_of( service = service
                                trail   = on_way
                                page    = VALUE #( name    = name
                                                   parent  = page-name
                                                   via     = composition-name
                                                   entity  = composition-target
                                                   path    = |{ page-path }/{ composition-name }|
                                                   pattern = |{ page-pattern }/{ composition-name }(\{{ name }Key\})| ) ) TO result.
    ENDLOOP.
  ENDMETHOD.


  METHOD table_type.
    IF entity-analytical = abap_true AND in_page = abap_false.
      result = `AnalyticalTable`.
    ELSEIF entity-hierarchy IS NOT INITIAL.
      result = `TreeTable`.
    ENDIF.
  ENDMETHOD.


  METHOD table_settings.
    DATA(type) = table_type( entity = entity in_page = xsdbool( via IS NOT INITIAL ) ).
    IF type IS INITIAL.
      RETURN.
    ENDIF.
    result = |"{ COND string( WHEN via IS NOT INITIAL THEN via && `/` ) }{ line_items }":\{"tableSettings":\{"type":"{ type }"|
          && COND string( WHEN type = `TreeTable` THEN |,"hierarchyQualifier":"{ entity-hierarchy-qualifier }"| )
          && `}}`.
  ENDMETHOD.


  METHOD title_field.
    DATA links TYPE string_table.
    LOOP AT entity-associations INTO DATA(association).
      LOOP AT association-links INTO DATA(link).
        APPEND link-parent_field TO links.
      ENDLOOP.
    ENDLOOP.
    LOOP AT service-entities INTO DATA(parent).
      LOOP AT parent-compositions INTO DATA(composition) WHERE target = entity-name.
        LOOP AT composition-links INTO link.
          APPEND link-child_field TO links.
        ENDLOOP.
      ENDLOOP.
    ENDLOOP.
    LOOP AT entity-fields INTO DATA(field) WHERE edm = `Edm.String` AND is_key = abap_false AND virtual = abap_false
                                             AND of_draft = abap_false AND text IS INITIAL AND values IS INITIAL.
      IF field-name = entity-created_by OR field-name = entity-changed_by OR field-value_list-entity IS NOT INITIAL
         OR line_exists( links[ table_line = field-name ] ) OR line_exists( entity-fields[ text = field-prop ] ).
        CONTINUE.
      ENDIF.
      result = field-prop.
      RETURN.
    ENDLOOP.
    result = entity-fields[ name = entity-keys[ 1 ] ]-prop.
  ENDMETHOD.


  METHOD shown.
    DATA(analytical) = xsdbool( as_list = abap_true AND links IS INITIAL AND entity-analytical = abap_true ).
    LOOP AT entity-fields INTO DATA(field) WHERE of_tree = abap_false AND of_draft = abap_false AND edm <> `Edm.Binary`.
      IF line_exists( entity-fields[ text = field-prop ] ).
        CONTINUE.
      ENDIF.
      IF analytical = abap_true AND ( field-virtual = abap_true OR field-type_kind = cl_abap_typedescr=>typekind_string ).
        CONTINUE.
      ENDIF.
      IF as_list = abap_true
         AND ( line_exists( links[ child_field = field-name ] ) OR field-edm = `Edm.Guid`
               OR field-name = entity-created_at OR field-name = entity-created_by
               OR field-name = entity-changed_at OR field-name = entity-changed_by ).
        CONTINUE.
      ENDIF.
      APPEND field-prop TO result.
    ENDLOOP.
    IF analytical = abap_false.
      LOOP AT entity-streams INTO DATA(stream).
        APPEND stream-prop TO result.
      ENDLOOP.
    ENDIF.
    " the first column of a tree carries the levels
    IF as_list = abap_true AND entity-hierarchy IS NOT INITIAL.
      DATA(first) = title_field( service = service entity = entity ).
      DELETE result WHERE table_line = first.
      INSERT first INTO result INDEX 1.
    ENDIF.
  ENDMETHOD.


  METHOD annotation_xml.
    DATA done TYPE string_table.
    DATA targets TYPE string.
    DATA links TYPE zif_acap_model=>ty_links.
    DATA(pages) = pages_of( service = service page = VALUE #( name = entity-name entity = entity-name ) ).
    LOOP AT pages INTO DATA(page).
      IF line_exists( done[ table_line = page-entity ] ).
        CONTINUE.
      ENDIF.
      APPEND page-entity TO done.
      CLEAR links.
      IF page-parent IS NOT INITIAL.
        DATA(parent) = service-entities[ name = pages[ name = page-parent ]-entity ].
        links = parent-compositions[ name = page-via ]-links.
      ENDIF.
      targets = targets && annotations_of( service = service entity = service-entities[ name = page-entity ] links = links ).
      " the lists of the deepest page and the entities of a composition of one have no page of their own
      LOOP AT service-entities[ name = page-entity ]-compositions INTO DATA(composition).
        IF line_exists( done[ table_line = composition-target ] ) OR line_exists( pages[ entity = composition-target ] ).
          CONTINUE.
        ENDIF.
        APPEND composition-target TO done.
        targets = targets && annotations_of( service = service
                                             entity  = service-entities[ name = composition-target ]
                                             links   = composition-links ).
      ENDLOOP.
    ENDLOOP.
    result = `<edmx:Edmx xmlns:edmx="http://docs.oasis-open.org/odata/ns/edmx" Version="4.0">`
          && `<edmx:Reference Uri="https://sap.github.io/odata-vocabularies/vocabularies/UI.xml">`
          && `<edmx:Include Alias="UI" Namespace="com.sap.vocabularies.UI.v1"/></edmx:Reference>`
          && |<edmx:Reference Uri="{ attr( url ) }$metadata"><edmx:Include Alias="SAP" Namespace="{ attr( service-name ) }"/></edmx:Reference>|
          && `<edmx:DataServices><Schema xmlns="http://docs.oasis-open.org/odata/ns/edm" Namespace="preview">`
          && targets && `</Schema></edmx:DataServices></edmx:Edmx>`.
  ENDMETHOD.


  METHOD annotations_of.
    DATA filters TYPE string.
    DATA totals TYPE string.
    DATA(type_name) = COND string( WHEN entity-title IS INITIAL THEN entity-name ELSE entity-title ).
    " a term of the declaration is not generated: this file would replace it
    IF declares( entity = entity term = `UI.HeaderInfo` ) = abap_false.
      result = |<Annotation Term="UI.HeaderInfo"><Record Type="UI.HeaderInfoType">|
            && |<PropertyValue Property="TypeName" String="{ attr( type_name ) }"/>|
            && |<PropertyValue Property="TypeNamePlural" String="{ entity-name }"/>|
            && |<PropertyValue Property="Title">{ data_fields( VALUE #( ( title_field( service = service entity = entity ) ) ) ) }</PropertyValue>|
            && |</Record></Annotation>|.
    ENDIF.
    IF declares( entity = entity term = `UI.LineItem` ) = abap_false.
      result = |{ result }<Annotation Term="UI.LineItem"><Collection>|
            && |{ data_fields( shown( service = service entity = entity as_list = abap_true links = links ) ) }</Collection></Annotation>|.
    ENDIF.
    IF declares( entity = entity term = `UI.FieldGroup` qualifier = `General` ) = abap_false.
      result = |{ result }<Annotation Term="UI.FieldGroup" Qualifier="General"><Record Type="UI.FieldGroupType"><PropertyValue Property="Data"><Collection>|
            && |{ data_fields( shown( service = service entity = entity as_list = abap_false ) ) }</Collection></PropertyValue></Record></Annotation>|.
    ENDIF.

    " filters: the codes with a text, a value help or fixed values
    LOOP AT entity-fields INTO DATA(field) WHERE virtual = abap_false AND of_draft = abap_false.
      IF field-text IS NOT INITIAL OR field-values IS NOT INITIAL OR field-value_list-entity IS NOT INITIAL.
        filters = |{ filters }<PropertyPath>{ field-prop }</PropertyPath>|.
      ENDIF.
    ENDLOOP.
    IF filters IS NOT INITIAL AND declares( entity = entity term = `UI.SelectionFields` ) = abap_false.
      result = result && |<Annotation Term="UI.SelectionFields"><Collection>{ filters }</Collection></Annotation>|.
    ENDIF.

    " an analytical table starts with the totals of all measures
    IF entity-analytical = abap_true AND links IS INITIAL AND declares( entity = entity term = `UI.PresentationVariant` ) = abap_false.
      LOOP AT entity-fields INTO field WHERE aggregate IS NOT INITIAL AND aggregate <> `unit`.
        totals = |{ totals }<PropertyPath>{ field-prop }</PropertyPath>|.
      ENDLOOP.
      result = result && |<Annotation Term="UI.PresentationVariant"><Record>|
            && |<PropertyValue Property="Total"><Collection>{ totals }</Collection></PropertyValue>|
            && |<PropertyValue Property="Visualizations"><Collection><AnnotationPath>@UI.LineItem</AnnotationPath></Collection></PropertyValue>|
            && |</Record></Annotation>|.
    ENDIF.

    DATA(facets) = |<Record Type="UI.ReferenceFacet"><PropertyValue Property="ID" String="General"/>|
                && |<PropertyValue Property="Label" String="General"/>|
                && |<PropertyValue Property="Target" AnnotationPath="@UI.FieldGroup#General"/></Record>|.
    LOOP AT entity-compositions INTO DATA(composition).
      DATA(target) = service-entities[ name = composition-target ].
      DATA(label) = COND string( WHEN composition-many = abap_true OR target-title IS INITIAL THEN composition-name ELSE target-title ).
      DATA(term) = COND string( WHEN composition-many = abap_true THEN `LineItem` ELSE `FieldGroup#General` ).
      facets = facets && |<Record Type="UI.ReferenceFacet"><PropertyValue Property="ID" String="{ composition-name }Facet"/>|
            && |<PropertyValue Property="Label" String="{ attr( label ) }"/>|
            && |<PropertyValue Property="Target" AnnotationPath="{ composition-name }/@UI.{ term }"/></Record>|.
    ENDLOOP.
    IF declares( entity = entity term = `UI.Facets` ) = abap_false.
      result = result && |<Annotation Term="UI.Facets"><Collection>{ facets }</Collection></Annotation>|.
    ENDIF.
    IF result IS NOT INITIAL.
      result = |<Annotations Target="SAP.{ entity-name }">{ result }</Annotations>|.
    ENDIF.
  ENDMETHOD.


  METHOD declares.
    result = xsdbool( line_exists( entity-annotations[ field = `` name = term qualifier = qualifier ] ) ).
  ENDMETHOD.


  METHOD data_fields.
    LOOP AT props INTO DATA(prop).
      result = |{ result }<Record Type="UI.DataField"><PropertyValue Property="Value" Path="{ prop }"/></Record>|.
    ENDLOOP.
  ENDMETHOD.


  METHOD attr.
    result = escape( val = value format = cl_abap_format=>e_xml_attr ).
  ENDMETHOD.


  METHOD js.
    result = |"{ escape( val = value format = cl_abap_format=>e_json_string ) }"|.
  ENDMETHOD.

ENDCLASS.
