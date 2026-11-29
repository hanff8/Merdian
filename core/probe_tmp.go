package main

import (
	"fmt"
	"os"

	"golang.org/x/sys/unix"
)

func main() {
	fmt.Println("uid=", os.Getuid(), "euid=", os.Geteuid())
	fd, err := unix.Socket(unix.AF_SYSTEM, unix.SOCK_DGRAM, 2)
	if err != nil { fmt.Println("socket:", err); return }
	ctlInfo := &unix.CtlInfo{}
	copy(ctlInfo.Name[:], "com.apple.net.utun_control")
	if err := unix.IoctlCtlInfo(fd, ctlInfo); err != nil { fmt.Println("ioctl:", err); return }
	if err := unix.Connect(fd, &unix.SockaddrCtl{ID: ctlInfo.Id, Unit: 300}); err != nil {
		fmt.Println("connect:", err); return
	}
	fmt.Println("utun created OK")
	unix.Close(fd)
}
