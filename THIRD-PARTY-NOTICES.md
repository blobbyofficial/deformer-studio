# Third-party notices

DeFormer Studio is a wrapper application. It downloads and runs third-party software; those components keep their own copyrights and licences.

## DeFormer

DeFormer is developed by Meta Platforms, Inc. and contributors. The upstream repository identifies DeFormer's code and released checkpoints as licensed under **CC BY-NC 4.0**. The model is not included in this repository; users obtain checkpoints separately from the official Hugging Face page.

- Source: <https://github.com/facebookresearch/DeFormer>
- Model files: <https://huggingface.co/facebook/DeFormer>
- Licence: <https://creativecommons.org/licenses/by-nc/4.0/>

## Other runtime components

The app downloads or installs Python, uv, PyTorch (with its CUDA runtime/cuDNN dependencies), SciPy, SoundFile, NumPy and DeFormer's Python package. Their respective licences apply. The NVIDIA display driver is installed separately by the user from NVIDIA's official distribution channel; the app does not bundle or silently replace it. The Rust application also uses the crates listed in `Cargo.toml`; each crate retains its own licence.

No third-party model weights or runtime binaries are redistributed in this repository.