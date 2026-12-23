# DeFormer Studio — Full Application Development Checklist

**Purpose:** Expand the current basic DeFormer desktop interface into a reliable, polished, full-featured Windows application for local AI music source separation.

**Product direction:** A local-first Rust desktop app. Rust owns the interface, application lifecycle, files, settings, job queue, packaging and user experience. The official DeFormer/PyTorch inference stack runs in a managed, private worker environment. The app should not attempt to reimplement the DeFormer neural network merely to claim that it is written in Rust.

**Core workflow:** Import audio → choose a model and settings → run separation → monitor genuine progress → preview and manage 12 stems → export stems or a project → reopen the work later.

**Status:** This is a requirements checklist, not a completion report. All items start unchecked. An item should only be ticked after implementation and verification.

## Priority definitions

- **P0 — Essential:** Required for a dependable first public release. Bugs here block release.
- **P1 — Full app:** Strongly recommended for the application to feel complete and useful day-to-day.
- **P2 — Advanced:** Power-user features, workflow improvements and longer-term enhancements.

## 1. Product foundations and scope

- [ ] **P0** Define the app's main promise in one sentence: local music source separation with DeFormer.
- [ ] **P0** Keep the primary workflow obvious: import, configure, separate, review, export.
- [ ] **P0** Keep the interface focused on audio separation rather than exposing research/training controls to ordinary users.
- [ ] **P0** Clearly distinguish the Rust desktop application from the managed inference worker.
- [ ] **P0** Make it clear that audio is processed locally and identify any operation that requires an internet connection.
- [ ] **P0** Explain that model downloads, runtime downloads and app updates are separate things.
- [ ] **P0** Display the application version and inference-engine version.
- [ ] **P0** Establish supported Windows versions, CPU requirements, RAM expectations and supported GPU backends.
- [ ] **P1** Define beginner and advanced workflows without duplicating the whole application.
- [ ] **P1** Create a consistent design system for spacing, typography, colours, icons, controls, states and notifications.
- [ ] **P1** Ensure every major screen has a clear purpose and a useful empty state.
- [ ] **P2** Add an optional first-run tour that can be skipped and replayed.

## 2. Application shell, navigation and layout

- [ ] **P0** Create a stable main window with sensible minimum and default dimensions.
- [ ] **P0** Add a clear application title, version and window icon.
- [ ] **P0** Keep the main separation action easy to find.
- [ ] **P0** Show the current job state without requiring the user to open a separate terminal.
- [ ] **P0** Provide consistent loading, disabled, success, warning and error states.
- [ ] **P1** Add simple navigation for Home, Queue, Results/Library and Settings.
- [ ] **P1** Preserve the selected page and window layout between launches.
- [ ] **P1** Add sensible keyboard shortcuts for common actions.
- [ ] **P1** Support resizing without clipped controls or broken layouts.
- [ ] **P1** Make long logs and result lists scroll correctly.
- [ ] **P1** Add confirmation dialogs only for destructive or irreversible actions.
- [ ] **P2** Add optional compact and expanded workspace layouts.

## 3. Audio importing and preflight checks

- [ ] **P0** Support drag-and-drop audio importing.
- [x] **P0** Provide a normal file-picker button.
- [x] **P0** Display the selected filename and full path.
- [x] **P0** Validate that the input file exists and can be read.
- [x] **P0** Detect unsupported or corrupt audio before starting inference.
- [x] **P0** Show duration, sample rate, channel count and file size.
- [x] **P0** Explain when mono audio will be duplicated to stereo.
- [x] **P0** Check available disk space before creating large outputs.
- [ ] **P0** Warn when the selected file is unusually large or long.
- [ ] **P0** Prevent accidental selection of the same file multiple times in one queue unless duplicates are deliberately allowed.
- [ ] **P1** Support importing multiple files in one operation.
- [ ] **P1** Add a recent-files list.
- [ ] **P1** Provide a clear way to remove a file from the pending import list.
- [ ] **P1** Support common formats that the backend can actually decode, such as WAV and FLAC.
- [ ] **P1** If MP3, AAC/M4A or other formats are offered, bundle or manage a reliable decoder such as FFmpeg and test it; do not show formats that silently fail.
- [ ] **P1** Detect clipping, silence and unusually low audio levels and show non-blocking warnings where useful.
- [ ] **P1** Preserve Unicode, spaces and long paths in filenames.
- [ ] **P2** Show a simple waveform or audio preview before separation.
- [ ] **P2** Allow trimming a selected region before separation, with the exact range clearly displayed.
- [ ] **P2** Allow users to import a folder and choose which audio files to queue.

## 4. Separation queue and job lifecycle

