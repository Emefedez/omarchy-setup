<!-- lmdeck:auto 136 tools 73df0fc9fd9d1e52 -->
# rea

Call with call_tool(name, arguments). Names below are the full tool names.

## address

- mcp__rea__address_name(address?: string, document?: string): Resolve the primary analyzed name at a code or data address
- mcp__rea__address_to_file_offset(address: string, document?: string): Map one provider-normalized virtual address to its original nonnegative file offset

## analyze

- mcp__rea__analyze_function(procedure: string): Build a dossier for one native function identified by symbol or provider-returned address
- mcp__rea__analyze_javascript_application(format?: string, input_path: string): Reconstruct one local ASAR or extracted JavaScript application as an inline application graph without executing it
- mcp__rea__analyze_swift_types(category?: string, pattern?: string): Categorize analyzed procedure names into Swift classes, structs, enums, protocols, extensions, and other symbols
- mcp__rea__analyze_web_bundle(allowed_origins?: array, cdp_endpoint: string, fetch_source_maps?: boolean, include_accessibility_text?: boolean, include_console_text?: boolean, include_json_body_shapes?: boolean, include_script_sources?: boolean, include_storage_fingerprints?: boolean, include_storage_keys?: boolean, include_websocket_shapes?: boolean, observation_ms?: integer, target_id: string): Capture JavaScript source from one selected CDP page and statically derive a chunk graph, route and endpoint candidates, vendor fingerprints…

## annotate

- mcp__rea__annotate_native_function(comment?: string, inline_comment?: string, name?: string, procedure: string): Atomically update one function name and/or entry comments, read them back, and return a refreshed complete function dossier

## batch

- mcp__rea__batch_decompile(addresses?: array): Decompile each explicit procedure symbol or address concurrently

## binary

- mcp__rea__binary_overview(): Return native-binary metadata, every segment with its length, and exhaustive procedure/string counts
- mcp__rea__binary_session(expected_catalog_digest?: string, expected_package_version?: string, expected_server_path?: string): Report the complete current target, provider, capability availability, client-feature, analysis, and server-identity status without starting…

## build

- mcp__rea__build_call_path(functions: array, goal: object, start: object): Build every shortest direct-callee path inline from complete analyze_function Evidence records using exact canonical addresses
- mcp__rea__build_reconstruction_obligation_ledger(evidence_bundle: object, manifest: object, reviewed_obligations: array): Generate the complete deterministic ReconstructionObligationLedger from an authenticated Evidence bundle, reviewed obligations, and an expli…

## capture

- mcp__rea__capture_browser_scenario(actions: array, browser: any, capture?: object, environment?: object, secrets?: array, start_url: object, storage?: object): Run a controlled browser scenario when passive observation cannot exercise the application
- mcp__rea__capture_electron_scenario(actions?: array, application_path: string, application_root?: string, args?: array, executable_path: string): Use this for a provider-owned Electron run when passive CDP or Inspector observation cannot exercise application behavior
- mcp__rea__capture_native_ui_scenario(accessibility?: boolean, max_nodes?: integer, pid: integer, screenshot?: boolean, steps: array, window_id: integer): Run selected-element press, increment/decrement scroll, AXValue text entry and bounded wait steps in one exact native app window
- mcp__rea__capture_process_scenario(arguments?: array, environment?: object, events?: array, executable: string, filesystem_observation_paths?: array, idle_timeout_ms?: integer, limits?: object, normalization?: object, settle_ms?: integer, terminal?: object, timeout_ms?: integer, working_directory?: string): Run one caller-selected command under a PTY and return process capture Evidence with residual unknowns
- mcp__rea__capture_web_screenshot(allowed_origins?: array, cdp_endpoint: string, target_id: string): Capture the current visible viewport of one configured page as an inline, content-addressed PNG artifact

## close

- mcp__rea__close_binary(overwrite?: boolean, snapshot_path?: string): Optionally write a provider-neutral analysis snapshot atomically to the caller-supplied path, then close the active target and every provide…

