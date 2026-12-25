// Included by godot_view_apple_embedded.mm for iOS editor builds only.
#include "core/config/engine.h"
#include "core/input/input.h"
#include "editor/settings/editor_settings.h"

static bool ipad_is_editing() {
	Engine *engine = Engine::get_singleton();
	return engine && (engine->is_editor_hint() || engine->is_project_manager_hint());
}

static bool ipad_option(const char *name) {
	EditorSettings *settings = EditorSettings::get_singleton();
	return !settings || !settings->has_setting(name) || bool(settings->get_setting(name));
}

static Key ipad_modifiers[] = { Key::SHIFT, Key::CTRL, Key::ALT, Key::META, Key::SPACE };
static NSInteger ipad_flags[] = { UIKeyModifierShift, UIKeyModifierControl, UIKeyModifierAlternate, UIKeyModifierCommand, 0 };

static void ipad_send(Key key, NSInteger flags, bool pressed) {
	auto *server = DisplayServerAppleEmbedded::get_singleton();
	if (server && Input::get_singleton()) {
		server->key(key, 0, key, key, flags, pressed, KeyLocation::UNSPECIFIED);
	}
}

@interface IPadEditorStrip : UIScrollView
@property(nonatomic) NSUInteger held;
@property(nonatomic) BOOL collapsed;
@property(nonatomic) BOOL rightSide;
@property(nonatomic) BOOL clipboard;
@property(nonatomic, strong) NSMutableArray<UIButton *> *items;
- (void)resetKeys;
- (void)updatePosition;
- (void)rebuild;
@end

@implementation IPadEditorStrip

- (instancetype)initWithFrame:(CGRect)frame {
	self = [super initWithFrame:frame];
	if (!self) {
		return nil;
	}
	NSUserDefaults *prefs = NSUserDefaults.standardUserDefaults;
	self.rightSide = [prefs boolForKey:@"EditorStrip.Right"];
	self.collapsed = ![prefs objectForKey:@"EditorStrip.Closed"] || [prefs boolForKey:@"EditorStrip.Closed"];
	self.clipboard = [prefs boolForKey:@"EditorStrip.Clipboard"];
	self.items = [NSMutableArray new];
	self.backgroundColor = [UIColor colorWithRed:0.11 green:0.14 blue:0.18 alpha:0.96];
	self.layer.cornerRadius = 10;
	self.layer.zPosition = 900;
	self.clipsToBounds = YES;
	self.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
	self.showsVerticalScrollIndicator = NO;
	self.delaysContentTouches = NO;
	[NSNotificationCenter.defaultCenter addObserver:self selector:@selector(resign:) name:UIApplicationWillResignActiveNotification object:nil];
	[self rebuild];
	return self;
}

- (void)resign:(NSNotification *)note {
	[self resetKeys];
}

- (NSInteger)flags {
	NSInteger flags = 0;
	for (int i = 0; i < 5; i++) {
		if (self.held & (1u << i)) {
			flags |= ipad_flags[i];
		}
	}
	return flags;
}

- (void)resetKeys {
	for (int i = 0; i < 5; i++) {
		if (self.held & (1u << i)) {
			self.held &= ~(1u << i);
			ipad_send(ipad_modifiers[i], self.flags, false);
			self.items[i + 1].selected = NO;
			self.items[i + 1].backgroundColor = UIColor.clearColor;
		}
	}
}

- (BOOL)touchesShouldCancelInContentView:(UIView *)view {
	return YES;
}

- (void)updatePosition {
	if (!self.superview) {
		return;
	}
	CGRect area = self.superview.safeAreaLayoutGuide.layoutFrame;
	CGFloat height = MIN(MAX(44, area.size.height - 88), self.contentSize.height);
	CGFloat x = self.rightSide ? CGRectGetMaxX(area) - 58 : CGRectGetMinX(area) + 6;
	self.frame = CGRectMake(x, floor(CGRectGetMidY(area) - height / 2), 52, height);
}