- [ ] **P0** Represent each separation as an explicit job with a unique ID.
- [ ] **P0** Show queued, preparing, loading model, processing, exporting, completed, failed and cancelled states.
- [ ] **P0** Prevent duplicate clicks from launching overlapping copies of the same job.
- [ ] **P0** Disable or safely gate settings that cannot be changed during an active job.
- [ ] **P0** Provide a clear cancel action.
- [ ] **P0** Ensure cancellation terminates the worker cleanly and does not leave corrupt output marked as complete.
- [ ] **P0** Keep the UI responsive while inference runs.
- [ ] **P0** Show which input file is currently being processed.
- [ ] **P1** Add a multi-file job queue.
- [ ] **P1** Allow jobs to be reordered before they start.
- [ ] **P1** Allow a queued job to be removed.
- [ ] **P1** Offer pause/resume only if the inference backend can genuinely support it; otherwise do not pretend it can.
- [ ] **P1** Allow a failed job to be retried with its previous settings.
- [ ] **P1** Allow a completed job's output folder to be opened directly.
- [ ] **P1** Show per-job duration, start time, completion time and selected model.
- [ ] **P1** Keep completed job history across app restarts.
- [ ] **P2** Support a configurable maximum number of queued jobs.
- [ ] **P2** Add a queue summary estimating total work while clearly labelling estimates as estimates.

## 5. Model and checkpoint management

- [ ] **P0** Detect `deformer_s.pt` in the application folder and load it when selected.
- [ ] **P0** Provide a Browse button to locate a checkpoint anywhere on the computer.
- [ ] **P0** Validate a checkpoint before starting a long separation.
- [ ] **P0** Show the checkpoint filename, location and file size.
- [ ] **P0** Explain that a checkpoint is a model-weight file and is different from the inference runtime.
- [ ] **P0** Display a useful error when a checkpoint is missing, incomplete, incompatible or unreadable.
- [ ] **P0** Never silently download a different model when the chosen local checkpoint fails.
- [ ] **P0** Include the model licence and attribution information in the app's About/licences area.
- [ ] **P0** Do not redistribute gated or separately downloaded weights unless their terms explicitly permit it.
- [ ] **P1** Add a model manager listing the known DeFormer checkpoints: DeFormer-S, DeFormer-M, paper and paper+adversarial.
- [ ] **P1** Explain model size, parameter count, expected resource use and the differences supported by upstream documentation.
- [ ] **P1** Allow users to assign friendly names to locally stored checkpoints.
- [ ] **P1** Allow users to remove a checkpoint from the app's list without deleting the file unless they explicitly choose deletion.
- [ ] **P1** Show whether a model is local, missing or currently selected.
- [ ] **P1** Support an optional managed model directory.
- [ ] **P1** Make model download progress visible if downloads are implemented.
- [ ] **P1** Handle Hugging Face access requirements and authentication transparently when downloading gated weights.
- [ ] **P2** Verify checkpoint hashes where trusted hashes are available.
- [ ] **P2** Support model metadata files and a user-editable model catalogue.
- [ ] **P2** Allow separate default models for different workflows if this is useful and tested.

## 6. Inference engine and runtime management

