# DeFormer Studio

A small Windows desktop app for separating a song into 12 instrument stems with Meta's [DeFormer](https://github.com/facebookresearch/DeFormer) model.

The interface and app management are written in Rust (current wrapper version: 0.2.15). The official DeFormer model runs through PyTorch in a private Python environment that the app installs for itself. This keeps the model compatible with its official `.pt` checkpoints and does not depend on the Python already installed on your PC.

> **Project status:** Early prototype. The app can install its inference engine, load a local checkpoint, separate one audio file, show live progress and save the 12 WAV stems. The [439-item feature checklist](CHECKLIST.md) describes the remaining work; unchecked items are not implemented or verified yet.

## Get the app

The easiest option is to download the latest `deformer-studio-windows-x64` build from the repository's **Actions** tab. Open the most recent successful **Build Windows app** run and download its artifact.

Alternatively, build it on Windows:

1. Clone or download this repository.
2. Double-click `build.bat`. It first restores `src/main.rs`, `worker.py` and the tests from the checked-in source archive, then builds the desktop app. If Cargo is missing, the script installs a private stable Rust toolchain under `.deformer-build-tools` without changing the global PATH.
3. If the Microsoft C++ linker is missing, install Visual Studio Build Tools with the **Desktop development with C++** workload, then run the script from an x64 Native Tools Command Prompt. See the [official Build Tools page](https://visualstudio.microsoft.com/visual-cpp-build-tools/).
4. Find `deformer-studio.exe` in the repository folder.

The source archive is `source/deformer-studio-source-0.2.6.tar.xz`. You can restore it manually with `restore-source.bat`; the build script does this automatically when the source files are missing. The restore step then applies `.source-overrides/apply-patches.ps1`, which contains maintained changes layered on top of the archived baseline.

Rust is only needed to build the app, not to run the compiled EXE. The app's private Python runtime is separate from the Rust build toolchain.

## First run

1. Download a DeFormer checkpoint from <https://huggingface.co/facebook/DeFormer> after meeting any access requirements shown there. `deformer_s.pt` is a good starting point.
2. Put `deformer_s.pt` beside `deformer-studio.exe`, or use **Choose .pt file…** in the app.
3. Open DeFormer Studio and click **Install engine automatically**. This downloads a private Python 3.12 runtime, the exact CUDA-enabled PyTorch 2.15.0+cu132 wheel, NumPy, SciPy, SoundFile and the official DeFormer source. It does not use your system Python.
4. Choose one WAV, FLAC, AIFF or OGG audio file using **Choose audio…** or drag it onto the DeFormer Studio window. The app shows a drop hint while a file is dragged over the window. Multi-file drops are not supported yet. The selected filename and full location are shown below the picker; long paths wrap, the location text can be selected and copied, and hovering it shows the full text. The preflight rejects missing files and files whose audio metadata cannot be read before inference starts.
5. After preflight completes, review the decoded duration, audio format, sample rate, channel count and file size, along with the estimated output requirements and available disk space.
6. Click **Separate audio**.

The app saves the 12 WAV stems and a ZIP file under `Separated` next to the executable. Its activity panel shows model loading, audio preparation, live inference-stage progress, stem exports and ZIP creation. During inference it reports STFT analysis, each encoder stage, each De-Mix attention block, decoder fusion/upsampling, all 12 output heads and inverse STFT. The app displays both overall song progress and a separate progress bar for the current model window. Each run also writes `deformer_studio.log` beside the output.

## Important notes

- Audio is processed locally; the app does not upload songs to a server.
- The first engine setup requires an internet connection and several large downloads.
- **CUDA setup is app-managed:** the installer pins `torch==2.15.0+cu132` from the official PyTorch CUDA 13.2 package index. That PyTorch wheel installs its CUDA user-space runtime and cuDNN dependencies. You do **not** need to separately install the CUDA Toolkit to run this application. See the [PyTorch installation guidance](https://pytorch.org/get-started/locally/) and the [PyTorch prebuilt-package notes](https://docs.hpc.shef.ac.uk/en/latest/stanage/software/apps/pytorch.html).
- **The NVIDIA display driver is separate.** CUDA 13.x requires a compatible NVIDIA driver; the CUDA 13.2 release notes specify driver 580 or newer for minor-version compatibility. The app checks the driver with `nvidia-smi` where available and runs a real CUDA self-test. It cannot silently replace a display driver because that is a system-level installation that may require administrator approval and a Windows restart. Use the [official NVIDIA driver downloads](https://www.nvidia.com/en-us/geforce/drivers/) if the app reports an old or missing driver.
- The **Repair CUDA runtime** button reinstalls the pinned CUDA-enabled PyTorch build and rechecks the runtime. This also repairs an older environment that may contain a CPU-only PyTorch package. If the display driver is missing or too old, update that separately, restart Windows, then reopen the app.
- The app no longer installs TorchAudio just for sample-rate conversion. It uses SciPy's polyphase resampler; the DeFormer source is installed without resolving unused optional dependencies. This prevents a second TorchAudio wheel selection from changing the PyTorch/CUDA package combination.
- Automatic mode requires a successful CUDA self-test and never silently falls back to CPU. Select **Use CPU only (bypass NVIDIA GPU)** to force CPU inference instead. This is a device choice, not just permission to fall back: the inference worker selects CPU before querying or initialising CUDA, even when a compatible NVIDIA GPU is available.
- The worker logs the actual decoded audio duration, sample count, calculated number of model windows, PyTorch CUDA build, GPU model, driver version, compute capability and CUDA self-test result. CPU-only inference is selected explicitly with **Use CPU only (bypass NVIDIA GPU)**; when enabled, the inference worker does not query or initialise CUDA. A 10-second clip should require about four 4-second model windows at 50% overlap. If the app reports 169 windows, the decoded input length is approximately 5 minutes 40 seconds; check the decoded duration and sample-count lines before running again.
- The DeFormer upstream project documents its tested setup on Linux with Python 3.12 and PyTorch 2.15. Windows inference is not listed in its upstream platform matrix, so Windows compatibility is still being validated.
- The model weights are **not** included in this repository. Keep `.pt` files out of Git; `.gitignore` already excludes them.
- DeFormer is licensed CC BY-NC 4.0. Review the upstream terms before using or redistributing the model. See [third-party notices](THIRD-PARTY-NOTICES.md).

## Progress reporting

Inference is divided into overlapping 4-second model windows. Earlier builds only updated the UI after a whole window completed, which could leave the display at `0 of N windows` for a long time. The current worker adds forward hooks to DeFormer's actual model stages. On CUDA, it uses CUDA events so a stage is reported after its queued GPU work has completed; on CPU, it reports when the stage returns. This is stage-level progress, not a claim that the percentage maps exactly to remaining wall-clock time.

## Build checks

The GitHub Actions workflow builds the Windows x64 executable whenever code is pushed to `main` and when manually started. The generated EXE is uploaded as a workflow artifact; it is not committed to the repository.

## Project layout

```text
.
├── .github/workflows/build-windows.yml  # Restore, test and build on Windows
├── source/
│   └── deformer-studio-source-0.2.6.tar.xz # Rust UI, worker and tests
├── .source-overrides/
│   └── apply-patches.ps1                 # Maintained worker/test updates layered on the baseline
├── restore-source.bat                   # Restore source files from archive
├── Cargo.toml                           # Rust dependencies
├── build.bat                            # Restore source and build Windows app
├── README.md                            # Setup and usage
├── CHECKLIST.md                         # Full 438-item feature checklist
├── DEVELOPMENT-STATUS.md                # Active feature and verification status
├── CHANGELOG.md                         # Version history
├── THIRD-PARTY-NOTICES.md               # Upstream attribution and licensing
└── LICENSE                              # MIT license for this wrapper
```

The Rust and Python source files are unpacked into `src/`, `worker.py` and `tests/` by `restore-source.bat`. The source overlay is applied by both the local restore script and GitHub Actions before tests or compilation.

## Development

Restore the archived source files first when working from a fresh clone:

```powershell
.\restore-source.bat
```

The progress-hook regression test uses a small fake model with the same encoder, De-Mix, decoder and 12-output-head structure as DeFormer. It verifies that all stage updates are emitted in order without needing to download the real checkpoint:

```powershell
python -m pip install -r requirements-test.txt
python -m pip install torch --index-url https://download.pytorch.org/whl/cpu
python -m unittest discover -s tests -v
```

The CPU-only PyTorch package is used only by the fake-model progress regression test. It is not the app's inference engine. The app installs its own pinned CUDA-enabled PyTorch build in its private runtime.

Build the Windows desktop app with:

```powershell
cargo build --release
```

To run the app from source:

```powershell
cargo run --release
```

The app downloads and manages its own private Python/PyTorch environment when **Install engine automatically** is clicked. It installs the pinned Windows wheel `torch==2.15.0+cu132`, plus the user-space CUDA runtime and cuDNN packages required by that build. You do not need to separately install the CUDA Toolkit. A compatible NVIDIA display driver remains a system prerequisite and is checked separately; CUDA 13.x minor-version compatibility requires an NVIDIA driver version 580 or later. If the driver is missing or too old, the app provides a link to the official NVIDIA driver download page and explains that installation may require administrator approval and a Windows restart.

The UI distinguishes a successfully installed Python/DeFormer engine from a GPU that has passed the real CUDA self-test. **Repair CUDA runtime** reinstalls the pinned GPU build; **Recheck GPU** reruns diagnostics without reinstalling packages. A compiled release does not require a global Python or Rust installation. Rust and Microsoft's C++ build tools are needed only when compiling the application from source.

## Upstream projects

- DeFormer code: <https://github.com/facebookresearch/DeFormer>
- DeFormer checkpoints: <https://huggingface.co/facebook/DeFormer>
- Rust toolchain: <https://rustup.rs>
- uv Python manager: <https://docs.astral.sh/uv/>
- PyTorch: <https://pytorch.org/>