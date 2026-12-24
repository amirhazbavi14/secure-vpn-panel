#!/usr/bin/env python3
# Secure VPN Panel v2.5.0 - Python bootstrap installer (alternative to install.ps1).
# Usage: python install.py   (clones/updates panel, desktop shortcut on Windows, launches GUI)
import os, subprocess, sys
from pathlib import Path

REPO = "https://github.com/amirhazbavi14/secure-vpn-panel.git"
DEST = Path.home() / "secure-vpn-panel"

def run(cmd):
    print("==>", " ".join(cmd))
    return subprocess.run(cmd).returncode

def main():
    if (DEST / ".git").exists():
        run(["git", "-C", str(DEST), "pull", "--ff-only"])
    else:
        if run(["git", "clone", REPO, str(DEST)]) != 0:
            print("Git clone failed. Install Git first: https://git-scm.com")
            return 1
    panel = DEST / "panel.py"
    if sys.platform.startswith("win"):
        desktop = Path.home() / "Desktop"
        ps = ("$s=New-Object -ComObject WScript.Shell;"
              "$l=$s.CreateShortcut('%s');$l.TargetPath='%s';"
              "$l.Arguments='\"%s\"';$l.WorkingDirectory='%s';$l.Save()"
              % (desktop / "Secure VPN Panel.lnk",
                 Path(sys.executable).with_name("pythonw.exe"), panel, DEST))
        subprocess.run(["powershell", "-NoProfile", "-Command", ps])
        print("Desktop shortcut created: Secure VPN Panel")
    print("Launching graphical panel...")
    subprocess.Popen([sys.executable, str(panel)], cwd=str(DEST))
    return 0

if __name__ == "__main__":
    sys.exit(main())
