$ErrorActionPreference = 'Stop'

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$workerPath = Join-Path $repoRoot 'worker.py'
$testPath = Join-Path $repoRoot 'tests\test_audio_preflight.py'
$newline = [string][char]10
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

if (!(Test-Path -LiteralPath $workerPath)) {
    throw "The restored worker.py file is missing."
}
if (!(Test-Path -LiteralPath $testPath)) {
    throw "The restored audio preflight test file is missing."
}

$worker = [System.IO.File]::ReadAllText($workerPath)
$worker = $worker.Replace(([string][char]13 + [string][char]10), $newline)

if (!$worker.Contains('def _validate_riff_wave_container(')) {
    $helper = @'
def _validate_riff_wave_container(input_path: Path, file_size: int) -> None:
    """Reject WAV files whose RIFF/container chunks extend beyond the actual file.

    libsndfile can expose a shortened frame count for a PCM WAV whose data was
    truncated after its header was written. Checking the RIFF declaration keeps
    preflight from treating that damaged file as a valid, shorter recording.
    Other containers (including RF64) are validated by the audio decoder.
    """
    try:
        with input_path.open("rb") as source:
            header = source.read(12)
            if len(header) < 12 or header[:4] != b"RIFF" or header[8:12] != b"WAVE":
                return

            declared_riff_size = int.from_bytes(header[4:8], byteorder="little", signed=False)
            if declared_riff_size == 0xFFFFFFFF:  # RF64-style sentinel; use libsndfile validation.
                return

            declared_file_size = declared_riff_size + 8
            if declared_file_size > file_size:
                raise ValueError(
                    "The WAV file appears truncated: its RIFF header declares "
                    f"{declared_file_size:,} bytes, but only {file_size:,} bytes are present."
                )
            if declared_file_size < 12:
                raise ValueError("The WAV file has an invalid RIFF container length.")

            offset = 12
            has_data_chunk = False
            while offset + 8 <= declared_file_size:
                source.seek(offset)
                chunk_header = source.read(8)
                if len(chunk_header) != 8:
                    raise ValueError("The WAV file is truncated inside a chunk header.")

                chunk_id = chunk_header[:4]
                chunk_size = int.from_bytes(chunk_header[4:8], byteorder="little", signed=False)
                chunk_start = offset + 8
                chunk_end = chunk_start + chunk_size
                if chunk_end > declared_file_size or chunk_end > file_size:
                    label = chunk_id.decode("ascii", errors="replace").strip() or "unknown"
                    raise ValueError(
                        f"The WAV file appears truncated: its {label!r} chunk declares "
                        f"{chunk_size:,} data bytes beyond the available file contents."
                    )

                if chunk_id == b"data":
                    has_data_chunk = True

                next_offset = chunk_end + (chunk_size & 1)
                if next_offset > declared_file_size or next_offset > file_size:
                    raise ValueError("The WAV file is truncated before the end of a padded chunk.")
                offset = next_offset

            if not has_data_chunk:
                raise ValueError("The WAV file does not contain a valid audio data chunk.")
    except OSError as error:
        raise ValueError(f"Could not validate the WAV container: {error}") from error


'@
    $helper = $helper.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10) + $newline + $newline
    $signature = 'def inspect_audio_file(input_path: Path, output_dir: Path | None = None) -> dict:' + $newline
    if (!$worker.Contains($signature)) {
        throw "Could not find the audio preflight insertion point in worker.py."
    }
    $worker = $worker.Replace($signature, $helper + $signature)
}

$preflightCall = '_validate_riff_wave_container(input_path, int(stat.st_size))'
if (!$worker.Contains($preflightCall)) {
    $oldStatBlock = @'
    stat = input_path.stat()
    if stat.st_size <= 0:
        raise ValueError("The selected audio file is empty.")

    try:
'@
    $newStatBlock = @'
    stat = input_path.stat()
    if stat.st_size <= 0:
        raise ValueError("The selected audio file is empty.")

    _validate_riff_wave_container(input_path, int(stat.st_size))

    try:
'@
    $oldStatBlock = $oldStatBlock.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
    $newStatBlock = $newStatBlock.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
    if (!$worker.Contains($oldStatBlock)) {
        throw "Could not find the audio preflight validation block in worker.py."
    }
    $worker = $worker.Replace($oldStatBlock, $newStatBlock)
}

[System.IO.File]::WriteAllText($workerPath, $worker, $utf8NoBom)

$tests = [System.IO.File]::ReadAllText($testPath)
$tests = $tests.Replace(([string][char]13 + [string][char]10), $newline)
if (!$tests.Contains('import builtins' + $newline)) {
    $importAnchor = 'import contextlib' + $newline
    if (!$tests.Contains($importAnchor)) {
        throw "Could not find the audio test import section."
    }
    $tests = $tests.Replace($importAnchor, 'import builtins' + $newline + $importAnchor)
}

