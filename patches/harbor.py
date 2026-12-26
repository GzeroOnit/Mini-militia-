"""Small checked changes on top of the engine's per-platform patches."""
from pathlib import Path
import sys
import shutil

repo = Path(__file__).resolve().parent.parent
root = Path(sys.argv[1])

def replace(path, old, new):
    file = root / path
    text = file.read_text()
    if text.count(old) != 1:
        raise RuntimeError(f"Ambiguous anchor in {path}: {old!r}")
    file.write_text(text.replace(old, new))

for path in ("platform/ios/ios_crash_reporter.mm","platform/ios/ios_file_import.mm"):
    p = root/path
    p.write_text(p.read_text().replace("Podot","Harbor"))

# Editor data lives in Application Support. Only user projects and reports live in Documents.
settings = "editor/settings/editor_settings.cpp"
projects = 'OS::get_singleton()->get_system_dir(OS::SYSTEM_DIR_DOCUMENTS).path_join("Projects")'
replace(settings,'const String fs_dir_default_project_path = OS::get_singleton()->get_system_dir(OS::SYSTEM_DIR_DOCUMENTS);',
        f'const String fs_dir_default_project_path = {projects};')
anchor = '\tEDITOR_SETTING(Variant::STRING, PROPERTY_HINT_GLOBAL_DIR, "filesystem/directories/autoscan_project_path", "", "")'
replace(settings,anchor,'''#ifdef IOS_ENABLED
    EDITOR_SETTING_BASIC(Variant::INT, PROPERTY_HINT_ENUM, "interface/ipad/performance", 1, "Economy,Balanced,Performance")
    EDITOR_SETTING_BASIC(Variant::INT, PROPERTY_HINT_RANGE, "interface/ipad/undo_steps", 64, "8,256,8")
    EDITOR_SETTING_BASIC(Variant::INT, PROPERTY_HINT_RANGE, "interface/ipad/recovery_interval_seconds", 120, "0,900,30")
    EDITOR_SETTING(Variant::STRING, PROPERTY_HINT_GLOBAL_DIR, "filesystem/directories/autoscan_project_path", ''' + projects + ''', "")
#else
''' + anchor + '\n#endif')
replace(settings,'_initial_set("text_editor/behavior/files/autosave_interval_secs", 0);',
        '_initial_set("text_editor/behavior/files/autosave_interval_secs", 60);')
# Only affect editor viewport render resolution, never project settings.
replace('editor/scene/3d/node_3d_editor_plugin.cpp',
    'const float scaling_3d_scale = GLOBAL_GET("rendering/scaling_3d/scale");',
    '''float scaling_3d_scale = GLOBAL_GET("rendering/scaling_3d/scale");
#ifdef IOS_ENABLED
    const int profile = EDITOR_GET("interface/ipad/performance");
    scaling_3d_scale *= profile == 0 ? 0.5f : (profile == 1 ? 0.8f : 1.0f);
#endif''')
undo = 'editor/editor_undo_redo_manager.cpp'
replace(undo,'#include "editor_undo_redo_manager.h"','#include "editor_undo_redo_manager.h"\n#include "editor/settings/editor_settings.h"')
replace(undo,'history.undo_redo->commit_action(p_execute);','''#ifdef IOS_ENABLED
    if (EditorSettings::get_singleton()) {
        history.undo_redo->set_max_steps(CLAMP(int(EDITOR_GET("interface/ipad/undo_steps")), 8, 256));
    }
#endif
    history.undo_redo->commit_action(p_execute);''')
replace(undo,'history.undo_stack.push_back(pending_action);','''history.undo_stack.push_back(pending_action);
#ifdef IOS_ENABLED
        while (history.undo_redo->get_max_steps() > 0 && history.undo_stack.size() > history.undo_redo->get_max_steps()) {
            history.undo_stack.pop_front();
        }
#endif''')
replace('editor/editor_node.h','uint64_t last_memory_warning_msec = 0;', '''uint64_t last_memory_warning_msec = 0;
    uint64_t harbor_last_poll = 0;
    uint64_t harbor_last_recovery = 0;''')