- [ ] **P0** Use the official DeFormer inference API and supported checkpoint format.
- [ ] **P0** Keep the inference worker isolated from the Rust UI process.
- [ ] **P0** Give the worker an explicit protocol for requests, progress events, completion and errors.
- [ ] **P0** Use structured messages (for example JSON Lines) rather than parsing fragile human-readable console text as the only source of truth.
- [ ] **P0** Make the Rust app supervise worker startup, execution, cancellation and shutdown.
- [ ] **P0** Detect whether the private runtime exists and whether its required packages are available.
- [ ] **P0** Do not rely on the user's global Python installation or PATH.
- [ ] **P0** Provide a guided runtime repair/reinstall operation.
- [ ] **P0** Check Python, PyTorch, SciPy, SoundFile, DeFormer and CUDA compatibility before inference.
- [ ] **P0** Report the exact runtime versions in diagnostics.
- [ ] **P0** Handle missing DLLs, missing shared libraries and failed imports with actionable messages.
- [ ] **P0** Capture stdout and stderr without blocking either pipe.
- [ ] **P0** Decode Windows process output safely; do not assume every byte sequence is UTF-8.
- [ ] **P0** Preserve the worker's original exit code and full error details.
- [ ] **P0** Handle worker crashes without crashing the desktop app.
- [ ] **P1** Detect NVIDIA GPU/CUDA availability and show the selected inference device.
- [ ] **P1** Provide a genuine CPU fallback when supported.
- [ ] **P1** Explain when CPU fallback will be substantially slower.
- [ ] **P1** Show detected GPU name and available VRAM where supported.
- [ ] **P1** Offer a runtime self-test that imports dependencies and runs a small safe test without requiring a full song.
- [ ] **P1** Make runtime downloads resumable where practical.
- [ ] **P1** Verify downloaded runtime files before using them.
- [ ] **P1** Keep runtime repair separate from app updates and model downloads.
- [ ] **P0** Pin an explicit CUDA-enabled PyTorch wheel rather than relying on package-index preference to select a GPU build.
- [ ] **P0** Install PyTorch from the official CUDA wheel index and resolve its required runtime packages from trusted package indexes.
- [ ] **P0** Verify that the installed PyTorch build reports the expected CUDA runtime version; reject a CPU-only wheel for the default GPU setup.
- [ ] **P0** Install CUDA user-space runtime and cuDNN dependencies through the prebuilt PyTorch package; do not require the standalone CUDA Toolkit for ordinary inference.
- [ ] **P0** Check the NVIDIA display-driver version separately from the PyTorch CUDA runtime.
- [ ] **P0** Explain that display-driver installation is a separate system operation and may require administrator approval and a restart.
- [ ] **P0** Provide an official NVIDIA driver-download link when the detected driver is missing or too old.
- [ ] **P0** Run a small real CUDA operation and synchronise it before declaring GPU inference ready.
- [ ] **P0** Detect and report the GPU name, compute capability, compiled PyTorch architectures, VRAM and CUDA self-test result.
- [ ] **P0** Verify that all required app packages and the DeFormer module import successfully after installation.
- [ ] **P0** Provide a repair action that reinstalls the pinned CUDA-enabled PyTorch package and re-runs diagnostics.
- [ ] **P0** Make repair safe to run repeatedly and reuse the app-managed package cache where possible.
- [ ] **P0** Keep the NVIDIA driver, PyTorch CUDA runtime, Python runtime, DeFormer source and model checkpoint as separate, clearly identified components.
- [ ] **P1** Avoid installing TorchAudio when the app's inference path does not require it; use a tested resampler for sample-rate conversion instead.
- [ ] **P1** Provide a startup GPU diagnostic so an existing private environment is checked before the first separation.
- [ ] **P1** Show the installed Python, PyTorch, CUDA runtime, DeFormer and driver versions in the UI.
- [ ] **P2** Support more than one inference environment only if there is a clear compatibility benefit.
- [ ] **P2** Add diagnostics export that collects relevant logs and version information while excluding audio and personal file contents.

### 6A. Managed prerequisites, driver setup and recovery

- [ ] **P0** Detect the operating system and CPU architecture before downloading runtime packages; stop with a clear message on unsupported systems.
- [ ] **P0** Keep the app-managed Python runtime isolated from any Python installation already on the computer.
- [ ] **P0** Verify that the private Python interpreter can launch and report its version before installing packages.
- [ ] **P0** Pin the Windows CUDA-enabled PyTorch wheel to the exact tested release and package index.
- [ ] **P0** Verify the installed PyTorch version string and its reported CUDA runtime against the app's pinned requirements.
- [ ] **P0** Verify that the required CUDA user-space libraries and cuDNN can load by running a real CUDA operation and synchronising it.
- [ ] **P0** Distinguish a missing CUDA runtime from a missing, outdated or incompatible NVIDIA display driver.
- [ ] **P0** Explain that the standalone CUDA Toolkit is not required when the chosen PyTorch wheel supplies the runtime libraries.
- [ ] **P0** Never attempt to replace a display driver silently; provide an official vendor route and explain administrator/restart requirements.
- [ ] **P0** Distinguish “Python/DeFormer engine installed” from “NVIDIA GPU inference ready” in the UI and job gating.
- [ ] **P0** Ensure failed or partial package installation cannot leave the app labelled as engine-ready.
- [ ] **P0** Make the repair action reinstall the pinned GPU-enabled PyTorch build and repeat the import/CUDA self-tests.
- [ ] **P1** Provide a lightweight GPU recheck action that does not reinstall large Python packages.
- [ ] **P1** Report the installed and expected Python, PyTorch, CUDA runtime, DeFormer and NVIDIA driver versions side-by-side.
- [ ] **P1** Preserve package caches between repairs where safe, while preventing stale CPU-only packages from being selected.
- [ ] **P1** Offer a clear recovery message when internet access, disk space or package-index access prevents setup.
- [ ] **P1** Ensure the packaged end-user application does not require Rust or a globally installed Python runtime.
- [ ] **P1** Keep Rust and Microsoft C++ build tools as source-build prerequisites only; document or automate them separately from end-user setup.
- [ ] **P1** Produce a Windows release package through CI so users can download the compiled app instead of compiling it themselves.
- [ ] **P1** Test first-time setup, repair, driver-missing, driver-outdated and successful CUDA startup on clean Windows machines.

## 7. Inference settings and hardware controls