if (!$tests.Contains('def test_truncated_wav_is_rejected_before_inference_imports(')) {
    $newTests = @'
    def test_truncated_wav_is_rejected_before_inference_imports(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            audio = root / "truncated.wav"
            self._write_audio(audio, seconds=1.0)
            original = audio.read_bytes()
            audio.write_bytes(original[:-2])

            original_import = builtins.__import__

            def reject_torch_import(name, *args, **kwargs):
                if name == "torch" or name.startswith("torch."):
                    raise AssertionError("Audio preflight must not import PyTorch or start inference.")
                return original_import(name, *args, **kwargs)

            with patch("builtins.__import__", side_effect=reject_torch_import):
                with self.assertRaisesRegex(ValueError, "appears truncated"):
                    worker.inspect_audio_file(audio, root)

    def test_unrecognised_corrupt_audio_has_actionable_error(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            audio = root / "corrupt.wav"
            audio.write_bytes(b"not an audio container" * 8)

            with self.assertRaisesRegex(ValueError, "corrupt or use an unsupported codec"):
                worker.inspect_audio_file(audio, root)

    def test_missing_audio_file_is_rejected_before_metadata_read(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            audio = root / "missing.wav"

            with self.assertRaisesRegex(FileNotFoundError, "Input audio file not found"):
                worker.inspect_audio_file(audio, root)

    def test_unreadable_audio_file_has_actionable_error(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            audio = root / "unreadable.wav"
            self._write_audio(audio, seconds=1.0)

            with patch("soundfile.info", side_effect=PermissionError("Access is denied")):
                with self.assertRaisesRegex(ValueError, "Could not read audio metadata"):
                    worker.inspect_audio_file(audio, root)

'@
    $newTests = $newTests.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10) + $newline + $newline
    $testAnchor = '    def test_empty_file_is_rejected(self) -> None:' + $newline
    if (!$tests.Contains($testAnchor)) {
        throw "Could not find the audio preflight test insertion point."
    }
    $tests = $tests.Replace($testAnchor, $newTests + $testAnchor)
}

[System.IO.File]::WriteAllText($testPath, $tests, $utf8NoBom)
Write-Output "Applied the WAV integrity preflight patch."


# Keep the selected source path visible in the app, not just its basename.
$mainPath = Join-Path $repoRoot 'src\main.rs'
if (!(Test-Path -LiteralPath $mainPath)) {
    throw "The restored Rust application source is missing."
}
$main = [System.IO.File]::ReadAllText($mainPath)
$main = $main.Replace(([string][char]13 + [string][char]10), $newline)

if (!$main.Contains('fn audio_path_display(path: &Path) -> String {')) {
    $oldSelection = @'
                    match &self.selected_audio {
                        Some(path) => ui.label(path.file_name().and_then(|s| s.to_str()).unwrap_or("Selected audio")),
                        None => ui.label(egui::RichText::new("No audio selected").color(egui::Color32::GRAY)),
                    };
                });
'@
    $newSelection = @'
                    match &self.selected_audio {
                        Some(path) => ui.label(path.file_name().and_then(|s| s.to_str()).unwrap_or("Selected audio")),
                        None => ui.label(egui::RichText::new("No audio selected").color(egui::Color32::GRAY)),
                    };
                });
                if let Some(path) = &self.selected_audio {
                    let full_path = audio_path_display(path);
                    ui.add(
                        egui::Label::new(
                            egui::RichText::new(format!("Location: {full_path}"))
                                .small()
                                .color(egui::Color32::GRAY),
                        )
                        .wrap()
                        .selectable(true),
                    )
                    .on_hover_text(&full_path);
                }
'@
    $oldSelection = $oldSelection.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
    $newSelection = $newSelection.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
    if (!$main.Contains($oldSelection)) {
        throw "Could not find the selected-audio UI block in src/main.rs."
    }
    $main = $main.Replace($oldSelection, $newSelection)

    $helper = @'
fn audio_path_display(path: &Path) -> String {
    // PathBuf keeps the operating-system path intact; convert only for display.
    // This preserves ordinary Unicode names and does not shorten long paths.
    path.to_string_lossy().into_owned()
}

#[cfg(test)]
mod audio_path_display_tests {
    use super::{audio_path_display, PathBuf};

    #[test]
    fn audio_path_display_preserves_unicode_spaces_and_punctuation() {
        let original = r"C:\Audio Imports\東京 - café\mix #2.wav";
        assert_eq!(audio_path_display(&PathBuf::from(original)), original);
    }

    #[test]
    fn audio_path_display_does_not_truncate_long_paths() {
        let mut path = PathBuf::from(r"C:\Audio Imports");
        for index in 0..8 {
            path.push(format!("long directory {index:02} {}", "x".repeat(30)));
        }
        path.push("very long mixdown.wav");

        let displayed = audio_path_display(&path);
        assert!(displayed.len() > 260, "expected a path longer than MAX_PATH");
        assert!(displayed.ends_with("very long mixdown.wav"));
    }
}

'@
    $helper = $helper.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10) + $newline + $newline
    $mainAnchor = 'fn main() -> eframe::Result<()> {' + $newline
    if (!$main.Contains($mainAnchor)) {
        throw "Could not find the Rust main() insertion point."
    }
    $main = $main.Replace($mainAnchor, $helper + $mainAnchor)
}

[System.IO.File]::WriteAllText($mainPath, $main, $utf8NoBom)
Write-Output "Applied the full audio-path display patch."


