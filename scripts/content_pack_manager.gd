extends Node

signal pack_status_changed(pack_id: String, status: String, detail: String)

const MANIFEST_PATH := "res://content/2gb/manifest.json"
const INSTALL_ROOT := "user://content_packs"
const DOWNLOAD_ROOT := "user://content_downloads"
const BUFFER_SIZE := 65536

var manifest: Dictionary = {}
var active_requests: Dictionary = {}

func _ready() -> void:
    _load_manifest()
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(INSTALL_ROOT))
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DOWNLOAD_ROOT))

func _load_manifest() -> void:
    if not FileAccess.file_exists(MANIFEST_PATH):
        push_warning("NEXT CITY content manifest is missing.")
        return
    var file := FileAccess.open(MANIFEST_PATH, FileAccess.READ)
    if file == null:
        push_error("Cannot open NEXT CITY content manifest.")
        return
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    file.close()
    if typeof(parsed) != TYPE_DICTIONARY:
        push_error("NEXT CITY content manifest is not a JSON object.")
        return
    manifest = parsed
    var packs: Variant = manifest.get("packs", [])
    if typeof(packs) != TYPE_ARRAY:
        push_error("NEXT CITY content manifest has an invalid packs list.")
        manifest.clear()
        return
    print("NEXT CITY content manager ready: %d planned packs, target %d bytes." % [
        packs.size(), int(manifest.get("target_installed_content_bytes", 0))
    ])

func get_pack_catalog() -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for entry in manifest.get("packs", []):
        if typeof(entry) == TYPE_DICTIONARY:
            result.append(entry.duplicate(true))
    return result

func is_pack_installed(pack_id: String) -> bool:
    if not _valid_pack_id(pack_id):
        return false
    var marker := INSTALL_ROOT.path_join(pack_id).path_join("installed.json")
    return FileAccess.file_exists(marker)

func download_pack(pack_id: String) -> void:
    if not _valid_pack_id(pack_id):
        pack_status_changed.emit(pack_id, "error", "Invalid pack ID.")
        return
    if active_requests.has(pack_id):
        pack_status_changed.emit(pack_id, "busy", "This pack is already downloading.")
        return
    var pack := _find_pack(pack_id)
    if pack.is_empty():
        pack_status_changed.emit(pack_id, "error", "Pack is not listed in the manifest.")
        return
    var url := str(pack.get("url", ""))
    var expected_hash := str(pack.get("sha256", "")).to_lower()
    if url.is_empty() or expected_hash.length() != 64:
        pack_status_changed.emit(pack_id, "unavailable", "Pack files are not published yet; no download URL or SHA-256 is registered.")
        return

    var request := HTTPRequest.new()
    request.timeout = 900.0
    request.download_file = ProjectSettings.globalize_path(DOWNLOAD_ROOT.path_join(pack_id + ".zip"))
    add_child(request)
    active_requests[pack_id] = {"request": request, "pack": pack}
    request.request_completed.connect(_on_download_completed.bind(pack_id))
    var error := request.request(url)
    if error != OK:
        _finish_request(pack_id)
        pack_status_changed.emit(pack_id, "error", "Could not start download (error %d)." % error)
        return
    pack_status_changed.emit(pack_id, "downloading", "Downloading content pack.")

