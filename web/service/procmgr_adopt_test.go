package service

import (
	"os"
	"os/exec"
	"path/filepath"
	"testing"
	"time"
)

// RestartServices runs on every reconcile; starting the identical daemon with
// the identical config must be a no-op, or every client edit drops tunnels.
func TestProcMgrStartSameConfigIsNoop(t *testing.T) {
	m := &ProcManager{procs: map[string]*managedProc{}}
	conf := filepath.Join(t.TempDir(), "server.conf")
	if err := os.WriteFile(conf, []byte("port 1194\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	args := []string{"--config", conf}
	// sleep ignores --config? No: use a shell that just sleeps, config path is
	// only there for the signature.
	if err := m.Start("t", "/bin/sh", []string{"-c", "sleep 30", "--config", conf}, nil, ""); err != nil {
		t.Fatal(err)
	}
	defer m.Stop("t")
	pid1 := m.get("t").cmd.Process.Pid
	if err := m.Start("t", "/bin/sh", []string{"-c", "sleep 30", "--config", conf}, nil, ""); err != nil {
		t.Fatal(err)
	}
	if pid2 := m.get("t").cmd.Process.Pid; pid2 != pid1 {
		t.Fatalf("identical Start replaced pid %d with %d", pid1, pid2)
	}
	// A config change must restart.
	if err := os.WriteFile(conf, []byte("port 1195\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := m.Start("t", "/bin/sh", []string{"-c", "sleep 30", "--config", conf}, nil, ""); err != nil {
		t.Fatal(err)
	}
	if pid3 := m.get("t").cmd.Process.Pid; pid3 == pid1 {
		t.Fatal("config change did not restart the daemon")
	}
	_ = args
}

func TestProcMgrAdoptExisting(t *testing.T) {
	ext := exec.Command("/bin/sh", "-c", "sleep 30")
	if err := ext.Start(); err != nil {
		t.Fatal(err)
	}
	defer ext.Process.Kill()
	go ext.Wait()
	m := &ProcManager{procs: map[string]*managedProc{}}
	if !m.Adopt("a", ext.Process.Pid, "/bin/sh", []string{"-c", "sleep 30"}, nil, "") {
		t.Fatal("Adopt returned false for a live process")
	}
	if !m.IsRunning("a") {
		t.Fatal("adopted process not reported running")
	}
	// Identical Start after adoption is a no-op (panel restart path).
	if err := m.Start("a", "/bin/sh", []string{"-c", "sleep 30"}, nil, ""); err != nil {
		t.Fatal(err)
	}
	if got := m.get("a").cmd.Process.Pid; got != ext.Process.Pid {
		t.Fatalf("Start replaced adopted pid %d with %d", ext.Process.Pid, got)
	}
	time.Sleep(10 * time.Millisecond)
}
