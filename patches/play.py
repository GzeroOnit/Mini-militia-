"""Keep per-game state out of editor sessions when testing on one process."""
from pathlib import Path
import sys

root = Path(sys.argv[1])

def change(file, before, after):
    path = root/file
    body = path.read_text()
    if body.count(before) != 1:
        raise RuntimeError(before)
    path.write_text(body.replace(before, after))

window = 'editor/run/in_process_game_window'
change(window+'.h', 'Button *restart_button = nullptr;', '''Button *restart_button = nullptr;
    Button *pause_button = nullptr;
    void _pause_game();''')
change(window+'.cpp', 'void InProcessGameWindow::_restart_pressed() {', '''void InProcessGameWindow::_pause_game() {
    if (!InProcessGame::is_running()) {
        return;
    }
    {
        InProcessGame::Scope game_context;
        SceneTree *runtime = InProcessGame::get_singleton()->get_tree();
        if (!runtime->is_suspended()) {
            runtime->set_pause(!runtime->is_paused());
        }
    }
    view->grab_focus();
}

void InProcessGameWindow::_restart_pressed() {''')
change(window+'.cpp', 'restart_button = memnew(Button);', '''pause_button = memnew(Button);
    pause_button->set_flat(true);
    pause_button->set_tooltip_text(TTR("Pause or resume the game"));
    pause_button->set_accessibility_name(TTRC("Pause or resume"));
    pause_button->connect(SceneStringName(pressed), callable_mp(this, &InProcessGameWindow::_pause_game));
    toolbar->add_child(pause_button);
    set_process_internal(true);

    restart_button = memnew(Button);''')
change(window+'.cpp', 'case NOTIFICATION_THEME_CHANGED: {', '''case NOTIFICATION_INTERNAL_PROCESS: {
            if (is_visible() && InProcessGame::is_running()) {
                const bool frozen = InProcessGame::get_singleton()->get_tree()->is_paused();
                const StringName icon = frozen ? SNAME("Play") : SNAME("Pause");
                const Ref<Texture2D> texture = get_editor_theme_icon(icon);
                if (pause_button->get_button_icon() != texture) {
                    pause_button->set_button_icon(texture);
                }
            }
        } break;
        case NOTIFICATION_THEME_CHANGED: {''')
game = 'scene/main/in_process_game'
change(game+'.h','bool saved_low_processor_mode = false;', '''bool saved_low_processor_mode = false;
    int saved_fps = 0;
    int saved_physics_rate = 60;
    int saved_physics_steps = 8;
    double saved_speed = 1.0;''')
change(game+'.cpp', 'g->start_ticks = OS::get_singleton()->get_ticks_msec();', '''g->start_ticks = OS::get_singleton()->get_ticks_msec();
    Engine *host = Engine::get_singleton();
    g->saved_fps = host->get_max_fps();
    g->saved_speed = host->get_time_scale();
    g->saved_physics_rate = host->get_physics_ticks_per_second();
    g->saved_physics_steps = host->get_max_physics_steps_per_frame();''')
change(game+'.cpp', 'g->_restore_input_map();', '''g->_restore_input_map();
    Engine *host = Engine::get_singleton();
    host->set_freeze_time_scale(false);
    host->set_time_scale(g->saved_speed);
    host->set_max_fps(g->saved_fps);
    host->set_physics_ticks_per_second(g->saved_physics_rate);
    host->set_max_physics_steps_per_frame(g->saved_physics_steps);
    TouchGestureRecognizer::direct_input_area = Rect2();''')
change(game+'.cpp','#include "in_process_game.h"','#include "in_process_game.h"\n#include "core/input/touch_gesture_recognizer.h"')