- [ ] **P0** Choose safe default inference settings.
- [ ] **P0** Explain settings in plain language rather than exposing unexplained model terminology.
- [ ] **P0** Default to a conservative window batch size suitable for limited VRAM.
- [ ] **P0** Catch out-of-memory errors and explain what happened.
- [ ] **P1** Allow users to select the compute device when multiple supported devices are present.
- [ ] **P1** Provide an explicit CPU-only inference choice that bypasses CUDA even when an NVIDIA GPU is detected.
- [ ] **P1** Offer a simple quality/resource preset only when each preset maps to verified backend settings.
- [ ] **P1** Expose overlap only with a clear explanation of its speed/memory/quality trade-off.
- [ ] **P1** Expose batch size only with a warning that larger batches require more memory.
- [ ] **P1** Persist settings per user.
- [ ] **P1** Show the effective settings used for each completed job.
- [ ] **P2** Offer advanced precision controls only if the selected model/backend supports them and numerical output is validated.
- [ ] **P2** Add a memory-aware mode that selects conservative settings based on detected hardware.
- [ ] **P2** Offer a recovery option after out-of-memory failure, such as retrying with a smaller batch size, without silently changing the user's original settings.

## 8. Genuine progress, activity feed and diagnostics

- [ ] **P0** Show a visible overall progress indicator.
- [ ] **P0** Show the current named stage, not just a percentage.
- [ ] **P0** Show progress based on actual worker events rather than a timer or invented percentage.
- [ ] **P0** Show completed inference windows versus total windows.
- [ ] **P0** Show elapsed time.
- [ ] **P0** Estimate remaining time from completed work and label it as an estimate.
- [ ] **P0** Make clear when the model is loading versus when audio is actually being separated.
- [ ] **P0** Show when resampling or audio preparation occurs.
- [ ] **P0** Show when each stem is written to disk.
- [ ] **P0** Show when archive creation starts and finishes.
- [ ] **P0** Show a clear final success state with links to the results.
- [ ] **P0** Show a clear final failure state with the actual error and a suggested next action.
- [ ] **P0** Ensure progress never reaches 100% before output files are verified and the job is complete.
- [ ] **P1** Provide a readable live activity feed with timestamps.
- [ ] **P1** Add expandable technical details for advanced troubleshooting.
- [ ] **P1** Save a persistent log per job.
- [ ] **P1** Save a general application log with rotation and size limits.
- [ ] **P1** Add Copy diagnostics and Open log folder actions.
- [ ] **P1** Distinguish informational messages, warnings and errors.
- [ ] **P1** Avoid flooding the visible log with repetitive low-level library output.
- [ ] **P1** Keep detailed raw logs available for diagnosis.
- [ ] **P2** Add optional performance metrics such as processing speed, windows per second and peak memory where measurable.
- [ ] **P2** Add an optional log filter for stage, warning, error and technical messages.

### Required worker event coverage

- [ ] **P0** `job_started` — job ID and input identity.
- [ ] **P0** `runtime_check_started` / `runtime_check_completed`.
- [ ] **P0** `device_detected` — selected device and relevant capability details.
- [ ] **P0** `checkpoint_load_started` / `checkpoint_load_completed`.
- [ ] **P0** `audio_read_started` / `audio_read_completed` — duration, sample rate and channels.
- [ ] **P0** `resample_started` / `resample_completed` when needed.
- [ ] **P0** `inference_started` — number of windows and effective settings.
- [ ] **P0** `window_started` / `window_completed` — current and total window counts.
- [ ] **P0** `stem_write_started` / `stem_write_completed` — stem name and output path.
- [ ] **P0** `archive_started` / `archive_completed`.
- [ ] **P0** `job_completed` — verified output list and total duration.
- [ ] **P0** `job_failed` — error category, message and traceback reference.
- [ ] **P0** `job_cancelled` — clean cancellation confirmation.

## 9. Stem results workspace

- [ ] **P0** Display all 12 expected stems by their readable names.
- [ ] **P0** Keep a clear mapping between upstream stem IDs and display labels: drums, bass, vocals, piano, acoustic guitar, electric guitar, wind, pitched percussion, keys, sitar, sound effects and strings.
- [ ] **P0** Show which files were successfully created.
- [ ] **P0** Verify output file existence and non-zero size before marking a stem complete.
- [ ] **P0** Display an error for an individual failed stem without hiding successful stems.
- [ ] **P0** Provide Open output folder.
- [ ] **P0** Provide Open file / Save as for an individual stem.
- [ ] **P1** Show a row or card for each stem with filename, duration, sample rate, channels and size.
- [ ] **P1** Add individual stem playback controls.
- [ ] **P1** Add solo and mute controls.
- [ ] **P1** Add individual volume controls for preview mixing.
- [ ] **P1** Add a master preview volume control.
- [ ] **P1** Allow users to rename display labels without changing the underlying model stem identity.
- [ ] **P1** Allow users to reveal a stem's file in Windows Explorer.
- [ ] **P1** Allow users to select stems for export.
- [ ] **P2** Show waveforms for each stem.
- [ ] **P2** Show a multistem timeline with aligned playback.
- [ ] **P2** Add simple pan controls for stereo preview if the audio engine supports them cleanly.
- [ ] **P2** Add a stem comparison view against the original mix.

