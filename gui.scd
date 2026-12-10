/*
gui.scd — Sequencer window. Only the track grid is rebuilt on an import,
removal or instrument reload; the clock and audio nodes keep running.
*/
(
var app = ~app, gui = app[\gui], colors = app[\colors];
// MIDI and buffer callbacks may arrive off AppClock, even during a reload.
var onUI = { |func| { if (app[\session].notNil) { func.value } }.defer };

app[\styleWindow] = { |win|
	var pal = QPalette.light;
	pal.window = colors[\window];
	pal.windowText = colors[\text];
	pal.button = colors[\panel];
	pal.buttonText = colors[\text];
	pal.base = colors[\window];
	pal.baseText = colors[\text];
	pal.highlight = colors[\playhead];
	pal.highlightText = colors[\window];
	win.view.palette = pal;
	win.background = colors[\window];
};

app[\updatePlayhead] = { |step|
	onUI.value {
		gui[\playhead] !? { |heads|
			heads.do { |view, i|
				if (view.notNil and: { view.isClosed.not }) {
					view.background = if (i == step) { colors[\playhead] } {
						if ((i % 4) == 0) { colors[\downbeatOff] } { colors[\stepOff] }
					};
					view.stringColor = if (i == step) { colors[\window] } { colors[\muted] };
				};
			};
		};
	};
};
app[\updateStatus] = { |text|
	app[\statusText] = text;
	onUI.value { gui[\status] !? { |v| if (v.isClosed.not) { v.string = app[\statusText] } } };
};
app[\syncTestButton] = {
	onUI.value {
		gui[\testButton] !? { |b|
			if (b.isClosed.not) { b.value = app[\testMode].asInteger };
		};
	};
};

onUI.value {
	var margin = 16, labelW = 136, stepW = 32, gap = 4, rowH = 34;
	var steps = app[\steps], gridW = ((stepW + gap) * steps) - gap;
	var gridX = margin + labelW, width = gridX + gridW + margin + 16;
	var tracksY = 96, tracksH = rowH * 8;
	var winH = tracksY + tracksH + margin;
	var win, scroll, content, confirm, fileDialog, buildRows, contextFor;
	var info, hint = "Right-click a track: Edit sound… for synths, Remove sample for samples.";
	var label, button;

	win = Window("minidrum", Rect(0, 0, width, winH)
		.center_(Window.availableBounds.center), false);
	gui[\window] = win;
	app[\styleWindow].value(win);
	label = { |parent, rect, text, size = 10|
		StaticText(parent, rect).string_(text).stringColor_(colors[\text])
			.font_(Font(Font.defaultSansFace, size))
	};
	button = { |parent, rect, text, action|
		Button(parent, rect).states_([[text, colors[\text], colors[\panel]]]).action_(action)
	};

	label.value(win, Rect(margin, 8, 155, 34), "MINIDRUM", 17);
	gui[\status] = label.value(win, Rect(margin + 156, 10, 145, 30), app[\statusText]);
	button.value(win, Rect(width - 334, 12, 104, 28), "Add sample…", {
		if (fileDialog.isNil) {
			fileDialog = Dialog.openPanel({ |path|
				fileDialog = nil;
				if (app[\session].notNil) {
					info.string = hint;
					info.toolTip = hint;
					// Import on AppClock after the dialog returns; TEST may be
					// advancing steps at the same time.
					app[\addSample].value(path);
				};
			}, { fileDialog = nil });
		};
	});

	button.value(win, Rect(width - 224, 12, 104, 28), "Clear all steps…", {
		if (confirm.isNil) {
			confirm = Window("Clear all steps?", Rect(0, 0, 388, 114).center_(win.bounds.center), false);
			app[\styleWindow].value(confirm);
			label.value(confirm, Rect(16, 10, 362, 42), "Clear every step on all synth and sample tracks?");
			button.value(confirm, Rect(154, 68, 96, 28), "Cancel", { confirm.close }).focus;
			button.value(confirm, Rect(256, 68, 116, 28), "Clear all steps", {
				app[\clearSteps].value;
				confirm.close;
			});
			confirm.onClose = { confirm = nil };
		};
		confirm.front;
	});

	gui[\testButton] = Button(win, Rect(width - 114, 12, 98, 28))
		.states_([["TEST", colors[\text], colors[\panel]], ["STOP TEST", colors[\window], colors[\playhead]]])
		.value_(app[\testMode].asInteger)
		.action_({ |btn|
			if (btn.value == 1) {
				app[\startTestClock].value;
			} {
				app[\stopTestClock].value(false);
				app[\playing] = false;
				app[\updateStatus].value("STOPPED");
			};
		});
	info = label.value(win, Rect(margin, 44, width - (margin * 2), 22), hint);
	info.stringColor = colors[\muted];
	app[\sampleError] = { |message| onUI.value { info.string = message; info.toolTip = message } };

	label.value(win, Rect(margin, 72, labelW, 18), "TRACK / STEP", 9);
	gui[\playhead] = Array.fill(steps, { |i|
		label.value(win, Rect(gridX + (i * (stepW + gap)), 72, stepW, 18), (i + 1).asString, 9)
			.align_(\center)
	});

	scroll = ScrollView(win, Rect(margin, tracksY, width - (margin * 2), tracksH))
		.hasBorder_(false).hasHorizontalScroller_(false).background_(colors[\window]);
	content = CompositeView(scroll, Rect(0, 0, labelW + gridW, 1));
	// Native Qt context menus work on labels and step buttons on every platform.
	// A raw mouseDownAction on Button was easy to miss and failed for some users.
	contextFor = { |track, owner|
		var action = if (track[\kind] == \sample) {
			MenuAction("Remove sample", { app[\removeSample].value(track[\name]) })
		} {
			MenuAction("Edit sound…", { app[\openEditor].value(track) })
		};
		action.setParent(owner);
		{ |view| view.setContextMenuActions(action) }
	};
	buildRows = {
		var origin, tracks;
		if (gui[\rebuilding] == true) { ^nil };
		gui[\rebuilding] = true;
		protect {
			origin = scroll.visibleOrigin;
			tracks = app[\tracks].asArray;
			// Drop button refs before destroying widgets so a late TEST tick cannot
			// touch a view that is about to be freed.
			gui[\buttons] = IdentityDictionary.new;
			content.children.copy.do { |child| child.remove };
			content.bounds = Rect(0, 0, labelW + gridW, (tracks.size * rowH).max(1));
			tracks.do { |tr, row|
				var name = tr[\name], y = row * rowH;
				var caption = label.value(content, Rect(9, y, labelW - 13, 28), tr[\label]);
				var context = contextFor.value(tr, caption);
				context.value(StaticText(content, Rect(0, y + 3, 4, 22)).background_(tr[\color]));
				context.value(caption.toolTip_(tr[\label] ++ " — right-click"));
				gui[\buttons][name] = Array.fill(steps, { |i|
					var off = if ((i % 4) == 0) { colors[\downbeatOff] } { colors[\stepOff] };
					var pattern = app[\patterns][name] ? Array.fill(steps, 0);
					var b = Button(content, Rect(labelW + (i * (stepW + gap)), y, stepW, 28))
						.states_([["", colors[\text], off], ["●", colors[\onText], tr[\color]]])
						.value_(pattern[i])
						.action_({ |btn|
							app[\patterns][name] !? { |pat| pat[i] = btn.value };
						});
					context.value(b);
					b
				});
			};
			scroll.visibleOrigin = origin;
		} { gui[\rebuilding] = false };
	};
	app[\refreshTracks] = { onUI.value(buildRows) };
	buildRows.value;

	app[\closeDialogs] = {
		confirm !? { confirm.close };
		// Native file panels own their lifetime; the result callback checks
		// this session before importing, even if main.scd was re-evaluated.
	};
	win.onClose = { app[\shutdown].value(false) };
	app[\updatePlayhead].value(app[\step]);
	win.front;
};
)
