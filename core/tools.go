//go:build tools

// Keep the sagernet/gomobile support packages in go.mod/go.sum so that
// `gomobile bind` can locate bind and bind/objc from the module cache.
// gobind runs with a minimal environment and resolves these via go/packages.
package tools

import (
	_ "github.com/sagernet/gomobile/bind"
	_ "github.com/sagernet/gomobile/bind/objc"
)
