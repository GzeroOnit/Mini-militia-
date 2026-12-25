// A stationary finger generates no touchesMoved events. Check the deadline
// alongside the normal frame tick so no timers survive a project switch.
- (void)ipadPoll {
	const bool editing = ipad_is_editing();
	const bool show_strip = editing && !Engine::get_singleton()->is_project_manager_hint();
	if (!show_strip && editor_strip) {
		[editor_strip resetKeys];
		[editor_strip removeFromSuperview];
		editor_strip = nil;
	}
	if (!editing) {
		context_deadline = 0;
		return;
	}
	if (show_strip && !editor_strip) {
		editor_strip = [[IPadEditorStrip alloc] initWithFrame:CGRectZero];
		[self addSubview:editor_strip];
		[editor_strip updatePosition];
	}
	if (!context_deadline || NSProcessInfo.processInfo.systemUptime < context_deadline) {
		return;
	}
	context_deadline = 0;
	DisplayServerAppleEmbedded *server = DisplayServerAppleEmbedded::get_singleton();
	UITouch *touch = godot_touches[context_finger];
	if (!server || !touch || !ipad_option("interface/touchscreen/enable_long_press_as_right_click")) {
		return;
	}
	const Point2 position = [self pixelPositionForTouch:touch];
	if (TouchGestureRecognizer::direct_input_area.has_point(position)) {
		return;
	}
	// Cancel the pending left click in the recognizer itself before sending a
	// right-click pair through the same path as a physical mouse.
	context_consumed[context_finger] = true;
	server->touches_canceled(context_finger);
	server->pointer_button(position, MouseButton::RIGHT, true, false, 1.0, 0);
	server->pointer_button(position, MouseButton::RIGHT, false, false, 0.0, 0);
	if (ipad_option("interface/touchscreen/haptic_on_long_press")) {
		[[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
	}
}