replace('editor/editor_node.cpp','case NOTIFICATION_PROCESS: {\n\t\t\tif (editor_data.is_scene_changed(-1)) {','''case NOTIFICATION_PROCESS: {
#ifdef IOS_ENABLED
#include "harbor_tick.inc"
#endif
            if (editor_data.is_scene_changed(-1)) {''')
shutil.copy(repo/'native/harbor_tick.inc',root/'editor')
replace('platform/ios/main_ios.mm','ios_crash_reporter_install();', '''extern void harbor_prepare();
    harbor_prepare();
    ios_crash_reporter_install();''')
shutil.copy(repo/'native/harbor.mm',root/'platform/ios')
replace('platform/ios/SCsub','    "device_metrics.mm",','    "harbor.mm",\n    "device_metrics.mm",')

# Limit both size and count. The preview HashMap iterates in insertion order.
preview = 'editor/inspector/editor_resource_preview.cpp'
replace(preview, 'cache[p_path] = item;', '''#ifdef IOS_ENABLED
        const int profile = EDITOR_GET("interface/ipad/performance");
        const unsigned limit = profile == 0 ? 64 : (profile == 1 ? 160 : 320);
        while (cache.size() >= limit) {
            const String oldest = cache.begin()->key;
            cache.erase(oldest);
        }
#endif
        cache[p_path] = item;''')
file = root / preview
text = file.read_text()
anchor = 'thumbnail_size *= EDSCALE;'
assert text.count(anchor) == 2
file.write_text(text.replace(anchor, '''#ifdef IOS_ENABLED
    const int profile = EDITOR_GET("interface/ipad/performance");
    if (profile == 0) thumbnail_size = MIN(thumbnail_size, 40);
    if (profile == 2) thumbnail_size = MAX(thumbnail_size, 80);
#endif
    thumbnail_size *= EDSCALE;'''))

replace('editor/editor_log.h','void clear();','''void clear();
#ifdef IOS_ENABLED
    String diagnostic_text() const {
        String result;
        for (const LogMessage &entry : messages) {
            result += entry.text;
            if (entry.count > 1) result += " (x" + itos(entry.count) + ")";
            result += "\\n";
        }
        return result;
    }
#endif''')
replace('editor/editor_node.h','PROJECT_PACK_AS_ZIP,','''PROJECT_PACK_AS_ZIP,
#ifdef IOS_ENABLED
        HARBOR_STORAGE,
        HARBOR_LOG,
#endif''')
replace('editor/editor_node.cpp','project_menu->add_item(TTRC("Pack Project as ZIP..."), PROJECT_PACK_AS_ZIP);',
    '''project_menu->add_item(TTRC("Pack Project as ZIP..."), PROJECT_PACK_AS_ZIP);
#ifdef IOS_ENABLED
    project_menu->add_item(TTRC("Storage and Thumbnails..."), HARBOR_STORAGE);
    project_menu->add_item(TTRC("Save Output Log to Files"), HARBOR_LOG);
#endif''')
replace('editor/editor_node.cpp','case PROJECT_EXPORT: {\n\t\t\tproject_export->popup_export();',
    '''#ifdef IOS_ENABLED
        case HARBOR_STORAGE: {
            extern void harbor_storage(const char *);
            harbor_storage(EditorPaths::get_singleton()->get_cache_dir().utf8().get_data());
        } break;
        case HARBOR_LOG: {
            const String folder = OS::get_singleton()->get_system_dir(OS::SYSTEM_DIR_DOCUMENTS).path_join("Diagnostics");
            if (DirAccess::make_dir_recursive_absolute(folder) != OK) {
                ERR_PRINT("Could not create the Diagnostics folder.");
                break;
            }
            const String target_path = folder.path_join("Output-" + itos(OS::get_singleton()->get_ticks_usec()) + ".txt");
            Ref<FileAccess> out_log = FileAccess::open(target_path, FileAccess::WRITE);
            if (out_log.is_null() || !out_log->store_string(log->diagnostic_text())) {
                ERR_PRINT("Could not save the Output log. Check storage space.");
                break;
            }
            out_log->close();
            EditorToaster::get_singleton()->popup_str(TTR("Output log saved in Files under Harbor / Diagnostics."));
        } break;
#endif
        case PROJECT_EXPORT: {
            project_export->popup_export();''')