# Keep the decoded source metadata in one testable presentation model.
if (!$main.Contains('fn audio_metadata_rows(info: &AudioPreflight)')) {
    $oldGrid = @'
                    egui::Grid::new("audio_preflight_grid").num_columns(2).spacing([18.0, 4.0]).show(ui, |ui| {
                        ui.label("Duration"); ui.label(format_duration(info.duration_seconds)); ui.end_row();
                        ui.label("Audio format"); ui.label(format!("{} · {}", info.format, info.subtype)); ui.end_row();
                        ui.label("Sample rate"); ui.label(format!("{} Hz", info.sample_rate)); ui.end_row();
                        ui.label("Channels"); ui.label(format!("{}", info.channels)); ui.end_row();
                        ui.label("Audio frames"); ui.label(format!("{}", info.frames)); ui.end_row();
                        ui.label("File size"); ui.label(format_bytes(info.file_size_bytes)); ui.end_row();
                        ui.label("Estimated model windows"); ui.label(format!("{} × {:.1}s, 50% overlap", info.estimated_windows, info.segment_seconds)); ui.end_row();
                        ui.label("Estimated output size"); ui.label(format_bytes(info.estimated_output_bytes)); ui.end_row();
                        ui.label("Free space on output drive"); ui.label(format_bytes(info.available_disk_bytes)); ui.end_row();
                    });
'@
    $newGrid = @'
                    egui::Grid::new("audio_preflight_grid").num_columns(2).spacing([18.0, 4.0]).show(ui, |ui| {
                        for (label, value) in audio_metadata_rows(info) {
                            ui.label(label);
                            ui.label(value);
                            ui.end_row();
                        }
                    });
'@
    $oldGrid = $oldGrid.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
    $newGrid = $newGrid.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
    if (!$main.Contains($oldGrid)) {
        throw "Could not find the existing audio metadata grid in src/main.rs."
    }
    $main = $main.Replace($oldGrid, $newGrid)

    $helper = @'
fn audio_metadata_rows(info: &AudioPreflight) -> [(&'static str, String); 9] {
    [
        ("Duration", format_duration(info.duration_seconds)),
        ("Audio format", format!("{} · {}", info.format, info.subtype)),
        ("Sample rate", format!("{} Hz", info.sample_rate)),
        ("Channels", info.channels.to_string()),
        ("Audio frames", info.frames.to_string()),
        ("File size", format_bytes(info.file_size_bytes)),
        (
            "Estimated model windows",
            format!("{} × {:.1}s, 50% overlap", info.estimated_windows, info.segment_seconds),
        ),
        ("Estimated output size", format_bytes(info.estimated_output_bytes)),
        ("Free space on output drive", format_bytes(info.available_disk_bytes)),
    ]
}

#[cfg(test)]
mod audio_metadata_display_tests {
    use super::{audio_metadata_rows, AudioPreflight};

    fn sample_preflight() -> AudioPreflight {
        AudioPreflight {
            source_path: String::from(r"C:\Audio Imports\mix.wav"),
            file_name: String::from("mix.wav"),
            duration_seconds: 125.4,
            frames: 6_019_200,
            sample_rate: 48_000,
            channels: 2,
            format: String::from("WAV"),
            subtype: String::from("PCM_16"),
            file_size_bytes: 1_572_864,
            estimated_windows: 4,
            model_sample_rate: 44_100,
            segment_seconds: 4.0,
            estimated_output_bytes: 9_000_000,
            available_disk_bytes: 2_147_483_648,
            disk_space_ok: true,
            warnings: Vec::new(),
        }
    }

    #[test]
    fn shows_all_required_audio_metadata_fields() {
        let rows = audio_metadata_rows(&sample_preflight());

        assert_eq!(rows[0], ("Duration", String::from("2m 05s")));
        assert_eq!(rows[2], ("Sample rate", String::from("48000 Hz")));
        assert_eq!(rows[3], ("Channels", String::from("2")));
        assert_eq!(rows[5], ("File size", String::from("1.5 MB")));
    }

    #[test]
    fn keeps_audio_format_and_preflight_estimates_in_the_metadata_table() {
        let rows = audio_metadata_rows(&sample_preflight());

        assert_eq!(rows[1], ("Audio format", String::from("WAV · PCM_16")));
        assert_eq!(rows[6], ("Estimated model windows", String::from("4 × 4.0s, 50% overlap")));
        assert_eq!(rows[7].0, "Estimated output size");
        assert_eq!(rows[8].0, "Free space on output drive");
    }
}

'@
    $helper = $helper.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10) + $newline + $newline
    $metadataAnchor = 'fn format_bytes(bytes: u64) -> String {' + $newline
    if (!$main.Contains($metadataAnchor)) {
        throw "Could not find the audio metadata helper insertion point in src/main.rs."
    }
    $main = $main.Replace($metadataAnchor, $helper + $metadataAnchor)
}

[System.IO.File]::WriteAllText($mainPath, $main, $utf8NoBom)
Write-Output "Applied the testable audio metadata display patch."


# Accept a single supported audio file dropped onto the desktop app.
$mainPath = Join-Path $repoRoot 'src\main.rs'
if (!(Test-Path -LiteralPath $mainPath)) {
    throw "The restored Rust application source is missing."
}
$main = [System.IO.File]::ReadAllText($mainPath)
$main = $main.Replace(([string][char]13 + [string][char]10), $newline)

