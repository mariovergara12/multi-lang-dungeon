#!/bin/bash

set -e  # Exit on error

# Check if executables exist
if [ ! -f "bin/dungeon" ]; then
    echo "Error: bin/dungeon not found. Run ./rebuild.sh first."
    exit 1
fi

if [ ! -f "bin/GenDungeon" ]; then
    echo "Error: bin/GenDungeon not found. Run ./rebuild.sh first."
    exit 1
fi

# Ensure data directory exists
mkdir -p data

echo "=== Running Dungeon Generator and Solver ==="
echo ""

# Run the C++ program which will:
cd cpp_engine
../bin/dungeon
cd ..

echo ""
echo "=== Done! ==="


