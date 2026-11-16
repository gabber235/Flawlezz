# PR 4 proof

- `check.txt`: full `check` run on the final commit (exit 0).
- Replay of two kept voice turns under the real machine load (load average 140 to 450):
  - Fluid on CPU (ONNX int8): final text 27 s and 87 s after speech ended.
  - Fluid on the Neural Engine (CoreML): final text 0.11 to 0.26 s after speech ended, clip 2 exact.
- A browser recording of the voice flow was not captured: starting a preview recording during the demo voice script crashed the preview host twice. The developer used the flow live in the app.
