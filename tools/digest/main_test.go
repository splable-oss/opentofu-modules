package main

import (
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

// The digest of a package made of these files, as the program that publishes
// packages works it out. If this changes, no published package can be
// checked any more.
func TestTheFormatDoesNotChange(t *testing.T) {
	zipped, err := zipFiles(map[string][]byte{
		"variables.tf": []byte("variable \"name\" {\n  type = string\n}\n"),
		"main.tf":      []byte("# é\n"),
	})
	if err != nil {
		t.Fatal(err)
	}
	manifest, err := manifestOf(zipped, map[string]string{
		"org.opencontainers.image.revision": "0123456789abcdef0123456789abcdef01234567",
		"org.opencontainers.image.source":   repository + "/tree/my-module/v1.2.3",
		"org.opencontainers.image.title":    "my-module",
		"org.opencontainers.image.version":  "v1.2.3",
	})
	if err != nil {
		t.Fatal(err)
	}
	const want = "sha256:e341f5d1553d5ab50c771de08e8b0ef4019a9b681362aa0b54dacdf864cb08c1"
	if got := digestOf(manifest); got != want {
		t.Errorf("the digest is %s, want %s", got, want)
	}
}

func TestOnlyTheTagsModuleCounts(t *testing.T) {
	root := t.TempDir()
	run := func(args ...string) {
		t.Helper()
		cmd := exec.Command("git", args...)
		cmd.Dir = root
		cmd.Env = append(os.Environ(),
			"GIT_AUTHOR_NAME=test", "GIT_AUTHOR_EMAIL=test@example.com",
			"GIT_COMMITTER_NAME=test", "GIT_COMMITTER_EMAIL=test@example.com",
			"GIT_CONFIG_GLOBAL=/dev/null", "GIT_CONFIG_SYSTEM=/dev/null")
		if out, err := cmd.CombinedOutput(); err != nil {
			t.Fatalf("git %v: %v\n%s", args, err, out)
		}
	}
	write := func(name, content string) {
		t.Helper()
		file := filepath.Join(root, name)
		if err := os.MkdirAll(filepath.Dir(file), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(file, []byte(content), 0o644); err != nil {
			t.Fatal(err)
		}
	}

	run("init", "-q")
	write("modules/one/main.tf", "# one\n")
	write("modules/one/README.md", "one\n")
	write("modules/one/tests/one.tftest.hcl", "# a test\n")
	write("modules/two/main.tf", "# two\n")
	run("add", ".")
	run("commit", "-q", "-m", "first")
	run("tag", "one/v1.0.0")

	files, err := moduleFiles(root, "HEAD", "modules/one")
	if err != nil {
		t.Fatal(err)
	}
	if len(files) != 1 || string(files["main.tf"]) != "# one\n" {
		t.Errorf("the package holds %v, want main.tf alone", files)
	}

	before, err := tagDigest(root, "one/v1.0.0")
	if err != nil {
		t.Fatal(err)
	}
	// Later commits, what is checked out, and a branch of the tag's name.
	write("modules/one/main.tf", "# changed\n")
	run("commit", "-q", "-a", "-m", "second")
	run("branch", "one/v1.0.0")
	after, err := tagDigest(root, "one/v1.0.0")
	if err != nil {
		t.Fatal(err)
	}
	if before != after {
		t.Errorf("the digest went from %s to %s", before, after)
	}
}

func TestWhatIsNotAReleaseIsRefused(t *testing.T) {
	for _, tag := range []string{"", "one", "v1.0.0", "one/1.0.0", "one/v1.0", "../one/v1.0.0", "--all/v1.0.0"} {
		if _, err := tagDigest(t.TempDir(), tag); err == nil || !strings.Contains(err.Error(), "is not a release") {
			t.Errorf("%q gave %v, want it refused", tag, err)
		}
	}
}
