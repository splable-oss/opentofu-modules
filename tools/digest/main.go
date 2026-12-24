// Command digest prints the digest of a released module's package, rebuilt
// from the tag alone, to compare with the digest of what Splable ran.
//
//	go run ./tools/digest ssm-parameter/v1.3.1
//
// A package is an OpenTofu module package: an OCI manifest naming one zip,
// which holds the .tf files at the module's root
// (https://opentofu.org/docs/cli/oci_registries/module-package/). Everything
// in both follows from the tag, so the digest does too. The files are stored
// rather than compressed, since compressed output differs between releases of
// Go.
package main

import (
	"archive/zip"
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path"
	"regexp"
	"sort"
	"strings"
	"time"
)

const repository = "https://github.com/splable-oss/opentofu-modules"

var release = regexp.MustCompile(`^([a-z0-9]+(?:-[a-z0-9]+)*)/(v[0-9]+\.[0-9]+\.[0-9]+)$`)

func main() {
	if len(os.Args) != 2 {
		fmt.Fprintln(os.Stderr, "usage: go run ./tools/digest <module>/v<version>")
		os.Exit(2)
	}
	digest, err := tagDigest(".", os.Args[1])
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	fmt.Println(digest)
}

// tagDigest is the digest of the package that tag, in the clone at root, makes.
func tagDigest(root, tag string) (string, error) {
	m := release.FindStringSubmatch(tag)
	if m == nil {
		return "", fmt.Errorf("%q is not a release, such as ssm-parameter/v1.3.1", tag)
	}
	name, version := m[1], m[2]

	// The commit, and everything after is read from it: a branch could have
	// the tag's name.
	out, err := git(root, "rev-parse", "--verify", "refs/tags/"+tag+"^{commit}")
	if err != nil {
		return "", fmt.Errorf("%s is not a tag in this clone - run git fetch --tags: %w", tag, err)
	}
	commit := strings.TrimSpace(string(out))

	files, err := moduleFiles(root, commit, "modules/"+name)
	if err != nil {
		return "", err
	}
	zipped, err := zipFiles(files)
	if err != nil {
		return "", err
	}
	manifest, err := manifestOf(zipped, map[string]string{
		"org.opencontainers.image.revision": commit,
		"org.opencontainers.image.source":   repository + "/tree/" + tag,
		"org.opencontainers.image.title":    name,
		"org.opencontainers.image.version":  version,
	})
	if err != nil {
		return "", err
	}
	return digestOf(manifest), nil
}

// moduleFiles is the .tf files directly in dir at commit, by name. They are
// read from git, so what is checked out makes no difference.
func moduleFiles(root, commit, dir string) (map[string][]byte, error) {
	// NUL-separated, so git quotes nothing.
	listing, err := git(root, "ls-tree", "-z", "--full-tree", commit, "--", dir+"/")
	if err != nil {
		return nil, err
	}
	files := map[string][]byte{}
	for _, entry := range strings.Split(string(listing), "\x00") {
		// <mode> SP <type> SP <object> TAB <path>
		meta, file, ok := strings.Cut(entry, "\t")
		fields := strings.Fields(meta)
		if !ok || len(fields) != 3 || fields[1] != "blob" || !strings.HasSuffix(file, ".tf") {
			continue
		}
		content, err := git(root, "cat-file", "blob", fields[2])
		if err != nil {
			return nil, err
		}
		files[path.Base(file)] = content
	}
	if len(files) == 0 {
		return nil, fmt.Errorf("%s holds no .tf files at %s", dir, commit)
	}
	return files, nil
}

// zipFiles writes the files in name order, each with the same time and mode.
func zipFiles(files map[string][]byte) ([]byte, error) {
	names := make([]string, 0, len(files))
	for name := range files {
		names = append(names, name)
	}
	sort.Strings(names)

	var buf bytes.Buffer
	w := zip.NewWriter(&buf)
	for _, name := range names {
		h := &zip.FileHeader{
			Name:   name,
			Method: zip.Store,
			// The earliest time a zip can hold.
			Modified: time.Date(1980, 1, 1, 0, 0, 0, 0, time.UTC),
		}
		h.SetMode(0o644)
		f, err := w.CreateHeader(h)
		if err != nil {
			return nil, err
		}
		if _, err := f.Write(files[name]); err != nil {
			return nil, err
		}
	}
	if err := w.Close(); err != nil {
		return nil, err
	}
	return buf.Bytes(), nil
}

type descriptor struct {
	MediaType string `json:"mediaType"`
	Digest    string `json:"digest"`
	Size      int    `json:"size"`
}

// manifestOf is the package's OCI manifest. Its fields are written in the
// order they are here and its annotations in key order, so the bytes follow
// from the arguments.
func manifestOf(zipped []byte, annotations map[string]string) ([]byte, error) {
	// OCI's empty descriptor: a module has no configuration.
	config := []byte("{}")
	return json.Marshal(struct {
		SchemaVersion int               `json:"schemaVersion"`
		MediaType     string            `json:"mediaType"`
		ArtifactType  string            `json:"artifactType"`
		Config        descriptor        `json:"config"`
		Layers        []descriptor      `json:"layers"`
		Annotations   map[string]string `json:"annotations"`
	}{
		SchemaVersion: 2,
		MediaType:     "application/vnd.oci.image.manifest.v1+json",
		ArtifactType:  "application/vnd.opentofu.modulepkg",
		Config:        descriptor{"application/vnd.oci.empty.v1+json", digestOf(config), len(config)},
		Layers:        []descriptor{{"archive/zip", digestOf(zipped), len(zipped)}},
		Annotations:   annotations,
	})
}

func digestOf(content []byte) string {
	sum := sha256.Sum256(content)
	return "sha256:" + hex.EncodeToString(sum[:])
}

func git(root string, args ...string) ([]byte, error) {
	cmd := exec.Command("git", args...)
	cmd.Dir = root
	out, err := cmd.Output()
	var exit *exec.ExitError
	if errors.As(err, &exit) {
		return nil, fmt.Errorf("git %s: %s", args[0], strings.TrimSpace(string(exit.Stderr)))
	}
	return out, err
}