if (!$main.Contains('fn is_supported_audio_path(path: &Path) -> bool {')) {
    $helper = @'
fn is_supported_audio_path(path: &Path) -> bool {
    path.extension()
        .and_then(|extension| extension.to_str())
        .map(|extension| {
            matches!(
                extension.to_ascii_lowercase().as_str(),
                "wav" | "flac" | "aiff" | "aif" | "ogg"
            )
        })
        .unwrap_or(false)
}

#[cfg(test)]
mod audio_drag_and_drop_tests {
    use super::{is_supported_audio_path, PathBuf};

    #[test]
    fn accepts_all_audio_formats_offered_by_the_file_picker() {
        for name in ["track.wav", "track.FLAC", "track.aiff", "track.aif", "track.ogg"] {
            assert!(is_supported_audio_path(&PathBuf::from(name)), "{name}");
        }
    }

    #[test]
    fn rejects_formats_the_audio_picker_does_not_offer() {
        for name in ["track.mp3", "track.m4a", "notes.txt", "track"] {
            assert!(!is_supported_audio_path(&PathBuf::from(name)), "{name}");
        }
    }
}

'@
    $helper = $helper.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10) + $newline + $newline
    $helperAnchor = 'fn audio_path_display(path: &Path) -> String {' + $newline
    if (!$main.Contains($helperAnchor)) {
        throw "Could not find the audio path helper insertion point in src/main.rs."
    }
    $main = $main.Replace($helperAnchor, $helper + $helperAnchor)
}

if (!$main.Contains('fn select_audio_file(&mut self, path: PathBuf, source: &str) {')) {
    $selectionMethod = @'
    fn select_audio_file(&mut self, path: PathBuf, source: &str) {
        self.selected_audio = Some(path.clone());
        self.audio_preflight = None;
        self.output_dir = None;
        self.last_error = None;
        self.logs.push(format!("Selected audio via {source}: {}", path.display()));

        if self.engine_ready {
            self.start_audio_preflight();
        } else {
            self.status = String::from("Audio selected. Install the engine to inspect it.");
        }
    }

'@
    $selectionMethod = $selectionMethod.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10) + $newline + $newline
    $separationAnchor = '    fn start_separation(&mut self) {' + $newline
    if (!$main.Contains($separationAnchor)) {
        throw "Could not find the DeFormer separation method insertion point."
    }
    $main = $main.Replace($separationAnchor, $selectionMethod + $separationAnchor)
}

$pickerOld = @'
                        {
                            self.selected_audio = Some(path);
                            self.audio_preflight = None;
                            self.output_dir = None;
                            self.last_error = None;
                            if self.engine_ready {
                                self.start_audio_preflight();
                            } else {
                                self.status = String::from("Audio selected. Install the engine to inspect it.");
                            }
                        }
'@
$pickerNew = @'
                        {
                            self.select_audio_file(path, "file picker");
                        }
'@
$pickerOld = $pickerOld.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
$pickerNew = $pickerNew.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
if ($main.Contains($pickerOld)) {
    $main = $main.Replace($pickerOld, $pickerNew)
} elseif (!$main.Contains('self.select_audio_file(path, "file picker");')) {
    throw "Could not find the audio picker selection block."
}

$updateStart = '    fn update(&mut self, ctx: &egui::Context, _frame: &mut eframe::Frame) {' + $newline
$dropHandler = @'
    fn update(&mut self, ctx: &egui::Context, _frame: &mut eframe::Frame) {
        let hovering_external_file = ctx.input(|input| !input.raw.hovered_files.is_empty());
        let dropped_files = ctx.input(|input| input.raw.dropped_files.clone());
        if !dropped_files.is_empty() {
            if self.state == AppState::Busy {
                self.logs.push(String::from("Ignored a dropped file because the app is busy."));
            } else if dropped_files.len() != 1 {
                self.status = String::from("Drop one audio file at a time. Multi-file importing is not supported yet.");
                self.last_error = Some(self.status.clone());
            } else if let Some(path) = dropped_files[0].path.clone() {
                if is_supported_audio_path(&path) {
                    self.select_audio_file(path, "drag and drop");
                } else {
                    self.status = String::from("Unsupported audio format. Drop a WAV, FLAC, AIFF or OGG file.");
                    self.last_error = Some(self.status.clone());
                }
            } else {
                self.status = String::from("Could not access the dropped file path. Use Choose audio… instead.");
                self.last_error = Some(self.status.clone());
            }
        }
'@
$dropHandler = $dropHandler.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
if (!$main.Contains('let hovering_external_file = ctx.input(|input| !input.raw.hovered_files.is_empty());')) {
    if (!$main.Contains($updateStart)) {
        throw "Could not find the desktop update method insertion point."
    }
    $main = $main.Replace($updateStart, $dropHandler + $newline)
}

$repaintAnchor = '        if self.state == AppState::Busy {' + $newline + '            ctx.request_repaint_after(Duration::from_millis(150));' + $newline + '        }' + $newline
$repaintReplacement = $repaintAnchor + $newline
if (!$main.Contains('let hovering_external_file = ctx.input(|input| !input.raw.hovered_files.is_empty());')) {
    throw "The drop handler was not inserted."
}
if (!$main.Contains('Drop one WAV, FLAC, AIFF or OGG file here to import it.')) {
    $visualCue = @'
                ui.heading("1. Audio file");
                ui.add_space(6.0);
                if hovering_external_file {
                    ui.colored_label(
                        egui::Color32::LIGHT_BLUE,
                        egui::RichText::new("Drop one WAV, FLAC, AIFF or OGG file here to import it.").strong(),
                    );
                }
'@
    $visualCue = $visualCue.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10) + $newline + $newline
    $headingAnchor = '                ui.heading("1. Audio file");' + $newline + '                ui.add_space(6.0);' + $newline
    if (!$main.Contains($headingAnchor)) {
        throw "Could not find the audio picker heading for the drop affordance."
    }
    $main = $main.Replace($headingAnchor, $visualCue)
}

