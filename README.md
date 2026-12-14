# YAML-Fox

YAML-Fox reads and writes YAML in Visual FoxPro 9. It is 100% VFP code, with no COM component and no .NET. It is the YAML companion of [JSON-Fox](https://github.com/marceldesmet/json-fox) and uses the same v10 base classes.

## Run it

The repository is self-contained: yaml-fox is at its root, with the few base libraries it needs. The project is `yaml.pjx`.

```foxpro
SET DEFAULT TO "C:\Public Github\yaml-fox"      && the repository root
DO yaml_main WITH "loaddep"     && load the libraries only
DO yaml_main WITH "test"        && run all the tests
DO yaml_main                    && pick a YAML file, see it read and written back
DO yaml_main WITH "project"     && build yaml.pjx
MODIFY PROJECT yaml.pjx
```

Always start from the repository root: every path in the code is relative to it.

## Usage

```foxpro
DO yaml_main WITH "loaddep"
loParser = CREATEOBJECT("jsYamlParser")
loData = loParser.Parse(FILETOSTR("site.yaml"))     && or loParser.ParseFile("site.yaml")
IF loParser.lError
	? loParser.cLastError                           && "Parse: line 12: ..."
ENDIF
loWriter = CREATEOBJECT("jsYamlStringify")
? loWriter.Stringify(loData)
```

Or through the OLE server class `YamlApplication`: `Deserialize`, `Serialize`, `LoadFile`, `SaveFile`, `Normalize`.

* A mapping is an `Empty` object and a sequence is a `Collection`.
* `lKeepKeyOrder = .T.` keeps the key order in a `_yamlkeys` property, and the writer uses it.
* Scalars: null / `~`, true / false, integers ( 15 digits max, no leading 0 ), floats, ISO dates and datetimes ( `lDates` ), texts.
* Supported: block mappings and sequences, `- key: value` items, flow `[ ]` and `{ }`, single and double quotes with escapes, `|` and `>` blocks with `-` and `+`, comments, `---` and `...`.
* Refused with an error and its line: anchors, aliases, tags, complex keys, tabs in the indentation, duplicate keys, a key with both a text and nested keys. Max depth 64.
* JSON is YAML flow, so `jsYamlParser` reads JSON too.
* Files are read and written in UTF-8, and the BOM is removed.

## Layout

| Folder | Content |
|---|---|
| root | `yaml_main.prg`, `yaml_application.prg`, `yaml.pjx`, `js_package.h` |
| `classes\yaml\` | Parser and writer |
| `test\`, `test\samples\` | Tests and sample files |
| `classes\bases-v10\` | v10 base classes: jsCustom, jsApplication, jsDependencies, jsLoadApplication, messages, factory, env, jsArray |
| `classes\collections-v10\` | `jsMessageQueue` |
| `classes\toolboxes-v10\` | `jsFilesRepository` |
| `classes\js_core-v10.h`, `js_package.h` | Core constants. `js_package.h` is the standalone package ( no Web Connection ) |

## Files

| File | Content |
|---|---|
| `yaml_main.prg` | Main program: roles main, loaddep, debug, test, distrib, project ( creates `yaml.pjx` ) |
| `yaml_application.prg` | `YamlApplication` OLEPUBLIC: Deserialize, Serialize, LoadFile, SaveFile, Normalize |
| `classes\yaml\yaml_parser.prg` | `jsYamlBase` ( scalars, dates, names ) and `jsYamlParser` |
| `classes\yaml\yaml_stringify.prg` | `jsYamlStringify` |
| `test\test_yamlfox_*.prg` | Load, parser, stringify and samples tests |
| `test\samples\*.yaml` | Sample files ( site config, invoice, texts, JSON, mail process ) and `bad_*.yaml` files that must fail at the line of their first comment |

## Tests

`test\test_yamlfox_load.prg`, `test_yamlfox_parser.prg`, `test_yamlfox_stringify.prg` and `test_yamlfox_samples.prg`. The `test\samples\bad_*.yaml` files must fail at the line given in their first comment.

`DO yaml_main WITH "test"` runs them all: 31 checks, 0 failed ( 2026-12-14 ).

## Not yet

JSON to YAML and YAML to JSON conversion.

## License

This project is licensed under the MIT License by Marcel Desmet and Audielec S.A. See [LICENSE](LICENSE).
