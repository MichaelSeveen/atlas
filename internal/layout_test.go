// Package internal_test holds the rules about the repository's layout that the
// compiler cannot hold.
package internal_test

import (
	"bytes"
	"encoding/json/jsontext"
	"encoding/json/v2"
	"errors"
	"go/ast"
	"go/parser"
	"go/token"
	"io"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"slices"
	"strings"
	"testing"
)

// allowedImports holds every import of one module by another. A module is a
// directory of internal/ other than platform. Adding a line is a reviewed change.
var allowedImports = map[string][]string{
	"identity": {
		"audit", // an identity change writes its audit record
	},
	"operations": {
		"audit",    // an approval and each decision on it are audited
		"identity", // identity says who may ask for an approval and who may decide it
	},
}

func TestModuleDependencies(t *testing.T) {
	t.Parallel()
	// go test caches a result by the files the test itself reads, and it cannot
	// see what `go list` reads. Walking the tree makes a changed file count.
	goSources(t)
	output, err := exec.CommandContext(t.Context(), "go", "list", "-json=ImportPath,Imports", "./...").Output()
	if err != nil {
		t.Fatalf("list the packages under internal: %v", err)
	}

	// go list prints one JSON value per package, one after another.
	decoder := jsontext.NewDecoder(bytes.NewReader(output))
	for {
		var pkg struct {
			ImportPath string
			Imports    []string
		}
		if err := json.UnmarshalDecode(decoder, &pkg); errors.Is(err, io.EOF) {
			return
		} else if err != nil {
			t.Fatalf("decode the output of go list: %v", err)
		}
		from := moduleOf(pkg.ImportPath)
		if from == "" {
			continue
		}
		for _, imported := range pkg.Imports {
			switch to := moduleOf(imported); {
			case to == "" || to == "platform" || to == from:
			case from == "platform":
				t.Errorf("%s imports %s: a platform package imports no module", pkg.ImportPath, imported)
			case !slices.Contains(allowedImports[from], to):
				t.Errorf("%s imports %s: module %s may not import module %s", pkg.ImportPath, imported, from, to)
			}
		}
	}
}

// moduleOf returns the directory of internal/ that holds the package, or "" for
// a package from anywhere else.
func moduleOf(importPath string) string {
	rest, ok := strings.CutPrefix(importPath, "github.com/MichaelSeveen/atlas/internal/")
	if !ok {
		return ""
	}
	module, _, _ := strings.Cut(rest, "/")
	return module
}

var schemaQualifier = regexp.MustCompile(`atlas_[a-z_]+\.`)

func TestModulesTouchOnlyTheirOwnSchema(t *testing.T) {
	t.Parallel()
	for _, path := range goSources(t) {
		module, _, _ := strings.Cut(filepath.ToSlash(path), "/")
		if module == "platform" {
			continue
		}
		file, err := parser.ParseFile(token.NewFileSet(), path, nil, parser.SkipObjectResolution)
		if err != nil {
			t.Fatalf("parse %s: %v", path, err)
		}
		ast.Inspect(file, func(node ast.Node) bool {
			literal, ok := node.(*ast.BasicLit)
			if !ok || literal.Kind != token.STRING {
				return true
			}
			for _, qualifier := range schemaQualifier.FindAllString(literal.Value, -1) {
				if qualifier != "atlas_"+module+"." && qualifier != "atlas_platform." {
					t.Errorf("internal/%s names the schema %s of another module", filepath.ToSlash(path), strings.TrimSuffix(qualifier, "."))
				}
			}
			return true
		})
	}
}

// goSources returns every Go file under internal/ that is not a test.
func goSources(t *testing.T) []string {
	t.Helper()
	var paths []string
	err := filepath.WalkDir(".", func(path string, entry fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		if !entry.IsDir() && strings.HasSuffix(path, ".go") && !strings.HasSuffix(path, "_test.go") {
			paths = append(paths, path)
		}
		return nil
	})
	if err != nil {
		t.Fatalf("walk internal: %v", err)
	}
	return paths
}

// CI tests with the toolchain go.mod names, and the released binaries are
// compiled by the build image, so the two must be the same Go.
func TestBackendImageIsBuiltWithTheModulesGo(t *testing.T) {
	t.Parallel()
	image := versionIn(t, "../deploy/local/Containerfile.backend", `(?m)^FROM \S*golang:([0-9.]+)-`)
	module := versionIn(t, "../go.mod", `(?m)^toolchain go(\S+)$`)
	if image != module {
		t.Errorf("the backend image is built with Go %s, go.mod names toolchain go%s", image, module)
	}
}

// versionIn returns what the group of pattern matches in the file at path.
func versionIn(t *testing.T, path, pattern string) string {
	t.Helper()
	content, err := os.ReadFile(path)
	if err != nil {
		t.Fatalf("read %s: %v", path, err)
	}
	match := regexp.MustCompile(pattern).FindSubmatch(content)
	if match == nil {
		t.Fatalf("%s holds nothing that matches %s", path, pattern)
	}
	return string(match[1])
}
