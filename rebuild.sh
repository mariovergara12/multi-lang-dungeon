#!/bin/bash

set -e  # Exits on error

echo "=== Building Haskell generator ==="
cabal build

# Copies the built executable to bin/
HASKELL_EXE=$(find dist-newstyle -name "dungeon" -type f | head -1)
if [ -z "$HASKELL_EXE" ]; then
    echo "Error: Could not find built Haskell executable"
    exit 1
fi
cp "$HASKELL_EXE" bin/GenDungeon
echo "✓ GenDungeon -> bin/GenDungeon"

echo ""
echo "=== Building C++ engine ==="
cd cpp_engine

# Try to find nlohmann/json.hpp in common locations
INCLUDE_PATHS=""
if [ -d "/opt/homebrew/include" ]; then
    INCLUDE_PATHS="-I/opt/homebrew/include"
elif [ -d "/usr/local/include" ]; then
    INCLUDE_PATHS="-I/usr/local/include"
fi

# Build with include paths
g++ -std=c++17 $INCLUDE_PATHS -o dungeon main.cpp
cp dungeon ../bin/
cd ..
echo "✓ dungeon -> bin/dungeon"

echo ""
echo "=== Building OCaml solver ==="
dune build
# Create symlink or copy to bin
if [ -f _build/default/ocaml_solver/solver.exe ]; then
    cp _build/default/ocaml_solver/solver.exe bin/solver
    echo "✓ solver -> bin/solver"
else
    echo "Warning: OCaml solver not found in _build/default/ocaml_solver/solver.exe"
fi

echo ""
echo "=== Build complete! ==="
echo "All executables are in bin/"

