# Dungeon Generator & Solver

A multi-language project that generates mazes using Haskell, displays them with C++, and solves them with OCaml.

## Project Structure

```
dungeon/
├── bin/              
│   ├── GenDungeon    # Haskell maze generator
│   ├── dungeon       # C++ display engine
│   └── solver        # OCaml pathfinder
├── data/             
│   └── maze.json     
├── src/
│   ├── haskell/      
│   ├── cpp/          
│   └── ocaml/        
├── rebuild.sh        
└── run.sh            
```

## Building

To build all components:

```bash
./rebuild.sh
```

This will:
1. Build the Haskell generator (`GenDungeon`)
2. Build the C++ engine (`dungeon`)
3. Build the OCaml solver (`solver`)
4. Copy all executables to `bin/`

## Running

To run the complete pipeline:

```bash
./run.sh
```

This will:
1. Generate a maze using Haskell
2. Display the maze using C++
3. Automatically solve the maze using OCaml and show the path

## Manual Usage

You can also run components individually:

```bash
# Generate a maze
./bin/GenDungeon <seed> <width> <height>

# Display a maze (from cpp_engine directory)
cd cpp_engine
../bin/dungeon

# Solve a maze
dune exec ocaml_solver/solver.exe data/maze.json
```

## Requirements

- GHC (Haskell compiler)
- Cabal (Haskell build tool)
- G++ (C++ compiler with C++17 support)
- OCaml
- Dune (OCaml build tool)
- nlohmann/json (C++ JSON library)
- yojson (OCaml JSON library)

## Notes

- The maze JSON file is stored in `data/maze.json`
- All executables are in `bin/` for easy access
- The C++ program automatically calls the OCaml solver after displaying the maze


