# MiniDrum

Open `main.scd` in the SuperCollider IDE and evaluate the block. The 16-step
sequencer follows MIDI Clock/Start/Continue/Stop from the Minilogue. Use **TEST**
to play at 120 BPM without an external clock.

- Click a step to toggle it. Right-click a track name or one of its steps for
  that track’s controls.
- **Kick, snare and hat:** the pop-up editor changes only that voice, starting
  with its next hit. Try the kick’s sine/triangle blend, the snare’s body/noise
  blend, or the hat’s noise/metal blend. Closing the editor keeps your settings.
- **Add sample…:** select a mono or stereo audio file readable by SuperCollider
  (such as WAV or AIFF). Its new row starts empty. Each enabled step plays the
  file once at its original speed. You can import the same file more than once.
  Right-click a sample row and choose **Remove sample** to unload that copy;
  the file on disk is untouched.
- **Clear all steps…:** confirm to silence every pattern, or cancel to keep the
  grid unchanged. Clearing does not remove samples, reset sounds, stop the
  clock, or cut off hits already playing.
- The four **shared resonator** sliders affect the combined output of every
  track. Set **MIX** to zero to hear just the source sounds.

The window uses a light palette. Patterns, imported samples and editor changes
belong to the current session; re-evaluating `main.scd` starts a fresh one.
For a permanent change to a built-in voice, edit its `SynthDef` and registered
`defaults` in `instruments/`. The `params` array beside them defines which
controls appear in its editor.

## Checking changes
With SuperCollider and a working audio device (or JACK) available, run each
script in a separate language process:

```sh
sclang tests/samples.scd
sclang tests/track-ui.scd
```

The sample test records the private stereo bus and checks playback, rate,
failed imports and cleanup. The UI test exercises the actual Qt controls; on
a headless Linux machine set `QT_QPA_PLATFORM=offscreen`.
