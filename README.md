# MiniDrum

Open `main.scd` in the SuperCollider IDE and evaluate the block. The 16-step
sequencer follows MIDI Clock/Start/Continue/Stop from the Minilogue. Use **TEST**
to play at 120 BPM without an external clock.

- Click a step to toggle it. Right-click a track name or one of its steps for
  that track’s menu.
- **Kick, snare and hat:** choose **Edit sound…** to open that voice’s editor.
  Changes apply from its next hit. Try the kick’s sine/triangle blend, the
  snare’s body/noise blend, or the hat’s noise/metal blend. Closing the editor
  keeps your settings. Each instrument shapes its own sound; there is no shared
  resonator or master colouring on the way to the outputs.
- **Add sample…:** select a mono or stereo audio file readable by SuperCollider
  (such as WAV or AIFF). Its new row starts empty. Each enabled step plays the
  file once at its original speed. You can import the same file more than once,
  including while TEST is running. Right-click a sample row and choose
  **Remove sample** to unload that copy; the file on disk is untouched.
- **Clear all steps…:** confirm to silence every pattern, or cancel to keep the
  grid unchanged. Clearing does not remove samples, reset sounds, stop the
  clock, or cut off hits already playing.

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

The sample test records a private stereo bus and checks playback, rate,
failed imports and cleanup. The UI test exercises the actual Qt controls; on
a headless Linux machine set `QT_QPA_PLATFORM=offscreen`.