[System.IO.File]::WriteAllText($mainPath, $main, $utf8NoBom)
Write-Output "Applied single-file audio drag-and-drop support."


# Make the OS drop-event decisions independently testable.
$mainPath = Join-Path $repoRoot 'src\main.rs'
if (!(Test-Path -LiteralPath $mainPath)) {
    throw "The restored Rust application source is missing."
}
$main = [System.IO.File]::ReadAllText($mainPath)
$main = $main.Replace(([string][char]13 + [string][char]10), $newline)

if (!$main.Contains('fn classify_audio_drop(paths: &[Option<PathBuf>], is_busy: bool) -> AudioDropDecision {')) {
    $decisionHelpers = @'
#[derive(Debug, PartialEq, Eq)]
enum AudioDropDecision {
    NoDrop,
    IgnoredBusy,
    MultipleFiles,
    MissingPath,
    UnsupportedFormat,
    Select(PathBuf),
}

fn classify_audio_drop(paths: &[Option<PathBuf>], is_busy: bool) -> AudioDropDecision {
    if paths.is_empty() {
        return AudioDropDecision::NoDrop;
    }
    if is_busy {
        return AudioDropDecision::IgnoredBusy;
    }
    if paths.len() != 1 {
        return AudioDropDecision::MultipleFiles;
    }

    let Some(path) = paths[0].as_ref() else {
        return AudioDropDecision::MissingPath;
    };
    if !is_supported_audio_path(path) {
        return AudioDropDecision::UnsupportedFormat;
    }

    AudioDropDecision::Select(path.clone())
}

#[cfg(test)]
mod audio_drop_decision_tests {
    use super::{classify_audio_drop, AudioDropDecision, PathBuf};

    #[test]
    fn does_nothing_when_no_file_was_dropped() {
        assert_eq!(
            classify_audio_drop(&[], false),
            AudioDropDecision::NoDrop,
        );
    }

    #[test]
    fn ignores_drops_while_busy_before_other_validation() {
        let paths = vec![
            Some(PathBuf::from("first.wav")),
            Some(PathBuf::from("second.wav")),
        ];
        assert_eq!(
            classify_audio_drop(&paths, true),
            AudioDropDecision::IgnoredBusy,
        );
    }

    #[test]
    fn rejects_multiple_dropped_files() {
        let paths = vec![
            Some(PathBuf::from("first.wav")),
            Some(PathBuf::from("second.flac")),
        ];
        assert_eq!(
            classify_audio_drop(&paths, false),
            AudioDropDecision::MultipleFiles,
        );
    }

    #[test]
    fn reports_a_dropped_item_without_a_filesystem_path() {
        assert_eq!(
            classify_audio_drop(&[None], false),
            AudioDropDecision::MissingPath,
        );
    }

    #[test]
    fn rejects_unsupported_dropped_extensions() {
        assert_eq!(
            classify_audio_drop(&[Some(PathBuf::from("track.mp3"))], false),
            AudioDropDecision::UnsupportedFormat,
        );
    }

    #[test]
    fn accepts_one_supported_path_without_changing_it() {
        let path = PathBuf::from(r"C:\Users\Music\café_日本語 live mix.OGG");
        assert_eq!(
            classify_audio_drop(&[Some(path.clone())], false),
            AudioDropDecision::Select(path),
        );
    }
}

'@
    $decisionHelpers = $decisionHelpers.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10) + $newline + $newline
    $validatorAnchor = 'fn is_supported_audio_path(path: &Path) -> bool {' + $newline
    if (!$main.Contains($validatorAnchor)) {
        throw "Could not find the supported-audio validator insertion point."
    }
    $main = $main.Replace($validatorAnchor, $decisionHelpers + $validatorAnchor)
}

