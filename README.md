# github.com/kimchanhyung98/dotfiles

Chanhyung's dotfiles, managed with [`chezmoi`](https://www.chezmoi.io/).

On macOS, [scheduled updates](docs/operations/updates.md) discard local changes in the deployment clone and overwrite managed files.

Install them with:

```console
$ chezmoi init --apply kimchanhyung98
```

Or use the bootstrap script:

```console
$ curl -fsSL https://raw.githubusercontent.com/kimchanhyung98/dotfiles/main/install.sh | bash
```