## 10. Audio playback and preview mixer

- [ ] **P0** Confirm exported audio can be opened by a standard player.
- [ ] **P1** Add reliable playback for the original mix.
- [ ] **P1** Add reliable playback for each separated stem.
- [ ] **P1** Ensure all stems begin at the same timeline position.
- [ ] **P1** Support play, pause, stop and seeking.
- [ ] **P1** Prevent overlapping playback when switching preview sources unless multi-stem mixing is active.
- [ ] **P1** Provide a simple mixer to combine selected stems for preview.
- [ ] **P1** Keep preview gain changes non-destructive; never rewrite the exported stem just because the preview slider moved.
- [ ] **P1** Handle missing or deleted output files gracefully.
- [ ] **P2** Add waveform zoom and a playhead.
- [ ] **P2** Add loop playback for a selected region.
- [ ] **P2** Add keyboard shortcuts for play/pause and solo/mute.
- [ ] **P2** Add optional loudness matching for fair A/B preview comparisons.

## 11. Export and output management

- [ ] **P0** Create a predictable output folder for each input file.
- [ ] **P0** Avoid overwriting existing results without warning.
- [ ] **P0** Export each completed stem as a separate audio file.
- [ ] **P0** Create a ZIP archive containing the requested stems.
- [ ] **P0** Verify the archive exists and can be opened before reporting success.
- [ ] **P0** Show the final output location.
- [ ] **P0** Preserve the input audio's intended duration and sample rate according to the inference backend's behaviour.
- [ ] **P0** Make the selected output format and bit depth clear.
- [ ] **P1** Offer WAV and FLAC where supported by the backend.
- [ ] **P1** Allow export of selected stems rather than always exporting all stems.
- [ ] **P1** Allow a user-selected output folder.
- [ ] **P1** Allow custom output naming templates.
- [ ] **P1** Offer separate files, ZIP only or both.
- [ ] **P1** Show estimated and actual output sizes where possible.
- [ ] **P1** Add an export-complete notification with Open folder and Open ZIP actions.
- [ ] **P1** Add collision-safe naming for repeated songs and repeated runs.
- [ ] **P2** Allow exporting a custom mix of selected stems.
- [ ] **P2** Allow exporting a full project package containing stems, metadata and settings.
- [ ] **P2** Add optional loudness normalisation or other post-processing only as explicit, non-destructive export options.

## 12. Projects, history and session recovery

- [ ] **P0** Store enough metadata to identify the input, checkpoint, settings, outputs and result state for each job.
- [ ] **P0** Keep a job record when the application closes after a completed separation.
- [ ] **P0** Do not claim an interrupted job completed if its outputs were not verified.
- [ ] **P1** Add a searchable separation history.
- [ ] **P1** Reopen a previous result without running inference again.
- [ ] **P1** Allow a previous job to be rerun with the same settings.
- [ ] **P1** Allow users to remove a history entry without automatically deleting output files.
- [ ] **P1** Add an optional project file that references the input, model, settings and output locations.
- [ ] **P1** Detect missing or moved files when reopening a project and offer relinking.
- [ ] **P1** Recover the queue state after an unexpected app shutdown, while clearly marking interrupted jobs.
- [ ] **P2** Support a portable project package for transferring work to another computer.
- [ ] **P2** Add project notes and user labels.
- [ ] **P2** Add duplicate-project and rerun-from-project actions.

## 13. Settings and preferences

- [ ] **P0** Store settings in a predictable per-user application data directory.
- [ ] **P0** Use safe defaults if the settings file is missing or corrupt.
- [ ] **P0** Provide Reset to defaults.
- [ ] **P0** Store the default model/checkpoint path.
- [ ] **P0** Store the default output directory.
- [ ] **P1** Add General, Models, Performance, Output, Appearance and Diagnostics settings sections.
- [ ] **P1** Allow the default output format to be selected.
- [ ] **P1** Allow the default device to be selected where supported.
- [ ] **P1** Allow the user to choose whether completed jobs open the results view automatically.
- [ ] **P1** Add light, dark and system appearance options if supported by the UI framework.
- [ ] **P1** Add a setting for log detail level.
- [ ] **P1** Make settings changes persist reliably across restarts.
- [ ] **P2** Add import/export of application preferences.
- [ ] **P2** Add an advanced settings page with clear warnings for experimental options.