$oldDropHandler = @'
        let hovering_external_file = ctx.input(|input| !input.raw.hovered_files.is_empty());
        let dropped_files = ctx.input(|input| input.raw.dropped_files.clone());
        if !dropped_files.is_empty() {
            if self.state == AppState::Busy {
                self.logs.push(String::from("Ignored a dropped file because the app is busy."));
            } else if dropped_files.len() != 1 {
                self.status = String::from("Drop one audio file at a time. Multi-file importing is not supported yet.");
                self.last_error = Some(self.status.clone());
            } else if let Some(path) = dropped_files[0].path.clone() {
                if is_supported_audio_path(&path) {
                    self.select_audio_file(path, "drag and drop");
                } else {
                    self.status = String::from("Unsupported audio format. Drop a WAV, FLAC, AIFF or OGG file.");
                    self.last_error = Some(self.status.clone());
                }
            } else {
                self.status = String::from("Could not access the dropped file path. Use Choose audio… instead.");
                self.last_error = Some(self.status.clone());
            }
        }
        self.process_events();
'@
$newDropHandler = @'
        self.process_events();
        let (hovering_external_file, dropped_paths) = ctx.input(|input| {
            (
                !input.raw.hovered_files.is_empty(),
                input.raw.dropped_files.iter().map(|file| file.path.clone()).collect::<Vec<_>>(),
            )
        });
        match classify_audio_drop(&dropped_paths, self.state == AppState::Busy) {
            AudioDropDecision::NoDrop => {}
            AudioDropDecision::IgnoredBusy => {
                self.logs.push(String::from("Ignored a dropped file because the app is busy."));
            }
            AudioDropDecision::MultipleFiles => {
                self.status = String::from("Drop one audio file at a time. Multi-file importing is not supported yet.");
                self.last_error = Some(self.status.clone());
            }
            AudioDropDecision::MissingPath => {
                self.status = String::from("Could not access the dropped file path. Use Choose audio… instead.");
                self.last_error = Some(self.status.clone());
            }
            AudioDropDecision::UnsupportedFormat => {
                self.status = String::from("Unsupported audio format. Drop a WAV, FLAC, AIFF or OGG file.");
                self.last_error = Some(self.status.clone());
            }
            AudioDropDecision::Select(path) => {
                self.select_audio_file(path, "drag and drop");
            }
        }
'@
$oldDropHandler = $oldDropHandler.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
$newDropHandler = $newDropHandler.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
if ($main.Contains($oldDropHandler)) {
    $main = $main.Replace($oldDropHandler, $newDropHandler)
} elseif (!$main.Contains('match classify_audio_drop(&dropped_paths, self.state == AppState::Busy) {')) {
    throw "Could not find the existing drag-and-drop event handler to refactor."
}

[System.IO.File]::WriteAllText($mainPath, $main, $utf8NoBom)
Write-Output "Applied testable audio drop-event classification and regression coverage."


# Rejecting a drop must not leave an earlier audio selection ready to run.
$mainPath = Join-Path $repoRoot 'src\main.rs'
$main = [System.IO.File]::ReadAllText($mainPath)
$main = $main.Replace(([string][char]13 + [string][char]10), $newline)

if (!$main.Contains('fn audio_drop_error_message(decision: &AudioDropDecision) -> Option<&''static str> {')) {
    $feedbackHelpers = @'
fn audio_drop_error_message(decision: &AudioDropDecision) -> Option<&'static str> {
    match decision {
        AudioDropDecision::MultipleFiles => {
            Some("Drop one audio file at a time. Multi-file importing is not supported yet.")
        }
        AudioDropDecision::MissingPath => {
            Some("Could not access the dropped file path. Use Choose audio… instead.")
        }
        AudioDropDecision::UnsupportedFormat => {
            Some("Unsupported audio format. Drop a WAV, FLAC, AIFF or OGG file.")
        }
        AudioDropDecision::NoDrop
        | AudioDropDecision::IgnoredBusy
        | AudioDropDecision::Select(_) => None,
    }
}

fn audio_drop_requires_selection_reset(decision: &AudioDropDecision) -> bool {
    matches!(
        decision,
        AudioDropDecision::MultipleFiles
            | AudioDropDecision::MissingPath
            | AudioDropDecision::UnsupportedFormat
    )
}

#[cfg(test)]
mod audio_drop_feedback_tests {
    use super::{
        audio_drop_error_message, audio_drop_requires_selection_reset, AudioDropDecision,
        PathBuf,
    };

    #[test]
    fn gives_specific_feedback_for_each_rejected_drop() {
        assert_eq!(
            audio_drop_error_message(&AudioDropDecision::MultipleFiles),
            Some("Drop one audio file at a time. Multi-file importing is not supported yet."),
        );
        assert_eq!(
            audio_drop_error_message(&AudioDropDecision::MissingPath),
            Some("Could not access the dropped file path. Use Choose audio… instead."),
        );
        assert_eq!(
            audio_drop_error_message(&AudioDropDecision::UnsupportedFormat),
            Some("Unsupported audio format. Drop a WAV, FLAC, AIFF or OGG file."),
        );
    }

    #[test]
    fn does_not_report_errors_for_empty_busy_or_supported_drops() {
        assert_eq!(audio_drop_error_message(&AudioDropDecision::NoDrop), None);
        assert_eq!(audio_drop_error_message(&AudioDropDecision::IgnoredBusy), None);
        assert_eq!(
            audio_drop_error_message(&AudioDropDecision::Select(PathBuf::from("track.wav"))),
            None,
        );
    }