func _on_download_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray, pack_id: String) -> void:
    if not active_requests.has(pack_id):
        return
    if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
        _finish_request(pack_id)
        pack_status_changed.emit(pack_id, "error", "Download failed (network %d, HTTP %d)." % [result, response_code])
        return

    var entry: Dictionary = active_requests[pack_id]
    var pack: Dictionary = entry["pack"]
    var archive_path := DOWNLOAD_ROOT.path_join(pack_id + ".zip")
    var actual_hash := _sha256_file(archive_path)
    var expected_hash := str(pack.get("sha256", "")).to_lower()
    if actual_hash.is_empty() or actual_hash != expected_hash:
        DirAccess.remove_absolute(ProjectSettings.globalize_path(archive_path))
        _finish_request(pack_id)
        pack_status_changed.emit(pack_id, "error", "SHA-256 verification failed; archive discarded.")
        return

    var install_path := INSTALL_ROOT.path_join(pack_id)
    var temp_path := INSTALL_ROOT.path_join(pack_id + ".staging")
    _remove_tree(temp_path)
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(temp_path))
    var reader := ZIPReader.new()
    var open_error := reader.open(ProjectSettings.globalize_path(archive_path))
    if open_error != OK:
        _remove_tree(temp_path)
        _finish_request(pack_id)
        pack_status_changed.emit(pack_id, "error", "Downloaded archive is not a valid ZIP.")
        return

    var extraction_ok := true
    var extracted_bytes := 0
    var max_uncompressed_bytes := int(pack.get("max_uncompressed_bytes", int(pack.get("target_bytes", 0)) * 2))
    if max_uncompressed_bytes <= 0:
        max_uncompressed_bytes = 500000000
    for member in reader.get_files():
        var relative_path := str(member)
        if relative_path.begins_with("/") or relative_path.contains("..") or relative_path.contains("\\"):
            extraction_ok = false
            break
        var file_bytes: PackedByteArray = reader.read_file(relative_path) if not relative_path.ends_with("/") else PackedByteArray()
        extracted_bytes += file_bytes.size()
        if extracted_bytes > max_uncompressed_bytes:
            extraction_ok = false
            break
        var destination := temp_path.path_join(relative_path)
        if relative_path.ends_with("/"):
            DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(destination))
            continue
        DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(destination.get_base_dir()))
        var output := FileAccess.open(destination, FileAccess.WRITE)
        if output == null:
            extraction_ok = false
            break
        output.store_buffer(file_bytes)
        output.close()
    reader.close()

    if not extraction_ok:
        _remove_tree(temp_path)
        _finish_request(pack_id)
        pack_status_changed.emit(pack_id, "error", "Archive extraction failed or contained an unsafe path.")
        return

    var marker := FileAccess.open(temp_path.path_join("installed.json"), FileAccess.WRITE)
    if marker == null:
        _remove_tree(temp_path)
        _finish_request(pack_id)
        pack_status_changed.emit(pack_id, "error", "Could not write installation marker.")
        return
    marker.store_string(JSON.stringify({"id": pack_id, "sha256": actual_hash, "installed_unix": Time.get_unix_time_from_system()}))
    marker.close()
    var backup_path := INSTALL_ROOT.path_join(pack_id + ".backup")
    _remove_tree(backup_path)
    var install_absolute := ProjectSettings.globalize_path(install_path)
    var backup_absolute := ProjectSettings.globalize_path(backup_path)
    var staging_absolute := ProjectSettings.globalize_path(temp_path)
    var had_previous := DirAccess.dir_exists_absolute(install_absolute)
    var backup_error := OK
    if had_previous:
        backup_error = DirAccess.rename_absolute(install_absolute, backup_absolute)
    var rename_error := backup_error
    if rename_error == OK:
        rename_error = DirAccess.rename_absolute(staging_absolute, install_absolute)
    if rename_error != OK:
        if had_previous and DirAccess.dir_exists_absolute(backup_absolute):
            DirAccess.rename_absolute(backup_absolute, install_absolute)
        _remove_tree(temp_path)
        pack_status_changed.emit(pack_id, "error", "Could not finalize pack; previous installation was preserved.")
    else:
        _remove_tree(backup_path)
        pack_status_changed.emit(pack_id, "installed", "Pack downloaded, verified and installed (%d bytes)." % extracted_bytes)
    DirAccess.remove_absolute(ProjectSettings.globalize_path(archive_path))
    _finish_request(pack_id)

func _sha256_file(path: String) -> String:
    var absolute := ProjectSettings.globalize_path(path)
    var file := FileAccess.open(absolute, FileAccess.READ)
    if file == null:
        return ""
    var context := HashingContext.new()
    if context.start(HashingContext.HASH_SHA256) != OK:
        file.close()
        return ""
    while not file.eof_reached():
        var chunk := file.get_buffer(BUFFER_SIZE)
        if chunk.is_empty():
            break
        context.update(chunk)
    file.close()
    return context.finish().hex_encode()

func _find_pack(pack_id: String) -> Dictionary:
    for entry in manifest.get("packs", []):
        if typeof(entry) == TYPE_DICTIONARY and str(entry.get("id", "")) == pack_id:
            return entry
    return {}

func _valid_pack_id(pack_id: String) -> bool:
    return not pack_id.is_empty() and pack_id.is_valid_filename() and not pack_id.contains("..")

func _finish_request(pack_id: String) -> void:
    if not active_requests.has(pack_id):
        return
    var entry: Dictionary = active_requests[pack_id]
    var request: HTTPRequest = entry["request"]
    active_requests.erase(pack_id)
    request.queue_free()

func _remove_tree(path: String) -> void:
    var absolute := ProjectSettings.globalize_path(path)
    if not DirAccess.dir_exists_absolute(absolute):
        return
    var directory := DirAccess.open(path)
    if directory == null:
        return
    directory.list_dir_begin()
    var child := directory.get_next()
    while not child.is_empty():
        if child != "." and child != "..":
            var child_path := path.path_join(child)
            if directory.current_is_dir():
                _remove_tree(child_path)
            else:
                DirAccess.remove_absolute(ProjectSettings.globalize_path(child_path))
        child = directory.get_next()
    directory.list_dir_end()
    DirAccess.remove_absolute(absolute)
