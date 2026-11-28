package bridge

import (
	"fmt"
	"io"
	"net"
	"net/http"
	"strings"
	"testing"
	"time"
)

func freePort(t *testing.T) int {
	t.Helper()
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatalf("failed to allocate free port: %v", err)
	}
	defer ln.Close()
	return ln.Addr().(*net.TCPAddr).Port
}

func TestCheckStartClashAPIAndStop(t *testing.T) {
	mixedPort := freePort(t)
	clashPort := freePort(t)

	cfg := fmt.Sprintf(`{
  "log": {
    "level": "info"
  },
  "dns": {
    "servers": [
      {
        "type": "local",
        "tag": "dns-local"
      }
    ],
    "final": "dns-local"
  },
  "inbounds": [
    {
      "type": "mixed",
      "tag": "mixed-in",
      "listen": "127.0.0.1",
      "listen_port": %d
    }
  ],
  "outbounds": [
    {
      "type": "selector",
      "tag": "proxy",
      "outbounds": ["direct"],
      "default": "direct"
    },
    {
      "type": "direct",
      "tag": "direct"
    }
  ],
  "route": {
    "default_domain_resolver": "dns-local",
    "rules": [
      {
        "action": "sniff"
      },
      {
        "protocol": "dns",
        "action": "hijack-dns"
      }
    ],
    "final": "proxy"
  },
  "experimental": {
    "clash_api": {
      "external_controller": "127.0.0.1:%d",
      "secret": "test-secret",
      "default_mode": "rule"
    }
  }
}`, mixedPort, clashPort)

	mgr := Default()
	if err := mgr.CheckConfig(cfg); err != nil {
		t.Fatalf("CheckConfig failed: %v", err)
	}

	if err := mgr.CheckConfig(`{"inbounds":[{"type":"nonexistent"}]}`); err == nil {
		t.Fatalf("expected invalid config to fail CheckConfig")
	}

	workDir := t.TempDir()
	if err := mgr.Start(cfg, workDir); err != nil {
		t.Fatalf("Start failed: %v", err)
	}
	defer mgr.Stop()

	status := mgr.Status()
	if !status.Running {
		t.Fatalf("expected manager to report running=true")
	}

	req, err := http.NewRequest("GET", fmt.Sprintf("http://127.0.0.1:%d/proxies", clashPort), nil)
	if err != nil {
		t.Fatalf("NewRequest failed: %v", err)
	}
	req.Header.Set("Authorization", "Bearer test-secret")

	var resp *http.Response
	for i := 0; i < 15; i++ {
		resp, err = http.DefaultClient.Do(req)
		if err == nil {
			break
		}
		time.Sleep(80 * time.Millisecond)
	}
	if err != nil {
		t.Fatalf("Clash API unreachable: %v", err)
	}
	defer resp.Body.Close()

	bodyBytes, _ := io.ReadAll(resp.Body)
	if resp.StatusCode != 200 || !strings.Contains(string(bodyBytes), `"proxy"`) {
		t.Fatalf("unexpected Clash API /proxies response (%d): %s", resp.StatusCode, string(bodyBytes))
	}

	if err := mgr.Stop(); err != nil {
		t.Fatalf("Stop failed: %v", err)
	}
	if mgr.Status().Running {
		t.Fatalf("expected running=false after Stop")
	}
}
