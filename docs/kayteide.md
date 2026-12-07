# KayteIDE

KayteIDE is the editor for Kayte. It's a separate Qt 6 / C++17 project with its own repository: https://github.com/ringsce/kayteide

It does editing with VB-style syntax highlighting, open / save / save as, and a file properties dialog. The Build, Run, Clean and Debug actions are placeholders for now.

To build it you need CMake 3.16+, a C++17 compiler and Qt 6 (`brew install qt@6` on macOS, `qt6-base-dev` on Debian/Ubuntu):

```bash
git clone https://github.com/ringsce/kayteide.git
cd kayteide
cmake -B build
cmake --build build --parallel
./build/bin/KayteIDE
```

Setup details and the license are in that repository.
