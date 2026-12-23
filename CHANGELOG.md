# Changelog

## 0.2.15 — Explicit CPU-only inference mode

- Replace the ambiguous **Allow slow CPU mode** fallback permission with an explicit **Use CPU only (bypass NVIDIA GPU)** device selection.
- Pass `--cpu-only` from the Rust application to the inference worker and select CPU before querying or initialising CUDA.
- Keep automatic mode GPU-only after a successful CUDA self-test; do not silently switch devices after a CUDA failure.
- Make model-stage progress reporting follow the selected inference device, so CPU runs do not start CUDA event monitoring.
- Add Rust and Python regression coverage for CPU-only readiness, command-line forwarding, bypassing CUDA even when a GPU is available, and device-aware progress reporting.
- Windows overlay execution, Rust tests, real checkpoint inference and release packaging remain pending verification for this candidate.

## 0.2.14 — Complete audio selection state reset

- Reset stale job completion, progress and window-progress indicators whenever audio selection is cleared or replaced.
- Reuse the same reset method from both file-picker selection and drag-and-drop selection.
- Preserve the selected path while discarding previous preflight metadata, output directory and errors before inspecting a replacement.
- Add application-state regression tests for clearing a completed selection and selecting a replacement file.
- Require Windows CI to assert the reset implementation and both new tests.


## 0.2.13 — Safe rejected audio drops

- Clear the previous audio selection and its preflight/output state when a drop is rejected, preventing a stale track from remaining ready for separation.
- Keep the active selection intact when no file is dropped or a drop is ignored because the app is busy.
- Centralise drop rejection messages and selection-reset decisions in pure helpers.
- Add Rust regression tests for rejection feedback and selection-reset policy, and require Windows CI to assert the new helpers and tests.


## 0.2.12 — Testable audio drop-event handling

- Extract single-file drop-event decisions into a pure classifier used by the desktop UI.
- Explicitly handle no drop, busy app, multiple files, missing filesystem paths, unsupported extensions and one supported file.
- Process completed app events before handling a dropped file so a file dropped in the same frame as a finished task is not incorrectly rejected as busy.
- Add six Rust regression tests for all drop decision branches, including preservation of Unicode and spaced paths.
- Require Windows CI assertions for every new test and for the UI's use of the classifier.


## 0.2.11 — Drag-and-drop audio import

- Accept one WAV, FLAC, AIFF or OGG file dropped onto the application window.
- Show a clear drop hint while an external file is dragged over the window.
- Reuse the same selection/preflight reset path as the native file picker.
- Reject unsupported extensions and explain that multi-file drops are not supported yet.
- Ignore file drops while another app task is running.
- Add Rust unit tests for supported and unsupported dropped-file extensions.


## 0.2.10 — Validate audio input readability

- Add explicit preflight regression coverage for missing input paths.
- Add regression coverage for files that exist but cannot be opened for audio metadata.
- Surface unreadable-input failures as actionable preflight errors before inference can start.


## 0.2.9 — Explicit audio metadata display coverage

- Keep the preflight metadata table driven by one presentation helper so its fields are consistent and testable.
- Add Rust regression tests for decoded duration, sample rate, channel count and human-readable file size.
- Keep audio format and preflight estimates visible alongside the required source metadata.


## 0.2.8 — Show full selected audio path

- Keep the selected audio filename and show its full filesystem location directly below the file picker.
- Wrap long location text, allow users to select and copy it, and show the complete path on hover.
- Add Rust unit tests covering spaces, punctuation, Unicode and paths longer than the traditional 260-character MAX_PATH limit.


## 0.2.7 — Robust audio preflight

- Validate standard RIFF/WAV container and chunk lengths before accepting file metadata.
- Reject truncated WAV files instead of silently treating the shortened audio as a valid, shorter recording.
- Add regression tests for truncated WAV and unrecognised corrupt files; the truncated-file test explicitly prevents PyTorch from being imported during preflight.