## comment

- mcp__rea__comment(address?: string, document?: string): Read the regular analysis comment at an address, defaulting to the current cursor

## compare

- mcp__rea__compare_application_versions(left: any, left_native_observations?: array, right: any, right_native_observations?: array): Compare two authenticated JavaScript Application Graph versions supplied as inline Evidence or exact same-session retained references
- mcp__rea__compare_artifacts(left: object, right: object): Compare complete artifact inventories by logical occurrence path, content identity, metadata, and graph relations
- mcp__rea__compare_bundles(left_bundle_path: string, record_pairs?: array, right_bundle_path: string): Compare two canonical Evidence bundles by exact record membership, explicit one-to-one observation pairs, and complete residual-unknown revi…
- mcp__rea__compare_functions(left: object, right: object): Compare two explicit sets of analyze_function Evidence across identity, exact provider text, calls, references, strings, and address-normali…
- mcp__rea__compare_javascript_export_shapes(left: any, left_export_name: string, left_module_path: string, right: any, right_export_name: string, right_module_path: string): Compare static return shapes for one exact module/export selector on each authenticated JavaScript Application Graph supplied as inline Evid…
- mcp__rea__compare_managed_members(left: object, right: object): Compare two authenticated inspect_managed_members Evidence records using unique-only tiers: exact CIL/signature, exact declared type, name, …
- mcp__rea__compare_process_captures(left: object, max_capture_age_ms?: integer, right: object, trace_spec?: object): Compare two compatible process capture observations across terminal, interaction, lifecycle, process, filesystem, command-shim, HTTP, and We…
- mcp__rea__compare_source_to_bundle(application: any, reference: object): Compare a cryptographically committed HistoricalSourceGraph with authenticated JavaScript Application Graph Evidence supplied inline or by e…
- mcp__rea__compare_web_captures(after?: object, after_scenario?: object, before?: object, before_scenario?: object, normalization?: object): Compare passive web captures by providing before and after, each with the complete inspect_web_page result in inspection and an optional com…
- mcp__rea__compare_web_screenshots(after: object, before: object, channel_threshold?: integer): Compare two self-verifying PNG screenshot artifacts with local pixel metrics

## correlate

- mcp__rea__correlate_static_and_runtime(mappings: array, runtime_comparisons: array, static_comparisons: array): Evaluate every explicit caller-declared hypothesis between exact static comparison findings and runtime comparison dimensions

## current

- mcp__rea__current_address(document?: string): Return Hopper's current cursor address for the selected document
- mcp__rea__current_document(): Return the document currently selected by REA's Hopper bridge.
- mcp__rea__current_procedure(document?: string): Return the analyzed procedure containing Hopper's current cursor

## decode

- mcp__rea__decode_interface_builder(max_connections?: integer, max_documents?: integer, max_objects?: integer): Decode compiled storyboard and nib archives inside the active Apple app bundle, including keyed property lists and NIBArchive object tables,…

## demangle

- mcp__rea__demangle_swift(symbols: array): Demangle an ordered list of single-line Swift symbols without requiring Hopper

## discover

- mcp__rea__discover_webmcp_tools(allowed_origins?: array, cdp_endpoint: string, observation_ms?: integer, target_id: string): Passively inventory every page-registered WebMCP tool and its complete structural input-schema summary using the experimental CDP WebMCP dom…

## evaluate

- mcp__rea__evaluate_reconstruction_coverage(boundary_id: string, coverage: object): Evaluate inline evidence-backed reconstruction coverage against one named boundary

## export

