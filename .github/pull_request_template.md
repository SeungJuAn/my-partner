## What and why

<!-- What does this change, and why? Link the issue if there is one. -->

## How I tested it

<!-- Windows version, tool and its version, and what you tried. Say whether you ran it with the real tool or with sample inputs. -->

## Checklist

- [ ] `tools\guard.ps1`, `tools\test.ps1` and `tools\test-install.ps1` all end with `OK`.
- [ ] It adds no network access, downloads, new dependencies, or text run as code.
- [ ] Hooks still print nothing and exit 0, and no command, path or prompt reaches an event.
- [ ] A new or changed adapter has sample inputs in `tests/payloads/` and cases in `tests/cases.ps1`.
- [ ] User-facing text is in both English and Korean (`src/strings.psd1`, `README.md`, `README.ko.md`).
- [ ] `docs/tools.md` says how the adapter was tested.
- [ ] `CHANGELOG.md` has a line under `[Unreleased]`.
