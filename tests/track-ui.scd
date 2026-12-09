// Run in a fresh language process: sclang tests/track-ui.scd (Qt + audio server).
(
var dir = thisProcess.nowExecutingPath.dirname.dirname;
var check = { |ok, message| if (ok.not) { Error(message).throw } };
var waitFor = { |predicate, message|
	var deadline = Main.elapsedTime + 15;
	while { predicate.value.not and: { Main.elapsedTime < deadline } } { 0.03.wait };
	check.value(predicate.value, message);
};
var button = { |win, text|
	var result = win.view.children.detect { |v| v.isKindOf(Button) and: { v.string == text } };
	check.value(result.notNil, "Button not found: " ++ text);
	result
};
var confirmation = { Window.allWindows.detect { |w| w.name == "Clear all steps?" } };
var app, win, before, defaults, sample, status = 0;
Server.default = s = Server(\trackUiTest, NetAddr("127.0.0.1", 57981));

Routine({
	try {
		(dir +/+ "main.scd").load;
		app = ~app;
		waitFor.value({ app[\gui][\buttons].notNil }, "Sequencer did not open");
		win = app[\gui][\window];
		check.value(app[\gui][\editors].isEmpty, "Editors should start hidden");
		before = app[\patterns].deepCopy;
		defaults = app[\tracks].collect { |tr| tr[\defaults].copy };

		app[\tracks].do { |tr, index|
			var cell = app[\gui][\buttons][tr[\name]][0], key = tr[\params][0][\key];
			var editor, controls;
			cell.mouseDownAction.value(cell, 1, 1, 0, 1);
			editor = app[\gui][\editors][tr[\name]];
			controls = editor.view.children.select { |v| v.isKindOf(Slider) };
			check.value(controls.size == tr[\params].size, "Missing synth controls");
			controls[0].valueAction = 1;
			check.value(tr[\defaults][key] == tr[\params][0][\max], "Edit did not reach voice defaults");
			defaults[index][key] = tr[\defaults][key];
			app[\tracks].do { |t, i|
				check.value(t[\defaults] == defaults[i], "An edit changed another voice/control");
			};
			editor.close;
			check.value(app[\patterns][tr[\name]] == before[tr[\name]], "Editing changed the rhythm");
		};

		app[\addSample].value(Platform.resourceDir +/+ "sounds/a11wlk01.wav");
		waitFor.value({ app[\gui][\buttons].size == 4 }, "Sample row was not built");
		sample = app[\tracks].last;
		check.value(app[\patterns][sample[\name]].sum == 0, "Sample did not start silent");
		app[\gui][\buttons][sample[\name]][0].valueAction = 1;
		check.value(app[\patterns][sample[\name]][0] == 1, "Sample step button is disconnected");
		app[\gui][\testButton].valueAction = 1;
		waitFor.value({ sample[\voices].notNil }, "TEST did not trigger sample playback");

		button.value(win, "Clear all steps…").doAction;
		button.value(confirmation.value, "Cancel").doAction;
		waitFor.value({ confirmation.value.isNil }, "Cancel did not dismiss confirmation");
		check.value(app[\patterns][sample[\name]][0] == 1, "Cancel cleared a sample step");
		check.value(app[\patterns][\kick] == before[\kick], "Cancel cleared synth steps");
		button.value(win, "Clear all steps…").doAction;
		button.value(confirmation.value, "Clear all steps").doAction;
		app[\tracks].do { |t|
			check.value(app[\patterns][t[\name]].sum == 0, "Pattern was not cleared");
			check.value(app[\gui][\buttons][t[\name]].every { |b| b.value == 0 }, "Stale grid cells");
		};
		check.value(app[\testMode], "Clearing stopped the transport");
		check.value(app[\tracks].size == 4, "Clearing removed a track");
		app[\gui][\testButton].valueAction = 0;
		app[\removeSample].value(sample[\name]);
		waitFor.value({ app[\gui][\buttons].size == 3 }, "Removed sample still has a row");
		check.value(app[\patterns][sample[\name]].isNil, "Removed sample still has steps");
		"PASS: synth editors, sample row, playback, cancel/confirm clear and removal".postln;
	} { |err| err.reportError; status = 1 };
	app !? { app[\shutdown].value };
	s.quit;
	0.3.wait;
	status.exit;
}).play(AppClock);
)
