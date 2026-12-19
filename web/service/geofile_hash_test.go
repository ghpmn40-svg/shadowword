package service

import (
	"os"
	"path/filepath"
	"testing"
)

func TestFileContentHash(t *testing.T) {
	dir := t.TempDir()
	a := filepath.Join(dir, "a.dat")
	b := filepath.Join(dir, "b.dat")
	if err := os.WriteFile(a, []byte("geo-data"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(b, []byte("geo-data"), 0o644); err != nil {
		t.Fatal(err)
	}
	if fileContentHash(a) == "" || fileContentHash(a) != fileContentHash(b) {
		t.Fatal("identical files must hash equal")
	}
	if err := os.WriteFile(b, []byte("other"), 0o644); err != nil {
		t.Fatal(err)
	}
	if fileContentHash(a) == fileContentHash(b) {
		t.Fatal("different files must hash differently")
	}
	if fileContentHash(filepath.Join(dir, "missing")) != "" {
		t.Fatal("missing file must hash empty")
	}
}