- (void)rebuild {
	[self resetKeys];
	for (UIButton *button in self.items) {
		[button removeFromSuperview];
	}
	[self.items removeAllObjects];
	NSArray<NSString *> *names = @[ @"Hide", @"Shift", @"Ctrl", @"Alt", @"Cmd", @"Space", @"Esc", @"Undo", @"Redo", @"Save", @"Play", @"Stop", @"Side", @"More", @"Cut", @"Copy", @"Paste", @"Del", @"Tab", @"Dup", @"Left", @"Up", @"Right", @"Down", @"F5", @"F6", @"F8" ];
	int count = self.collapsed ? 1 : (self.clipboard ? int(names.count) : 14);
	for (int i = 0; i < count; i++) {
		UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
		button.frame = CGRectMake(0, i * 44, 52, 44);
		button.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
		NSString *label = names[i];
		if (i == 0 && self.collapsed) {
			label = @"Keys";
		} else if (i == 13 && self.clipboard) {
			label = @"Less";
		}
		[button setTitle:label forState:UIControlStateNormal];
		[button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
		[button setTitleColor:UIColor.blackColor forState:UIControlStateSelected];
		[button setTitleColor:UIColor.systemTealColor forState:UIControlStateHighlighted];
		button.accessibilityLabel = i == 12 ? @"Switch toolbar side" : label;
		button.tag = i;
		[button addTarget:self action:@selector(tap:) forControlEvents:UIControlEventTouchUpInside];
		[self.items addObject:button];
		[self addSubview:button];
	}
	self.contentSize = CGSizeMake(52, 44 * count);
	self.contentOffset = CGPointZero;
	[self updatePosition];
}

- (void)tap:(UIButton *)button {
	NSInteger item = button.tag;
	if (item == 0 || item == 12 || item == 13) {
		if (item == 0) {
			self.collapsed = !self.collapsed;
		} else if (item == 12) {
			self.rightSide = !self.rightSide;
		} else {
			self.clipboard = !self.clipboard;
		}
		NSUserDefaults *prefs = NSUserDefaults.standardUserDefaults;
		[prefs setBool:self.collapsed forKey:@"EditorStrip.Closed"];
		[prefs setBool:self.rightSide forKey:@"EditorStrip.Right"];
		[prefs setBool:self.clipboard forKey:@"EditorStrip.Clipboard"];
		[self rebuild];
		return;
	}
	if (item >= 1 && item <= 5) {
		int i = int(item - 1);
		self.held ^= 1u << i;
		button.selected = (self.held & (1u << i)) != 0;
		button.backgroundColor = button.selected ? UIColor.systemTealColor : UIColor.clearColor;
		ipad_send(ipad_modifiers[i], self.flags, button.selected);
		return;
	}
	// The iOS engine maps Godot's command-or-control shortcuts to Command.
	// Extended keys keep sticky modifiers, allowing Shift + arrows etc.
	Key key = Key::NONE;
	NSInteger flags = UIKeyModifierCommand;
	bool literal = false;
	switch (item) {
		case 6: key = Key::ESCAPE; flags = 0; break;
		case 7: key = Key::Z; break;
		case 8: key = Key::Z; flags |= UIKeyModifierShift; break;
		case 9: key = Key::S; break;
		case 10: key = Key::F5; flags = 0; break;
		case 11: key = Key::F8; flags = 0; break;
		case 14: key = Key::X; break;
		case 15: key = Key::C; break;
		case 16: key = Key::V; break;
		case 17: key = Key::KEY_DELETE; literal = true; break;
		case 18: key = Key::TAB; literal = true; break;
		case 19: key = Key::D; break;
		case 20: key = Key::LEFT; literal = true; break;
		case 21: key = Key::UP; literal = true; break;
		case 22: key = Key::RIGHT; literal = true; break;
		case 23: key = Key::DOWN; literal = true; break;
		case 24: key = Key::F5; literal = true; break;
		case 25: key = Key::F6; literal = true; break;
		case 26: key = Key::F8; literal = true; break;
		default: return;
	}
	if (literal) {
		flags = self.flags;
	} else {
		[self resetKeys];
	}
	ipad_send(key, flags, true);
	ipad_send(key, flags, false);
}

@end