## 0.2.6 — Managed engine validation and GPU recovery

- Validate the exact `2.15.0+cu132` PyTorch build and CUDA 13.2 runtime, not just whether Python can import Torch.
- Distinguish the managed Python/DeFormer engine from GPU readiness, so a partial environment is not shown as ready.
- Add a lightweight **Recheck GPU** action that reruns diagnostics without reinstalling packages.
- Clear stale diagnostic state before setup/repair so a failed repair cannot reuse old success results.
- Use the same NVIDIA `nvidia-smi` discovery logic in startup diagnostics and inference preflight.
- Add focused tests for the exact CUDA wheel, CPU-only Torch, wrong PyTorch version and wrong CUDA runtime.
- Clarify that PyTorch provides the CUDA user-space runtime, while the NVIDIA display driver is a separate system prerequisite.

## 0.2.5 — Managed CUDA runtime and prerequisite repair

- Pin the managed engine to the explicit CUDA-enabled `torch==2.15.0+cu132` wheel instead of relying on an unqualified PyTorch version.
- Reinstall the `torch` package during engine repair so an old CPU-only installation is replaced by the CUDA build.
- Install a private Python 3.12 runtime through the app-managed `uv` installation; the user's global Python is not used.
- Install NumPy, SciPy and SoundFile separately, then install the official DeFormer source with `--no-deps` to avoid resolving unused TorchAudio dependencies.
- Replace TorchAudio resampling with SciPy polyphase resampling for both input preparation and output restoration.
- Run a structured engine diagnostic on startup and after setup, checking package imports, PyTorch's CUDA runtime, NVIDIA driver details, GPU architecture and a real CUDA matrix-multiplication self-test.
- Add a **Repair CUDA runtime** action and display the detected runtime, GPU and driver status in the desktop UI.
- Explain that the PyTorch wheel supplies CUDA user-space libraries; the standalone CUDA Toolkit is not required to run this app.
- Detect outdated/missing NVIDIA drivers and link to NVIDIA's official driver download page. Driver installation remains an explicit system-level step because it may require administrator approval and a Windows restart.
- Let `build.bat` bootstrap a private Rust toolchain when Cargo is not installed; Rust is not required to run a compiled application.
- Add resampling regression tests.

## 0.2.4 — GPU verification and inference safeguards

- CUDA is now verified with an actual GPU operation before loading the model.
- The app no longer silently runs on CPU when CUDA is unavailable; slow CPU inference requires explicit opt-in in the UI.
- Added NVIDIA driver/GPU diagnostics through `nvidia-smi` when available.
- Added GPU architecture, VRAM and BF16 support information to the activity log.
- Enabled TF32 where supported and switched inference to `torch.inference_mode()`.
- Added explicit model-device verification so logs confirm whether the checkpoint is actually on CUDA.
- Added detailed decoded duration/sample count diagnostics and a warning for implausible window counts on short audio.
- Added regression tests confirming that a 10-second input creates four windows at 50% overlap.

## 0.2.3 — Detailed model-stage progress

- Added live progress hooks for STFT, encoder stages, De-Mix attention blocks, decoder fusion/upsampling, individual output heads and inverse STFT.
- Added a second progress bar showing progress within the current model window alongside overall song progress.
- Added CUDA event monitoring so GPU-stage updates are emitted after queued work has completed without forcing a device-wide synchronisation after every block.
- Kept the original per-window elapsed-time and ETA reporting.

## 0.2.2

- Added a live progress bar to the desktop window.
- Added a visible, persistent activity log.
- Reports each inference window with progress, elapsed time and estimated remaining time.
- Reports model, GPU, audio metadata and resampling details.
- Reports each stem export and file size, then ZIP packaging and total elapsed time.
- Refreshes the embedded worker on application startup so older worker files cannot suppress progress updates.

## 0.2.1

- Improved Windows subprocess output handling and error diagnostics.