## 14. Local data, privacy and security

- [ ] **P0** Keep input audio and generated stems on the user's computer by default.
- [ ] **P0** Document every network connection the app makes, including runtime/model downloads and update checks.
- [ ] **P0** Do not upload audio, stems, filenames or logs to analytics or crash services without explicit informed consent.
- [ ] **P0** Do not include audio contents or sensitive full paths in shared diagnostic reports by default.
- [ ] **P0** Validate all file paths received by the worker.
- [ ] **P0** Avoid constructing shell commands from untrusted filenames or user-provided text.
- [ ] **P0** Pass process arguments safely without shell interpolation.
- [ ] **P0** Restrict temporary files to known app-managed directories.
- [ ] **P0** Clean up abandoned temporary files safely.
- [ ] **P0** Protect ZIP extraction and creation paths against path traversal and malformed entries.
- [ ] **P1** Explain where settings, logs, cache, runtime and model files are stored.
- [ ] **P1** Add Clear cache and Clear logs actions with confirmation.
- [ ] **P1** Avoid elevated administrator permissions unless a specific installer action requires them.
- [ ] **P1** Verify downloaded installers and runtime assets using trusted checksums/signatures where available.
- [ ] **P1** Keep secrets and Hugging Face tokens out of logs and project files.
- [ ] **P1** Store authentication tokens using a suitable Windows credential store if authentication is supported.
- [ ] **P2** Add a privacy page that clearly states what remains local and what leaves the device.
- [ ] **P2** Provide an option to use the app fully offline after all required components are installed.

## 15. Performance, reliability and resource management

- [ ] **P0** Keep the UI responsive throughout model loading and inference.
- [ ] **P0** Avoid loading the same large checkpoint more times than necessary during one session.
- [ ] **P0** Avoid reading entire large audio files into the Rust UI process.
- [ ] **P0** Handle insufficient RAM, VRAM and disk space gracefully.
- [ ] **P0** Show a useful message when GPU acceleration is unavailable.
- [ ] **P0** Ensure completed WAV files are flushed and closed before packaging them.
- [ ] **P0** Avoid reporting success until output validation passes.
- [ ] **P1** Measure app startup time, model load time and inference time separately.
- [ ] **P1** Measure memory/VRAM usage where reliable system APIs are available.
- [ ] **P1** Add safe cleanup of temporary tensors, buffers and intermediate files.
- [ ] **P1** Avoid repeated model reloads between queued files when the same model can safely remain loaded.
- [ ] **P1** Add graceful recovery from a worker crash.
- [ ] **P1** Test long tracks and multi-hour batch sessions.
- [ ] **P1** Ensure cancellation and app shutdown do not leave orphaned child processes.
- [ ] **P2** Add optional resource limits for users who need to keep other applications responsive.
- [ ] **P2** Add benchmarks for supported GPU and CPU configurations.
- [ ] **P2** Add performance regression checks for future releases.

## 16. Installer, first run and updates

- [ ] **P0** Provide a straightforward Windows installer or reliable portable package.
- [ ] **P0** Do not require users to install Rust to run a released build.
- [ ] **P0** Do not require users to have Python installed globally.
- [ ] **P0** Do not depend on the user's PATH being configured correctly.
- [ ] **P0** Detect missing prerequisites and give clear install guidance.
- [ ] **P0** Keep the model checkpoint separate from the app installer if redistribution is not permitted.
- [ ] **P0** Preserve user models, settings and completed outputs during an app update.
- [ ] **P0** Provide an uninstall path that explains what happens to models, runtime and user data.
- [ ] **P1** Add first-run setup that checks the runtime, GPU, model and output directory.
- [ ] **P1** Make runtime installation resumable and repairable.
- [ ] **P1** Show download sizes before large downloads begin.
- [ ] **P1** Verify downloaded components before enabling separation.
- [ ] **P1** Add app update checking with release notes and an option to defer.
- [ ] **P1** Never replace the current working app with a partially downloaded update.
- [ ] **P1** Keep app, runtime and model updates independently manageable.
- [ ] **P1** Support clean installation paths containing spaces and non-ASCII characters.
- [ ] **P1** Test installation on a clean Windows account with no Python or Rust installed.
- [ ] **P1** Explain that Rust is a build-time dependency only and is not required to run a precompiled application.
- [ ] **P1** Offer an optional private Rust toolchain bootstrap for contributors building from source.
- [ ] **P1** Check for the Windows MSVC linker/SDK before compilation and show the exact official prerequisite page when missing.
- [ ] **P2** Add signed installer and executable releases.
- [ ] **P2** Add an optional portable mode that keeps settings and runtime alongside the application.

