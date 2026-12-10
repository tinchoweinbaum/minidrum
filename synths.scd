/*
synths.scd — Voice group and instrument loader.

Each instrument writes its own stereo signal straight to the hardware outputs
(or to ~app[\buses][\drum] when a private bus is installed for tests). There is
no shared resonator or master colouring; shaping stays inside each SynthDef.

Hits must be created with Synth.head on the voice group so CmdPeriod and
shutdown can free them together.
*/

~app[\initEngine] = {
	if (s.serverRunning.not) { ^nil };

	// Node.free sends /n_free. isRunning stays false unless a watcher is
	// registered, so it cannot be used to decide whether the node exists.
	~app[\synths][\resonator] !? { |node| node.free };
	~app[\synths][\resonator] = nil;
	~app[\groups][\voices] !? { |node| node.free };
	~app[\buses][\drum] !? { |bus| bus.free };

	// Production leaves the private bus unset so voices write to hardware 0.
	~app[\buses][\drum] = nil;
	~app[\groups][\voices] = Group.new(s, \addToHead);
};

// Cmd-. frees nodes after these handlers return, and it clears SystemClock
// first. Rebuild on a later tick. session is read when Cmd-. happens, so a
// reload during that delay no longer matches and does not start a second engine.
~app[\onCmdPeriod] = {
	var session = ~app[\session];
	// CmdPeriod.freeServers already freed these nodes; drop stale refs now so
	// a MIDI/TEST tick before rebuild cannot target a dead group.
	~app[\synths][\resonator] = nil;
	~app[\groups][\voices] = nil;
	SystemClock.sched(0.1, {
		if (~app.notNil and: { ~app[\session] == session }) {
			~app[\initEngine].value;
		};
		nil
	});
};
CmdPeriod.add(~app[\onCmdPeriod]);

// --- Load individual percussion voices from instruments/*.scd --------------
{
	var baseDir = thisProcess.nowExecutingPath !? { |path| path.dirname };
	var instrumentsDir, loaded, allFiles;

	if (baseDir.notNil) {
		instrumentsDir = baseDir +/+ "instruments";
		loaded = Set.new;

		// Load preferred order first so track rows stay predictable.
		(~app[\instrumentOrder] ? []).do { |filename|
			var filePath = instrumentsDir +/+ filename;
			if (File.exists(filePath)) {
				filePath.load;
				loaded.add(filename);
			};
		};

		// Auto-load any additional instruments dropped into instruments/.
		allFiles = (instrumentsDir +/+ "*.scd").pathMatch.sort;
		allFiles.do { |filePath|
			var filename = filePath.basename;
			if (loaded.includes(filename).not) {
				filePath.load;
				loaded.add(filename);
			};
		};
	};
}.value;
