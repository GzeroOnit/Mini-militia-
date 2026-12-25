"""Install the Harbor input additions into a Godot 4.7.2 + Podot build tree."""
import argparse
from pathlib import Path

HERE = Path(__file__).resolve().parent
GUARD = "#if defined(IOS_ENABLED) && defined(TOOLS_ENABLED)"
MARK = "// Harbor iPad editor input integration"


def before(src, token, code):
    if src.count(token) != 1:
        raise ValueError(f"Expected exactly one Godot source anchor {token!r}")
    return src.replace(token, GUARD + "\n" + code + "\n#endif\n" + token)


def view(src):
    src = before(src, "static const int max_touches", MARK + '\n#include "ipad_toolbar.inc"')
    src = before(src, "\tUITouch *godot_touches", """	IPadEditorStrip *editor_strip;
	bool context_consumed[max_touches];
	int context_finger;
	CGPoint context_start;
	NSTimeInterval context_deadline;""")
    src = before(src, "@property(assign, nonatomic) BOOL isActive;",
                 "- (Point2)pixelPositionForTouch:(UITouch *)touch;")
    src = before(src, "- (void)drawView {", '#include "ipad_gestures.inc"')
    src = before(src, "\t[self handleMotion];", "	[self ipadPoll];")
    src = before(src, "\t[super layoutSubviews];", "	[editor_strip updatePosition];")
    src = before(src, "\t[self clearTouches];\n\t[pointer_touch_button removeAllObjects];", """	context_deadline = 0;
	[editor_strip removeFromSuperview];
	editor_strip = nil;""")
    src = before(src, "\t\tif ([self isPointerTouch:touch]) {\n\t\t\tconst Point2 pos", "		context_deadline = 0;")
    src = before(src, "\t\tds->touch_press(tid, touchPoint.x * self.contentScaleFactor, touchPoint.y * self.contentScaleFactor, true,", """		context_consumed[tid] = false;
		if (ipad_is_editing() && touch.type == UITouchTypeDirect && touch.tapCount == 1 &&
				pointer_touch_button.count == 0 && !TouchGestureRecognizer::direct_input_area.has_point([self pixelPositionForTouch:touch])) {
			context_finger = tid;
			context_start = touchPoint;
			context_deadline = touch.timestamp + 0.55;
			for (int i = 0; i < max_touches; i++) {
				if (i != tid && godot_touches[i]) {
					context_deadline = 0;
					break;
				}
			}
		}""")
    src = before(src, "\t\tCGPoint prev_point = [touch previousLocationInView:self];", """		if (context_consumed[tid]) {
			continue;
		}
		if (context_deadline && tid == context_finger &&
				hypot(touchPoint.x - context_start.x, touchPoint.y - context_start.y) > 9.0) {
			context_deadline = 0;
		}""")
    src = before(src, "\t\tds->touch_press(tid, touchPoint.x * self.contentScaleFactor, touchPoint.y * self.contentScaleFactor, false,", """		context_deadline = 0;
		if (context_consumed[tid]) {
			continue;
		}""")
    src = before(src, "\t\tds->touches_canceled(tid);", """		context_deadline = 0;
		if (context_consumed[tid]) {
			continue;
		}""")
    return src


def modifiers(src):
    # Touch-emulated mouse motion needs the same modifiers as incoming keyboard
    # events, even when UIKit did not report hardware modifiers for the touch.
    return before(src, "\tRef<InputEventMouseButton> mb = p_event;\n\n\tif (mb.is_valid()) {", MARK + """
	Engine *ipad_engine = Engine::get_singleton();
	if (ipad_engine && (ipad_engine->is_editor_hint() || ipad_engine->is_project_manager_hint())) {
		Ref<InputEventWithModifiers> mods = p_event;
		if (mods.is_valid() && !mods->is_command_or_control_autoremap()) {
			Key own = k.is_valid() ? k->get_keycode() : Key::NONE;
			if (own != Key::SHIFT && keys_pressed.has(Key::SHIFT)) {
				mods->set_shift_pressed(true);
			}
			if (own != Key::ALT && keys_pressed.has(Key::ALT)) {
				mods->set_alt_pressed(true);
			}
			if (own != Key::CTRL && keys_pressed.has(Key::CTRL)) {
				mods->set_ctrl_pressed(true);
			}
			if (own != Key::META && keys_pressed.has(Key::META)) {
				mods->set_meta_pressed(true);
			}
		}
	}""")


def apply(root):
    driver = root / "drivers/apple_embedded"
    changes = {}
    for file, transform in [(driver / "godot_view_apple_embedded.mm", view),
                            (root / "core/input/input.cpp", modifiers)]:
        source = file.read_text()
        if MARK not in source:
            changes[file] = transform(source)
    for name in ["ipad_toolbar.inc", "ipad_gestures.inc"]:
        changes[driver / name] = (HERE / name).read_text()
    for file, text in changes.items():
        file.write_text(text)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("engine", type=Path)
    apply(parser.parse_args().engine)
