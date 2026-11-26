tealayout on E-2642's branch calls teacrumbs' WithSize, so tealayout cannot build without go.work until a teacrumbs version with the rename is published. Moving the teacrumbs rename here lets it land and be tagged first; E-2642 then requires that tag.

Mike chose (2026-11-26): v0.3.0 over putting the break in the unpublished v0.2.3 (honest version number, blocks stay in order: E-2468, E-2478, E-2681, E-2642); removing SetSize outright, with main allowed to fail CI for tealayout until E-2642 lands, over keeping SetSize as an alias; and a reusable `just release` recipe in go-tealeaves over a one-off script or gomion-generated recipe.

just passes `name=value` after a recipe name as a literal positional string, so named arguments use the `[arg("name", long="name")]` attribute, giving `--version` and `--description` flags (tested with just 1.46.0).

go-tealeaves has no release.yml yet; E-2478 adopts gomion's generated one, whose dispatch inputs (module, version, description) follow go-dt's.