## 17. Accessibility and usability

- [ ] **P0** Use readable text sizes and adequate contrast.
- [ ] **P0** Make primary actions understandable without relying on icon-only buttons.
- [ ] **P0** Make all essential actions reachable by keyboard.
- [ ] **P0** Provide visible focus indicators.
- [ ] **P1** Add tooltips for unfamiliar settings and technical terms.
- [ ] **P1** Ensure status is communicated using text and not colour alone.
- [ ] **P1** Ensure progress and logs remain readable at common Windows scaling levels.
- [ ] **P1** Respect reduced-motion preferences where applicable.
- [ ] **P2** Add localisation-ready text resources rather than hard-coding every label.
- [ ] **P2** Add screen-reader labels and test with Windows accessibility tools.

## 18. Testing and quality assurance

### Unit and component tests

- [ ] **P0** Test path handling with spaces, Unicode and long filenames.
- [ ] **P0** Test missing checkpoint detection.
- [ ] **P0** Test invalid and corrupt checkpoint handling.
- [x] **P0** Test unsupported, corrupt and zero-length audio inputs.
- [ ] **P0** Test settings load, save, defaults and corrupt settings recovery.
- [ ] **P0** Test worker message parsing with malformed and partial messages.
- [ ] **P0** Test log rotation and log file permissions.
- [ ] **P0** Test ZIP creation and archive validation.
- [ ] **P0** Test cancellation and failed worker startup.
- [ ] **P1** Test queue ordering, removal, retry and persistent history.
- [ ] **P1** Test that every worker event updates the correct job.
- [ ] **P1** Test UI states for success, failure, cancellation and restart.

### Integration and real-model tests

- [ ] **P0** Run a real separation using the official DeFormer-S checkpoint.
- [ ] **P0** Confirm all expected stems are produced for a valid stereo test file.
- [ ] **P0** Confirm the exported stems have sensible duration and sample rate.
- [ ] **P0** Confirm the output files contain audio rather than silence or empty data.
- [ ] **P0** Confirm the ZIP contains the expected files and opens successfully.
- [ ] **P0** Confirm the result can be played in an independent audio player.
- [ ] **P0** Confirm GPU inference works on a supported NVIDIA Windows machine.
- [ ] **P0** Confirm CPU fallback works if it is advertised.
- [ ] **P0** Confirm the app reports a genuine failure if the worker fails.
- [ ] **P1** Test short, medium and long tracks.
- [ ] **P1** Test mono and stereo input.
- [ ] **P1** Test different sample rates.
- [ ] **P1** Test WAV and FLAC input/output paths.
- [ ] **P1** Test low disk space and low-memory conditions.
- [ ] **P1** Test cancellation during model loading, inference and export.
- [ ] **P1** Test repeated runs, multiple queued files and app restarts.
- [ ] **P1** Test that the same source and settings produce outputs that are technically consistent within expected model behaviour.

### Windows release tests

- [ ] **P0** Build the release executable from a clean checkout.
- [ ] **P0** Install and launch on a clean Windows machine/account.
- [ ] **P0** Verify no global Python installation is required.
- [ ] **P0** Verify no Rust installation is required by end users.
- [ ] **P0** Verify the installer and app work in paths containing spaces.
- [ ] **P0** Verify Windows Defender/SmartScreen behaviour is understood and documented.
- [ ] **P1** Test on the target RTX 5060 8 GB system.
- [ ] **P1** Test on a system without an NVIDIA GPU.
- [ ] **P1** Test Windows display scaling at 100%, 125%, 150% and 200%.
- [ ] **P1** Test update over an existing installation without losing user data.
- [ ] **P1** Test uninstall and reinstall.
- [ ] **P2** Set up automated CI for formatting, linting, Rust tests, worker tests and release builds.

## 19. Documentation and support

- [ ] **P0** Write a quick-start guide from download to first successful separation.
- [ ] **P0** Explain where to place `deformer_s.pt` and how to select another checkpoint.
- [ ] **P0** Explain what the 12 output stems mean.
- [ ] **P0** Explain supported input/output formats.
- [ ] **P0** Explain where output files, logs, models and runtime files are stored.
- [ ] **P0** Include troubleshooting for missing models, runtime setup, CUDA errors and out-of-memory failures.
- [ ] **P0** Explain that the app uses the upstream DeFormer model and link to its official repository and model page.
- [ ] **P0** Include the relevant model and dependency licence notices.
- [ ] **P1** Add an in-app Help page.
- [ ] **P1** Add a diagnostic report export for bug reports.
- [ ] **P1** Document how to repair or reset the inference runtime.
- [ ] **P1** Maintain release notes with fixes, changes and known issues.
- [ ] **P2** Add a troubleshooting knowledge base with error-code explanations.