- mcp__rea__export_evidence_bundle(overwrite?: boolean, path: string): Atomically write the session's deterministic Evidence bundle to the requested local path
- mcp__rea__export_web_scripts(capture_path: string, output_directory: string): Export JavaScript bytes already retained in one local inspect_web_page or capture_browser_scenario JSON capture (normalized result or comple…

## extract

- mcp__rea__extract_artifact(): Extract all regular files from the active archive or application package into a fresh temporary directory chosen by REA
- mcp__rea__extract_firmware(max_depth?: integer, max_output_bytes?: integer, max_output_files?: integer, output_directory: string, path: string, range?: object): Extract caller-selected firmware bytes with Unblob 26.6.x (verified with 26.6.4) into an absent output directory

## find

- mcp__rea__find_changed_behavior(comparisons?: array): Aggregate validated process and artifact comparison Evidence
- mcp__rea__find_xrefs_to_name(name: string): Resolve an exact name against the bound provider's name inventory and return a resolved or unresolved result

## get

- mcp__rea__get_call_graph(address: string, direction?: string): Traverse the bound provider's caller or callee relationships from one symbol or address until the reachable graph is exhausted
- mcp__rea__get_evidence_bundle(): Return every Evidence record and residual unknown currently retained by this session as one inline bundle for direct inspection or follow-up…
- mcp__rea__get_navigation_context(document?: string): Return the selected document, current address, and containing/current procedure in one provider-neutral result
- mcp__rea__get_objc_classes(pattern?: string): Discover and deduplicate Objective-C class labels, optionally filtering by literal substring.
- mcp__rea__get_objc_protocols(): Discover and deduplicate Objective-C and Swift protocol labels.

## goto

- mcp__rea__goto_address(address: string, document?: string): Move Hopper's GUI cursor to a hexadecimal address and return the resolved address

## import

- mcp__rea__import_evidence_bundle(path: string): Read the JSON bundle at the supplied local path, validate every Evidence ID and canonical manifest, then atomically merge it
- mcp__rea__import_managed_reconstruction(decompiler: object, methods: array, notes?: array, static_members: object): Import decompiler-produced managed reconstruction against authenticated inspect_managed_members Evidence

## inline

- mcp__rea__inline_comment(address?: string, document?: string): Read the inline instruction comment at an address, defaulting to the current cursor

## inspect

- mcp__rea__inspect_address_context(address: string, document?: string): Inspect one explicit reproducible address for its analyzed name, containing procedure, regular and inline comments, and matching bookmarks
- mcp__rea__inspect_android_class(class_name: string, path: string): Inspect one exact Android class's parsed methods, fields and inner classes, including synthetic members
- mcp__rea__inspect_android_method(class_name: string, method_name: string, overload_index?: integer, path: string): Decompile one Android method with smali fallback
- mcp__rea__inspect_android_package(path: string): Inspect a local APK's package, SDK and permission declarations, decoded manifest and class/resource counts
- mcp__rea__inspect_artifact(integrity_policy?: string): Inspect an active archive or application package in one call
- mcp__rea__inspect_asset_catalog(limit?: integer, offset?: integer): Inspect compiled Assets.car metadata in an active Apple app bundle
- mcp__rea__inspect_binary_layout(path: string): Inspect an explicit local binary without launching it as a host process
- mcp__rea__inspect_evm_interface(encoding: string, path: string): Inspect an explicit local flat EVM bytecode carrier and infer dispatch selectors, argument strings and mutability without executing the targ…
- mcp__rea__inspect_firmware_regions(path: string): Inspect signature candidates in a local firmware file with Binwalk 3.1.x (verified with 3.1.0)
- mcp__rea__inspect_keyed_archive(limit?: integer, offset?: integer, path?: string, root?: string): Inspect one Foundation NSKeyedArchiver plist in the active app bundle as original object-table nodes, class descriptors, named roots, and UI…
- mcp__rea__inspect_macho(): Inspect Mach-O slices, load commands, imports, exports, dependencies, build metadata, segments, sections, permissions, and exact command pro…
- mcp__rea__inspect_managed_artifact(path?: string): Open and classify an explicit managed PE/CLI path, or inspect the active managed target, then inventory exact assembly/module identity, targ…
- mcp__rea__inspect_managed_members(path?: string): Inspect PE/CLI metadata members, signatures, raw CIL hashes, decoded-instruction-tuple hashes, separately reported exception regions, call e…
- mcp__rea__inspect_managed_native_boundaries(path?: string): Inspect PE/CLI ModuleRef, ImplMap/PInvoke declarations, CLI native-header indicators, and non-IL method implementation flags without loading…
- mcp__rea__inspect_native_api(procedure: string): Analyze a native API boundary in one function identified by symbol or provider-returned address
- mcp__rea__inspect_native_data_type(address?: string, document?: string, type?: string): Inspect one recovered type by exact database category path or defined typed data address
- mcp__rea__inspect_native_dispatch_metadata(max_records?: integer): Inspect the bound provider's name inventory for Objective-C class/method symbols and Swift mangled symbols, returning at most max_records de…
- mcp__rea__inspect_native_instruction(address: string, document?: string): Inspect one exact instruction address: decoded bytes, mnemonic, ordered operand tokens, flow and typed references
- mcp__rea__inspect_native_load_image(): Verify the provider's loaded DOS MZ or explicitly selected COM image against its immutable target snapshot: complete original/modified sourc…
- mcp__rea__inspect_plist(path?: string): Parse Info.plist from the active artifact by default, or pass any local plist path
- mcp__rea__inspect_recorded_crash(include_debugger_context?: boolean, path: string): Inspect a supplied Linux ELF64 amd64 little-endian core without launching its target or attaching to any live PID
- mcp__rea__inspect_signature(): Inspect the active artifact's code-signing identity, hashes, authorities, requirements, entitlements, hardened-runtime state, and exact comm…
- mcp__rea__inspect_web_event_listeners(allowed_origins?: array, cdp_endpoint: string, selector: string, target_id: string): Inspect listeners registered directly on the first main-document CSS match in one selected CDP page
- mcp__rea__inspect_web_network_capture(capture_path: string, format: string, record_ordinals?: array, sensitive_values?: array): Inspect retained local HAR 1.2 or native mitmproxy capture records without contacting recorded URLs

## list

- mcp__rea__list_architectures(): List thin or universal Mach-O slices with offsets, sizes, alignment, explicit coverage, and native-tool provenance.
- mcp__rea__list_bookmarks(document?: string): List every bookmark in the selected Hopper document as address and name pairs
- mcp__rea__list_browser_targets(allowed_origins?: array, cdp_endpoint: string): List page targets exposed by the selected loopback Chrome DevTools Protocol endpoint
- mcp__rea__list_documents(): List provider program or document identities
- mcp__rea__list_electron_targets(cdp_endpoint: string): List every Electron file:// page target from a selected loopback CDP endpoint
- mcp__rea__list_javascript_runtime_targets(inspector_endpoint: string): List every eligible Node/Electron V8 Inspector target from an explicit literal-loopback endpoint
- mcp__rea__list_names(address?: string, document?: string): List every analyzed memory and external symbol as address/value pairs
- mcp__rea__list_procedures(document?: string): List every analyzed procedure as address/value pairs after provider analysis
- mcp__rea__list_segments(document?: string): List segments or memory blocks using exclusive end addresses
- mcp__rea__list_strings(address?: string, document?: string): List every provider-defined string, or filter to one address, as address/value pairs
- mcp__rea__list_unknowns(domain?: string, severity?: string, status?: string): List every current residual-unknown head in deterministic ID order, with optional exact status, severity, and domain filters

## next

- mcp__rea__next_address(address?: string, document?: string): Return the next analyzed object address after an explicit address or current cursor

## observe

- mcp__rea__observe_javascript_runtime(inspector_endpoint: string, observation_ms?: integer, runtime_kind?: string, target_id: string): Attach passively to one Node/Electron V8 Inspector target by supplying its loopback Inspector endpoint and target ID
- mcp__rea__observe_native_calls(argument_registers?: integer, arguments?: array, backtrace_frames?: integer, breakpoints: array, duration_ms?: integer, environment?: object, max_events?: integer, working_directory?: string): Launch the active Mach-O as an owned process under LLDB and record each entry into caller-selected functions or Objective-C methods: thread,…
- mcp__rea__observe_native_ui(accessibility?: boolean, max_nodes?: integer, pid: integer, screenshot?: boolean, window_id: integer): Observe an already-running native app by PID and window ID, bound to the active Mach-O target
- mcp__rea__observe_web_execution(allowed_origins?: array, cdp_endpoint: string, observation_ms?: integer, target_id: string): Instrument one selected CDP page for a finite, externally driven precise coverage window
- mcp__rea__observe_web_session(allowed_origins?: array, cdp_endpoint: string, observation_ms?: integer, target_id: string): Arm a CDP observation window of the requested duration while the user operates the page

## open

- mcp__rea__open_binary(format?: string, path: string, provider_id?: any, snapshot_path?: string): Open a local executable, application bundle, archive, JavaScript, source map, plist, or analysis database after validation

## prev

- mcp__rea__prev_address(address?: string, document?: string): Return the previous analyzed instruction start before an explicit address or current cursor

## procedure

- mcp__rea__procedure_address(document?: string, procedure: string): Resolve an unambiguous procedure symbol name or provider-normalized address to its canonical entry address
- mcp__rea__procedure_assembly(document?: string, procedure: string): Return assembly for one analyzed procedure identified by symbol or hexadecimal address
- mcp__rea__procedure_callees(document?: string, procedure: string): Return the provider's resolved direct callees for one procedure identified by symbol or address
- mcp__rea__procedure_callers(document?: string, procedure: string): Return the provider's resolved direct callers for one procedure identified by symbol or address
- mcp__rea__procedure_info(document?: string, procedure: string): Return provider metadata for one procedure identified by symbol or address: entrypoint, signature, locals, size, block count, and complete i…
- mcp__rea__procedure_pseudo_code(document?: string, procedure: string): Decompile one analyzed procedure by symbol name or provider-normalized address
- mcp__rea__procedure_references(direction?: string, document?: string, procedure: string): Return every raw incoming or outgoing reference edge for one procedure

## project

- mcp__rea__project_android_application_graph(inventory_evidence: array): Project authenticated APK inventory_artifact Evidence into an execution-free Android application inventory
- mcp__rea__project_apple_application_graph(inventory_evidence: array): Project authenticated IPA, macOS .app directory, ZIP, or DMG inventory Evidence into an execution-free Apple application inventory

## read

- mcp__rea__read_bytes(address: string, document?: string, length?: integer): Read analyzed bytes from one provider-normalized virtual address
- mcp__rea__read_function_instructions(document?: string, procedure: string): Return every raw instruction for one analyzed procedure

## reconcile

- mcp__rea__reconcile_javascript_runtime(runtime_observations: array, static_layers: array): Reconcile verified static JavaScript application graphs with existing passive web/Electron CDP, passive V8 Inspector, or provider-owned acti…

## record

- mcp__rea__record_unknown(contradicting_evidence_ids?: array, domain: string, question: string, recommended_probes: array, relationships: array, required_authority: any, required_confidence: string, required_environment: any, severity: string, supporting_evidence_ids?: array): Create one deterministic residual unknown and immutable mutation evidence

## recover

- mcp__rea__recover_javascript_sources(extraction_mode?: string, output_directory: string, path: string, rewrite_level?: string): Recover readable modules from one local UTF-8 JavaScript script/bundle into an absent directory, using caller-supplied Wakaru 1.13.0 on Linu…

## resolve

- mcp__rea__resolve_containing_procedure(address: string, document?: string): Resolve an arbitrary address, including an interior instruction or exact external entry, to its provider-analyzed containing procedure
- mcp__rea__resolve_native_call_targets(address: string, document?: string): Resolve one explicit static call site using typed provider call references

## search

- mcp__rea__search_android_classes(path: string, query: string): Search complete decompiler class names in an explicit local APK by case-sensitive substring
- mcp__rea__search_procedures(case_sensitive?: boolean, document?: string, mode?: string, pattern: string): Search every analyzed procedure name using literal matching by default or regex when requested
- mcp__rea__search_strings(case_sensitive?: boolean, document?: string, mode?: string, pattern: string): Search every analyzed string using literal matching by default or regex when requested

## set

- mcp__rea__set_address_name(address: string, document?: string, name: string): Assign an analyst name to one hexadecimal address and report Hopper's boolean result
- mcp__rea__set_addresses_names(document?: string, names: object): Assign analyst names to multiple addresses in one call and return per-address success booleans
- mcp__rea__set_bookmark(address: string, document?: string, name?: string): Create or replace a bookmark at a hexadecimal address and report success
- mcp__rea__set_comment(address: string, comment: string, document?: string): Write a regular analysis comment at a hexadecimal address and return whether readback matched
- mcp__rea__set_current_document(document: string): Select an already-open Hopper document by exact document name
- mcp__rea__set_inline_comment(address: string, comment: string, document?: string): Write an inline instruction comment at a hexadecimal address and return whether readback matched

## trace

- mcp__rea__trace_android_references(class_name: string, method_name?: string, path: string): Trace incoming static references to an exact Android class or unique method
- mcp__rea__trace_application_feature(application: any, direction?: string, native_observations?: array, seed: any): Trace a typed literal seed through every reachable part of an authenticated JavaScript Application Graph supplied as inline Evidence or exac…
- mcp__rea__trace_call_path(direction?: string, goal?: string, start: string): Trace direct callers or callees from one exact procedure address until the graph is exhausted or the optional goal is reached
- mcp__rea__trace_dylib_resolution(architecture?: string, roots?: array): Trace how dyld would resolve each Mach-O dylib load for the active Mach-O, or for every executable in the active .app bundle (the main app, …
- mcp__rea__trace_feature(case_sensitive?: boolean, query: string): Trace a literal feature query through every matching string and procedure, their xrefs, and truthful containing-procedure resolution
- mcp__rea__trace_javascript_semantics(application: any, query: object): Trace static JavaScript data-flow, direct call/return, and closure relations from inline application Evidence or an exact same-session retai…
- mcp__rea__trace_native_ui_action(action: string, max_depth?: integer, max_edges?: integer, max_nodes?: integer): Trace one unique compiled UI action, object ID, native symbol or exact function address through authored connections, encoded or symbolized …
- mcp__rea__trace_native_values(limit?: integer, max_call_sites?: integer, max_depth?: integer, max_edges?: integer, max_functions?: integer, max_nodes?: integer, offset?: integer, procedure: string): Trace a bounded static dependency graph from one explicit native procedure
- mcp__rea__trace_web_module_imports(import_map?: object, importer_url?: string, manifest_path: string, script_index: integer): Trace one exported website script's outgoing native ES imports/re-exports, using exact URL and optional selected import-map context
- mcp__rea__trace_web_source_location(generated_position: object, manifest_path: string, script_index: integer, source_map: object): Trace one generated position in an exported website script through an explicitly paired local source map

## unset

- mcp__rea__unset_bookmark(address: string, document?: string): Remove the bookmark at a hexadecimal address and return whether it is absent

## update

- mcp__rea__update_unknown(contradicting_evidence_ids: array, expected_revision: integer, recommended_probes: array, relationships: array, required_authority: any, required_confidence: string, required_environment: any, resolution: any, severity: string, status: string, supporting_evidence_ids: array, unknown_id: string): Append one immutable full-state revision and mutation evidence

## verify

- mcp__rea__verify_managed_native_boundaries(managed_boundaries: object, native_observations: array): Verify managed P/Invoke/native-boundary declarations against authenticated native export or function Evidence without executing managed code…
- mcp__rea__verify_reconstruction(specification: object): Verify a finite typed behavioral and structural specification against a canonical Evidence bundle
- mcp__rea__verify_unknown_resolution(unknown_id: string): Revalidate the current residual-unknown head against live bundled evidence, exact authority/confidence/environment requirements, and revisio…

## xrefs

- mcp__rea__xrefs(address?: string, document?: string): Return analyzed references to a code or data address
