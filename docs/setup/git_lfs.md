# Git LFS and large assets

## What uses Git LFS

The contributor-made jewelry, displays, mouth props, Mara, Sal and the zombie
visuals are stored in Git LFS: about 750 MB of `.glb`, `.blend` and `.hdr`
files. The rules sit in [`.gitattributes`](../../.gitattributes) and in
`.gitattributes` files next to those models. All older assets remain regular Git
objects.

Every full clone or first pull downloads those 750 MB from the repository
owner's monthly Git LFS bandwidth. Do not add LFS rules for more files without
agreeing on it with the team.

## Installing Git LFS

GitHub Desktop already includes Git LFS. For `git` in a terminal, install it
from <https://git-lfs.com> or with Homebrew, then enable it once:

```sh
brew install git-lfs
git lfs install
```

Without it, terminal commands such as `git status` can stop with
`git-lfs: command not found`. If you pulled before installing it, download the
models afterwards:

```sh
git lfs pull
```

## Models fail to import

Without Git LFS a model file holds a few lines of text that start with
`version https://git-lfs.github.com/spec/v1`. Godot then reports
`Error parsing .gltf JSON data` and adds `valid=false` to the model's `.import`
file. The rest of the game still runs.

Do not commit those `.import` changes: they would break the models for everyone.
Close Godot, install Git LFS, run `git lfs pull`, discard the changed `.import`
files and open the project again. This check names any file that is still
missing:

```sh
godot --headless --path . --script res://tests/decorative_assets_smoke.gd
```

## Recording asset sources and licenses

When adding approved third-party or generated binary assets:

- Record the asset's source and license in
  [`docs/asset_register.md`](../asset_register.md).
- Update [`THIRD_PARTY_NOTICES.md`](../../THIRD_PARTY_NOTICES.md) when adding a
  new third-party dependency or asset pack.
