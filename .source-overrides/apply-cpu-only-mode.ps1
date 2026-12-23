$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
$newline = [Environment]::NewLine
$lf = [string][char]10
$crlf = [string][char]13 + [string][char]10
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)

function Normalize-Lf {
    param([string]$Text)
    return $Text.Replace($crlf, $lf).Replace([string][char]13, $lf)
}

function Replace-Required {
    param([string]$Text, [string]$Old, [string]$New, [string]$Label)
    $Old = Normalize-Lf $Old
    $New = Normalize-Lf $New
    if (!$Text.Contains($Old)) {
        if ($Text.Contains($New)) { return $Text }
        throw "Could not apply CPU-only mode patch: $Label"
    }
    return $Text.Replace($Old, $New)
}

# Rust application: make the toggle a device choice and pass it explicitly.
$mainPath = Join-Path $repoRoot 'src\main.rs'
$main = [System.IO.File]::ReadAllText($mainPath).Replace($crlf, $lf).Replace([string][char]13, $lf)
$main = Replace-Required $main 'allow_cpu_inference' 'force_cpu_inference' 'rename CPU permission state'
$main = Replace-Required $main '    allow_cpu: bool,' '    force_cpu: bool,' 'rename worker argument'

$oldStartGuard = @'
        let gpu_ready = self.engine_info.as_ref().is_some_and(|info| info.cuda_self_test_passed);
        if !gpu_ready && !self.force_cpu_inference {
            self.status = String::from("GPU inference is not ready. Repair the CUDA runtime or update the NVIDIA driver, or explicitly enable slow CPU mode.");
'@
$newStartGuard = @'
        let gpu_ready = self.engine_info.as_ref().is_some_and(|info| info.cuda_self_test_passed);
        if !compute_mode_is_ready(gpu_ready, self.force_cpu_inference) {
            self.status = String::from("GPU inference is not ready. Repair the CUDA runtime or select CPU-only mode to bypass the GPU.");
'@
$main = Replace-Required $main $oldStartGuard $newStartGuard 'separation readiness guard'

$main = Replace-Required $main 'egui::Checkbox::new(&mut self.force_cpu_inference, "Allow slow CPU mode")' 'egui::Checkbox::new(&mut self.force_cpu_inference, "Use CPU only (bypass NVIDIA GPU)")' 'CPU checkbox label'

$oldCpuNote = @'
                ui.label(egui::RichText::new("Only use if CUDA cannot run; CPU processing is very slow.")
                    .small().color(egui::Color32::GRAY));
'@
$newCpuNote = @'
                ui.label(egui::RichText::new(if self.force_cpu_inference {
                    "CPU-only mode is selected. The NVIDIA GPU will not be used; processing may be substantially slower."
                } else {
                    "Automatic mode uses the NVIDIA GPU when its self-test passes."
                }).small().color(egui::Color32::GRAY));
'@
$main = Replace-Required $main $oldCpuNote $newCpuNote 'CPU mode explanation'

$main = Replace-Required $main 'let compute_ready = gpu_ready || self.force_cpu_inference;' 'let compute_ready = compute_mode_is_ready(gpu_ready, self.force_cpu_inference);' 'compute readiness helper'
$main = Replace-Required $main '"GPU check has not passed. Repair the CUDA runtime or update the NVIDIA driver before separating."' '"GPU check has not passed. Repair CUDA, or select CPU-only mode to continue without the GPU."' 'GPU readiness help text'
$main = Replace-Required $main 'let allow_cpu = self.force_cpu_inference;' 'let force_cpu = self.force_cpu_inference;' 'worker launch variable'
$main = Replace-Required $main 'out_dir, allow_cpu, &tx)' 'out_dir, force_cpu, &tx)' 'worker call argument'

$oldCpuLaunch = @'
    if allow_cpu {
        command.arg("--allow-cpu");
    }
    run_command(&mut command, tx)?;
'@
$newCpuLaunch = @'
    command.args(worker_compute_args(force_cpu));
    run_command(&mut command, tx)?;
'@
$main = Replace-Required $main $oldCpuLaunch $newCpuLaunch 'worker command-line CPU mode'

if (!$main.Contains('fn compute_mode_is_ready(')) {
    $helpers = @'
fn compute_mode_is_ready(gpu_ready: bool, force_cpu: bool) -> bool {
    gpu_ready || force_cpu
}

fn worker_compute_args(force_cpu: bool) -> &'static [&'static str] {
    if force_cpu {
        &["--cpu-only"]
    } else {
        &[]
    }
}

'@
    $helpers = Normalize-Lf $helpers
    $anchor = 'fn log(tx: &Sender<AppEvent>, message: impl Into<String>) {'
    if (!$main.Contains($anchor)) { throw "Could not find the Rust compute-mode helper insertion point." }
    $main = $main.Replace($anchor, $helpers + $anchor)
}

if (!$main.Contains('mod compute_mode_tests {')) {
    $tests = @'
#[cfg(test)]
mod compute_mode_tests {
    use super::*;

    #[test]
    fn cpu_only_mode_is_available_without_a_working_gpu() {
        assert!(compute_mode_is_ready(false, true));
    }

    #[test]
    fn automatic_mode_requires_a_successful_gpu_self_test() {
        assert!(compute_mode_is_ready(true, false));
        assert!(!compute_mode_is_ready(false, false));
    }

    #[test]
    fn cpu_only_mode_passes_an_explicit_worker_argument() {
        assert_eq!(worker_compute_args(true), &["--cpu-only"]);
        assert!(worker_compute_args(false).is_empty());
    }
}

'@
    $tests = Normalize-Lf $tests
    $anchor = '#[cfg(test)]' + $lf + 'mod audio_selection_reset_tests {'
    if (!$main.Contains($anchor)) { throw "Could not find the Rust compute-mode test insertion point." }
    $main = $main.Replace($anchor, $tests + $anchor)
}
[System.IO.File]::WriteAllText($mainPath, $main.Replace($lf, $newline), $utf8NoBom)

# Worker: never probe or initialise CUDA when CPU-only was explicitly selected.
$workerPath = Join-Path $repoRoot 'worker.py'
$worker = [System.IO.File]::ReadAllText($workerPath).Replace($crlf, $lf).Replace([string][char]13, $lf)
$worker = Replace-Required $worker 'def __init__(self, torch_module, total_windows: int):' 'def __init__(self, torch_module, total_windows: int, *, use_cuda: bool):' 'progress reporter device argument'
$worker = Replace-Required $worker 'self.cuda_enabled = bool(torch_module.cuda.is_available())' 'self.cuda_enabled = bool(use_cuda)' 'progress reporter selected device'
$worker = Replace-Required $worker 'def configure_compute_device(torch, allow_cpu: bool) -> str:' 'def configure_compute_device(torch, force_cpu: bool) -> str:' 'worker device-selection signature'
$worker = Replace-Required $worker '"""Select a verified CUDA device, or require explicit consent for slow CPU inference."""' '"""Choose CPU explicitly or select CUDA only after a real self-test."""' 'worker device-selection documentation'

$oldDevicePreamble = @'
    log(f"PyTorch version: {torch.__version__}")
    log(f"PyTorch CUDA build: {torch.version.cuda or 'CPU-only'}")
    cuda_available = bool(torch.cuda.is_available())
'@
$newDevicePreamble = @'
    log(f"PyTorch version: {torch.__version__}")
    log(f"PyTorch CUDA build: {torch.version.cuda or 'CPU-only'}")
    if force_cpu:
        thread_count = max(1, min(8, os.cpu_count() or 4))
        torch.set_num_threads(thread_count)
        log(
            f"CPU-only mode selected explicitly; CUDA will not be queried or used. "
            f"Using {thread_count} PyTorch CPU threads.",
            "WARNING",
        )
        return "cpu"

    cuda_available = bool(torch.cuda.is_available())
'@
$worker = Replace-Required $worker $oldDevicePreamble $newDevicePreamble 'early CPU-only return'

$worker = Replace-Required $worker 'if not allow_cpu:' 'if not force_cpu:' 'automatic-mode CUDA guard'
$worker = $worker.Replace("To deliberately continue on CPU, enable 'Allow slow CPU mode' in the app.", "To continue without NVIDIA CUDA, select 'Use CPU only' in the app.")

$oldNoCudaFallback = @'
        if not force_cpu:
            raise RuntimeError(
                "NVIDIA CUDA is unavailable, so DeFormer would run on the CPU. "
                "CPU inference is extremely slow. Update your NVIDIA driver (PyTorch CUDA 13.2 requires "
                "driver 580 or newer), restart DeFormer Studio, and try again. "
                "To continue without NVIDIA CUDA, select 'Use CPU only' in the app."
            )
        thread_count = max(1, min(8, os.cpu_count() or 4))
        torch.set_num_threads(thread_count)
        log(f"CPU mode explicitly enabled; using {thread_count} PyTorch CPU threads.", "WARNING")
        return "cpu"
'@
$newNoCudaFallback = @'
        raise RuntimeError(
            "NVIDIA CUDA is unavailable, so automatic mode cannot start inference. "
            "Update your NVIDIA driver (PyTorch CUDA 13.2 requires driver 580 or newer), "
            "restart DeFormer Studio, or select 'Use CPU only' to bypass the GPU."
        )
'@
$worker = Replace-Required $worker $oldNoCudaFallback $newNoCudaFallback 'remove implicit CPU fallback when CUDA is unavailable'

$oldCudaFallback = @'
        if allow_cpu:
            thread_count = max(1, min(8, os.cpu_count() or 4))
            torch.set_num_threads(thread_count)
            log(f"Explicit CPU fallback is enabled; continuing with {thread_count} CPU threads.", "WARNING")
            return "cpu"
        raise RuntimeError(
            "CUDA was detected, but the GPU self-test failed. The app will not silently fall back to "
            "the CPU. Check the activity log, update your NVIDIA driver, and reinstall the engine if needed. "
            "To allow a slow CPU fallback, enable 'Allow slow CPU mode' in the app."
        ) from error
'@
$newCudaFallback = @'
        raise RuntimeError(
            "CUDA was detected, but the GPU self-test failed. The app will not silently switch devices. "
            "Check the activity log, update your NVIDIA driver, and reinstall the engine if needed. "
            "To run without the GPU, select 'Use CPU only' in the app."
        ) from error
'@
$worker = Replace-Required $worker $oldCudaFallback $newCudaFallback 'remove implicit CPU fallback after failed GPU self-test'

$worker = Replace-Required $worker 'device = configure_compute_device(torch, allow_cpu=args.allow_cpu)' 'device = configure_compute_device(torch, force_cpu=args.cpu_only)' 'pass CPU-only command-line flag'
$worker = Replace-Required $worker 'reporter = ModelProgressReporter(torch, total_windows)' 'reporter = ModelProgressReporter(torch, total_windows, use_cuda=device.startswith("cuda"))' 'report selected device to progress reporter'

$oldCpuParser = @'
    parser.add_argument(
        "--allow-cpu",
        action="store_true",
        help="allow very slow CPU inference when CUDA is not available",
    )
'@
$newCpuParser = @'
    parser.add_argument(
        "--cpu-only",
        action="store_true",
        help="force CPU inference and bypass NVIDIA CUDA",
    )
'@
$worker = Replace-Required $worker $oldCpuParser $newCpuParser 'CPU-only CLI flag'
if ($worker.Contains('allow_cpu') -or $worker.Contains('args.allow_cpu')) {
    throw "The worker still contains obsolete allow-cpu logic."
}
[System.IO.File]::WriteAllText($workerPath, $worker.Replace($lf, $newline), $utf8NoBom)

# Tests: cover CPU-only behaviour even when a CUDA-capable build/GPU is present.
$progressTestPath = Join-Path $repoRoot 'tests\test_progress_hooks.py'
$progressTests = [System.IO.File]::ReadAllText($progressTestPath).Replace($crlf, $lf).Replace([string][char]13, $lf)
if (!$progressTests.Contains("import tempfile" + $lf)) {
    $progressTests = Replace-Required $progressTests ("import io" + $lf) ("import io" + $lf + "import tempfile" + $lf) 'temporary-directory test import'
}
$progressTests = Replace-Required $progressTests 'WORKER.configure_compute_device(fake_torch, allow_cpu=False)' 'WORKER.configure_compute_device(fake_torch, force_cpu=False)' 'automatic-mode worker unit test'
$progressTests = Replace-Required $progressTests 'WORKER.configure_compute_device(fake_torch, allow_cpu=True)' 'WORKER.configure_compute_device(fake_torch, force_cpu=True)' 'CPU-only worker unit test'
$progressTests = Replace-Required $progressTests 'WORKER.ModelProgressReporter(torch, total_windows=1)' 'WORKER.ModelProgressReporter(torch, total_windows=1, use_cuda=False)' 'progress reporter test device'
$progressTests = Replace-Required $progressTests 'def test_cuda_unavailable_requires_explicit_cpu_consent(self) -> None:' 'def test_automatic_mode_requires_cuda_when_cpu_only_is_not_selected(self) -> None:' 'automatic-mode test name'
$progressTests = Replace-Required $progressTests 'def test_cpu_mode_can_be_enabled_explicitly(self) -> None:' 'def test_cpu_only_mode_can_be_selected_without_cuda(self) -> None:' 'CPU-only test name'

if (!$progressTests.Contains('def test_cpu_only_mode_bypasses_cuda_even_when_a_gpu_is_available(')) {
    $newProgressTests = @'
    def test_cpu_only_mode_bypasses_cuda_even_when_a_gpu_is_available(self) -> None:
        thread_counts: list[int] = []

        def unexpected_cuda_probe() -> bool:
            raise AssertionError("CPU-only mode must not probe or initialise CUDA.")

        fake_torch = SimpleNamespace(
            __version__="test-cuda-build",
            version=SimpleNamespace(cuda="13.2"),
            cuda=SimpleNamespace(is_available=unexpected_cuda_probe),
            set_num_threads=lambda count: thread_counts.append(count),
        )
        device = WORKER.configure_compute_device(fake_torch, force_cpu=True)

        self.assertEqual(device, "cpu")
        self.assertEqual(len(thread_counts), 1)
        self.assertGreaterEqual(thread_counts[0], 1)
        self.assertLessEqual(thread_counts[0], 8)

    def test_cpu_only_cli_flag_is_accepted_and_forwarded_to_separation(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            audio = root / "input.wav"
            checkpoint = root / "deformer_s.pt"
            output = root / "output"
            audio.touch()
            checkpoint.touch()

            with patch.object(WORKER, "run_separation") as run_separation:
                with patch("sys.argv", [
                    "worker.py",
                    "--input", str(audio),
                    "--checkpoint", str(checkpoint),
                    "--output", str(output),
                    "--cpu-only",
                ]):
                    status = WORKER.main()

            self.assertEqual(status, 0)
            self.assertTrue(run_separation.call_args.args[0].cpu_only)

    def test_cpu_progress_reporting_uses_the_selected_device_not_gpu_availability(self) -> None:
        fake_torch = SimpleNamespace(
            cuda=SimpleNamespace(is_available=lambda: True),
        )
        reporter = WORKER.ModelProgressReporter(fake_torch, total_windows=1, use_cuda=False)
        try:
            self.assertFalse(reporter.cuda_enabled)
            self.assertIsNone(reporter._thread)
        finally:
            reporter.close()

'@
    $newProgressTests = Normalize-Lf $newProgressTests
    $anchor = '    def test_all_model_stages_report_monotonic_progress(self) -> None:'
    if (!$progressTests.Contains($anchor)) { throw "Could not find the CPU-only worker test insertion point." }
    $progressTests = $progressTests.Replace($anchor, $newProgressTests + $anchor)
}
[System.IO.File]::WriteAllText($progressTestPath, $progressTests.Replace($lf, $newline), $utf8NoBom)
Write-Output "Applied explicit CPU-only device selection and regression tests."
