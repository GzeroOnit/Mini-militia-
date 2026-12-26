// Called on the editor thread only. No game-project values are written.
{
    extern bool harbor_under_pressure();
    const uint64_t tick = OS::get_singleton()->get_ticks_msec();
    if (tick - harbor_last_poll >= 1500 && EditorSettings::get_singleton()) {
        harbor_last_poll = tick;
        const int profile = EDITOR_GET("interface/ipad/performance");
        const bool busy = EditorFileSystem::get_singleton()->is_scanning();
        const bool game = InProcessGameWindow::get_singleton() && InProcessGameWindow::get_singleton()->is_running();
        const bool recently_warned = last_memory_warning_msec && tick - last_memory_warning_msec < 30000;
        const bool pressure = recently_warned || harbor_under_pressure();
        const bool slow = pressure || profile == 0 || (profile == 1 && busy);
        if (!game) Engine::get_singleton()->set_max_fps(slow ? 30 : 60);
        if (pressure && !recently_warned) {
            EditorResourcePreview::get_singleton()->clear_memory_cache();
            last_memory_warning_msec = tick;
        }
        const int seconds = EDITOR_GET("interface/ipad/recovery_interval_seconds");
        if (seconds > 0 && !busy && !game && tick - harbor_last_recovery >= uint64_t(seconds) * 1000) {
            harbor_last_recovery = tick;
            Node *scene = editor_data.get_edited_scene_root();
            if (scene && is_scene_unsaved(editor_data.get_edited_scene()) && !Engine::get_singleton()->is_recovery_mode_hint()) {
                Ref<PackedScene> snapshot;
                snapshot.instantiate();
                if (snapshot->pack(scene) == OK) {
                    const String folder = OS::get_singleton()->get_system_dir(OS::SYSTEM_DIR_DOCUMENTS).path_join("Recovery");
                    const String key = ProjectSettings::get_singleton()->get_resource_path() + "/" + scene->get_scene_file_path();
                    const String name = scene->get_scene_file_path().get_file().get_basename() + "-" + key.md5_text().left(12);
                    const String recovery_path = folder.path_join(name + ".tscn");
                    const String temp = folder.path_join(name + ".writing.tscn");
                    if (DirAccess::make_dir_recursive_absolute(folder) != OK ||
                        ResourceSaver::save(snapshot, temp, ResourceSaver::FLAG_OMIT_EDITOR_PROPERTIES) != OK ||
                        DirAccess::rename_absolute(temp, recovery_path) != OK) {
                        WARN_PRINT("Harbor could not write the recovery scene. Check free space in Files.");
                    }
                }
            }
        }
    }
}