## 20. Legal, licensing and release readiness

- [ ] **P0** Review the upstream DeFormer CC BY-NC 4.0 licence before distributing the application or model-related components.
- [ ] **P0** Preserve required upstream notices and attribution.
- [ ] **P0** Review licences for Rust crates, Python packages, PyTorch, SciPy, SoundFile, FFmpeg and other bundled dependencies.
- [ ] **P0** Do not bundle model weights unless the model's access and licence terms permit it.
- [ ] **P0** Clearly distinguish the app's own licence from the model's licence and third-party dependency licences.
- [ ] **P0** Avoid marketing claims about quality or speed that are not supported by testing.
- [ ] **P0** Publish known limitations, especially Windows hardware/runtime compatibility.
- [ ] **P1** Create a release checklist and require all P0 acceptance tests to pass.
- [ ] **P1** Provide versioned release archives and checksums.
- [ ] **P1** Keep a rollback path for a broken release.
- [ ] **P2** Establish a public issue template and bug-reporting process.

## 21. Advanced features and longer-term ideas

These are deliberately optional. They should not delay a dependable core release.

- [ ] **P2** Batch separation of entire folders.
- [ ] **P2** Watch folder: automatically queue new audio files copied into a selected directory.
- [ ] **P2** Compare two models on the same input and review the resulting stems side by side.
- [ ] **P2** Compare different inference settings on the same source.
- [ ] **P2** Run a selected region for quick testing before processing an entire song, if supported without changing model behaviour unexpectedly.
- [ ] **P2** Stem alignment inspection and waveform overlays.
- [ ] **P2** Export selected stems into a single multichannel file when a compatible format/workflow is defined.
- [ ] **P2** Export a custom stereo mix of selected stems.
- [ ] **P2** Add non-destructive gain, pan and mute automation to preview mixes.
- [ ] **P2** Add markers and region notes to a project.
- [ ] **P2** Add optional post-processing tools with before/after comparison.
- [ ] **P2** Add a plugin or scripting interface only if there is a real user need.
- [ ] **P2** Add integration hand-off to DAWs by opening the export folder or exporting a DAW-friendly folder structure.
- [ ] **P2** Add an option to export a Reaper/DAW session only after the target format and compatibility requirements are properly defined.

---

# Release gates

A release gate is a pass/fail checkpoint. A large feature count does not compensate for a failed gate.

## Gate A — Reliable first separation

- [ ] A clean installation launches without a globally installed Python or Rust toolchain.
- [ ] The app detects and loads a valid local DeFormer checkpoint.
- [ ] A real audio file completes inference on the target Windows machine.
- [ ] All 12 expected stem files are created and validated.
- [ ] The ZIP archive is valid and contains the expected outputs.
- [ ] The user can open and play the output audio.
- [ ] Failure states show the real error and retain useful logs.

## Gate B — Trustworthy operation

- [ ] Progress is driven by genuine worker events and accurately reflects completed work.
- [ ] The app never reports a successful job before validating outputs.
- [ ] Cancellation, retry and worker crashes are handled cleanly.
- [ ] Audio stays local unless the user explicitly initiates a download or other network action.
- [ ] The application remains responsive throughout processing.

## Gate C — Complete everyday workflow

- [ ] Users can import multiple songs, queue jobs and review job history.
- [ ] Users can preview the original audio and each stem.
- [ ] Users can solo/mute stems and create a preview mix.
- [ ] Users can choose output formats, output location and which stems to export.
- [ ] Projects and preferences survive application restarts.

## Gate D — Public release quality

- [ ] All P0 tests pass on a clean Windows installation.
- [ ] The app, runtime, model and dependency licences are documented.
- [ ] Installer, update, repair and uninstall paths are tested.
- [ ] Documentation and troubleshooting cover common failures.
- [ ] Release archive, version, checksums and known limitations are published.

# Recommended implementation order

1. **Stabilise the engine first:** worker protocol, real progress events, model validation, output verification, cancellation and error handling.
2. **Finish the core workflow:** import, settings, queue, results view and predictable exports.
3. **Make the app dependable:** persistent history, logs, runtime repair, installer and clean-machine tests.
4. **Build the results workspace:** stem playback, solo/mute, mixer and waveform display.
5. **Add power-user features:** batch processing, projects, advanced settings and comparison tools.
6. **Polish and release:** accessibility, documentation, licence review, signed builds and release gates.

# Definition of a genuinely complete DeFormer Studio

The app is ready to be called a full application when a new user can install it on a clean supported Windows machine, select or locate a permitted DeFormer checkpoint, import a song, understand what the engine is doing, see truthful progress, recover sensibly from errors, listen to all resulting stems, export exactly what they need, close the app, and later reopen their results without having to use Command Prompt or manually repair files.