    #[test]
    fn resets_previous_selection_only_after_a_rejected_drop() {
        for decision in [
            AudioDropDecision::MultipleFiles,
            AudioDropDecision::MissingPath,
            AudioDropDecision::UnsupportedFormat,
        ] {
            assert!(audio_drop_requires_selection_reset(&decision));
        }

        assert!(!audio_drop_requires_selection_reset(&AudioDropDecision::NoDrop));
        assert!(!audio_drop_requires_selection_reset(&AudioDropDecision::IgnoredBusy));
        assert!(!audio_drop_requires_selection_reset(
            &AudioDropDecision::Select(PathBuf::from("track.wav")),
        ));
    }
}

'@
    $feedbackHelpers = $feedbackHelpers.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10) + $newline + $newline
    $feedbackAnchor = 'fn is_supported_audio_path(path: &Path) -> bool {' + $newline
    if (!$main.Contains($feedbackAnchor)) {
        throw "Could not find the audio drop feedback helper insertion point."
    }
    $main = $main.Replace($feedbackAnchor, $feedbackHelpers + $feedbackAnchor)
}

if (!$main.Contains('fn clear_audio_selection(&mut self) {')) {
    $clearSelectionMethod = @'
    fn clear_audio_selection(&mut self) {
        self.selected_audio = None;
        self.audio_preflight = None;
        self.output_dir = None;
        self.last_error = None;
    }

'@
    $clearSelectionMethod = $clearSelectionMethod.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10) + $newline + $newline
    $selectionAnchor = '    fn select_audio_file(&mut self, path: PathBuf, source: &str) {' + $newline
    if (!$main.Contains($selectionAnchor)) {
        throw "Could not find the audio selection method for the stale-selection reset."
    }
    $main = $main.Replace($selectionAnchor, $clearSelectionMethod + $selectionAnchor)
}

$oldDecisionHandler = @'
        match classify_audio_drop(&dropped_paths, self.state == AppState::Busy) {
            AudioDropDecision::NoDrop => {}
            AudioDropDecision::IgnoredBusy => {
                self.logs.push(String::from("Ignored a dropped file because the app is busy."));
            }
            AudioDropDecision::MultipleFiles => {
                self.status = String::from("Drop one audio file at a time. Multi-file importing is not supported yet.");
                self.last_error = Some(self.status.clone());
            }
            AudioDropDecision::MissingPath => {
                self.status = String::from("Could not access the dropped file path. Use Choose audio… instead.");
                self.last_error = Some(self.status.clone());
            }
            AudioDropDecision::UnsupportedFormat => {
                self.status = String::from("Unsupported audio format. Drop a WAV, FLAC, AIFF or OGG file.");
                self.last_error = Some(self.status.clone());
            }
            AudioDropDecision::Select(path) => {
                self.select_audio_file(path, "drag and drop");
            }
        }
'@
$newDecisionHandler = @'
        let drop_decision = classify_audio_drop(&dropped_paths, self.state == AppState::Busy);
        let rejection_message = audio_drop_error_message(&drop_decision);
        if audio_drop_requires_selection_reset(&drop_decision) {
            self.clear_audio_selection();
            self.status = String::from(
                rejection_message.expect("rejected drop decisions must have an error message"),
            );
            self.last_error = Some(self.status.clone());
        } else {
            match drop_decision {
                AudioDropDecision::NoDrop => {}
                AudioDropDecision::IgnoredBusy => {
                    self.logs.push(String::from("Ignored a dropped file because the app is busy."));
                }
                AudioDropDecision::Select(path) => {
                    self.select_audio_file(path, "drag and drop");
                }
                AudioDropDecision::MultipleFiles
                | AudioDropDecision::MissingPath
                | AudioDropDecision::UnsupportedFormat => {
                    unreachable!("rejected drop decisions are handled before this match")
                }
            }
        }
'@
$oldDecisionHandler = $oldDecisionHandler.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
$newDecisionHandler = $newDecisionHandler.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
if ($main.Contains($oldDecisionHandler)) {
    $main = $main.Replace($oldDecisionHandler, $newDecisionHandler)
} elseif (!$main.Contains('let rejection_message = audio_drop_error_message(&drop_decision);')) {
    throw "Could not find the existing audio drop decision handler."
}

[System.IO.File]::WriteAllText($mainPath, $main, $utf8NoBom)
Write-Output "Applied rejected-drop feedback and stale-selection protection."


# Reset stale completion/progress state along with audio selection state.
$mainPath = Join-Path $repoRoot 'src\main.rs'
$main = [System.IO.File]::ReadAllText($mainPath)
$main = $main.Replace(([string][char]13 + [string][char]10), $newline)

$oldClearSelectionMethod = @'
    fn clear_audio_selection(&mut self) {
        self.selected_audio = None;
        self.audio_preflight = None;
        self.output_dir = None;
        self.last_error = None;
    }
'@
$newClearSelectionMethod = @'
    fn clear_audio_selection(&mut self) {
        self.selected_audio = None;
        self.audio_preflight = None;
        self.output_dir = None;
        self.last_error = None;
        self.state = AppState::Ready;
        self.status = String::from("Ready");
        self.progress = 0.0;
        self.progress_detail = String::from("Waiting for a task");
        self.window_progress = None;
    }
'@
$oldClearSelectionMethod = $oldClearSelectionMethod.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
$newClearSelectionMethod = $newClearSelectionMethod.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
if ($main.Contains($oldClearSelectionMethod)) {
    $main = $main.Replace($oldClearSelectionMethod, $newClearSelectionMethod)
} elseif (!$main.Contains('self.progress_detail = String::from("Waiting for a task");')) {
    throw "Could not find the audio selection reset method."
}

$oldSelectAudioMethod = @'
    fn select_audio_file(&mut self, path: PathBuf, source: &str) {
        self.selected_audio = Some(path.clone());
        self.audio_preflight = None;
        self.output_dir = None;
        self.last_error = None;
        self.logs.push(format!("Selected audio via {source}: {}", path.display()));
'@
$newSelectAudioMethod = @'
    fn select_audio_file(&mut self, path: PathBuf, source: &str) {
        self.clear_audio_selection();
        self.selected_audio = Some(path.clone());
        self.logs.push(format!("Selected audio via {source}: {}", path.display()));
'@
$oldSelectAudioMethod = $oldSelectAudioMethod.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
$newSelectAudioMethod = $newSelectAudioMethod.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10)
if ($main.Contains($oldSelectAudioMethod)) {
    $main = $main.Replace($oldSelectAudioMethod, $newSelectAudioMethod)
} elseif (!$main.Contains('fn select_audio_file(&mut self, path: PathBuf, source: &str) {' + $newline + '        self.clear_audio_selection();')) {
    throw "Could not centralise the audio selection reset used by the file picker and drop handler."
}

if (!$main.Contains('mod audio_selection_reset_tests {')) {
    $tests = @'
#[cfg(test)]
mod audio_selection_reset_tests {
    use super::*;

    fn app_with_completed_audio_job() -> DeFormerApp {
        let (sender, receiver) = mpsc::channel();
        DeFormerApp {
            app_dir: PathBuf::from("test-app"),
            selected_audio: Some(PathBuf::from("previous-track.wav")),
            checkpoint: Some(PathBuf::from("deformer_s.pt")),
            audio_preflight: Some(AudioPreflight {
                source_path: String::from("previous-track.wav"),
                file_name: String::from("previous-track.wav"),
                duration_seconds: 120.0,
                frames: 5_292_000,
                sample_rate: 44_100,
                channels: 2,
                format: String::from("WAV"),
                subtype: String::from("PCM_16"),
                file_size_bytes: 21_168_000,
                estimated_windows: 60,
                model_sample_rate: 44_100,
                segment_seconds: 4.0,
                estimated_output_bytes: 250_000_000,
                available_disk_bytes: 1_000_000_000,
                disk_space_ok: true,
                warnings: Vec::new(),
            }),
            output_dir: Some(PathBuf::from("Separated/previous-track")),
            allow_cpu_inference: false,
            state: AppState::Complete,
            status: String::from("Separation completed"),
            progress: 1.0,
            progress_detail: String::from("All stems exported"),
            window_progress: Some(1.0),
            logs: Vec::new(),
            receiver,
            sender,
            engine_ready: false,
            engine_info: None,
            last_error: Some(String::from("stale error")),
        }
    }

    #[test]
    fn clearing_audio_resets_selection_preflight_outputs_and_job_progress() {
        let mut app = app_with_completed_audio_job();

        app.clear_audio_selection();

        assert!(app.selected_audio.is_none());
        assert!(app.audio_preflight.is_none());
        assert!(app.output_dir.is_none());
        assert!(app.last_error.is_none());
        assert!(app.state == AppState::Ready);
        assert_eq!(app.status, "Ready");
        assert_eq!(app.progress, 0.0);
        assert_eq!(app.progress_detail, "Waiting for a task");
        assert!(app.window_progress.is_none());
    }

    #[test]
    fn selecting_a_replacement_file_does_not_retain_previous_job_state() {
        let mut app = app_with_completed_audio_job();
        let replacement = PathBuf::from("new recording.wav");

        app.select_audio_file(replacement.clone(), "unit test");

        assert_eq!(app.selected_audio, Some(replacement));
        assert!(app.audio_preflight.is_none());
        assert!(app.output_dir.is_none());
        assert!(app.last_error.is_none());
        assert!(app.state == AppState::Ready);
        assert_eq!(app.status, "Audio selected. Install the engine to inspect it.");
        assert_eq!(app.progress, 0.0);
        assert_eq!(app.progress_detail, "Waiting for a task");
        assert!(app.window_progress.is_none());
    }
}

'@
    $tests = $tests.Replace(([string][char]13 + [string][char]10), $newline).TrimEnd([char]10) + $newline + $newline
    $testAnchor = 'impl eframe::App for DeFormerApp {' + $newline
    if (!$main.Contains($testAnchor)) {
        throw "Could not find the desktop app implementation insertion point for state tests."
    }
    $main = $main.Replace($testAnchor, $tests + $testAnchor)
}

[System.IO.File]::WriteAllText($mainPath, $main, $utf8NoBom)
Write-Output "Applied complete audio selection and progress-state reset with application-level regression tests."


# Apply the explicit CPU-only device-selection fix after the maintained baseline patches.
& (Join-Path $PSScriptRoot 'apply-cpu-only-mode.ps1')
