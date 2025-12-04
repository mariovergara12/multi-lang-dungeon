#include <iostream>
#include <fstream>
#include <string>
#include <nlohmann/json.hpp>
#include <vector>
#include <cstdio>
#include <unistd.h>
#include <ctime>
#include <cstdlib>

using json = nlohmann::json;
using namespace std;

enum class Tile { Wall, Floor, Entrance, Treasure };

class Dungeon {
    public:
        int width;
        int height;
        std::vector<std::vector<Tile>> grid;
        std::pair<int, int> entrance;
        std::pair<int, int> treasure;

        void parseFromJSON(const json& j);
        void display();
    };

json runHaskellGenerator(int seed, int width, int height);

int main(){

    Dungeon dungeon;

    //DUNGEON RANDOMIZER (makes maze larger or smaller)
    int seed = static_cast<int>(time(nullptr));
    int width = 75;
    int height = 50;

    cout << "Calling Haskell Dungeon generator..." << endl;
    json dungeonJson;
    try {
        dungeonJson = runHaskellGenerator(seed, width, height);
    } catch (const std::exception&e) {
        cerr << "Error running Haskell generator: " << e.what() << endl;
        return 1;
    }


    try {
        dungeon.parseFromJSON(dungeonJson);
    } catch (const std::exception&e) {
        cerr << "Error running Haskell generator: " << e.what() << endl;
        return 1;
    }

    
    //ocaml Solution
    cout << "\n=== Solving maze with OCaml solver ===\n" << endl;
    cout.flush();
    
    //get the absolute path to treasure
    char cwd[1024];
    if (getcwd(cwd, sizeof(cwd)) != nullptr) {
        //we're in cpp_engine, go to treasure
        std::string parent_dir = std::string(cwd);
        size_t last_slash = parent_dir.find_last_of("/");
        if (last_slash != std::string::npos) {
            parent_dir = parent_dir.substr(0, last_slash);
        }
        std::string solver_cmd = "cd \"" + parent_dir + "\" && dune exec ocaml_solver/solver.exe data/maze.json 2>&1";
        int solver_ret = system(solver_cmd.c_str());
        if (solver_ret != 0) {
            cerr << "Warning: OCaml solver exited with code " << solver_ret << endl;
        }
    } else {
        //fallback to relative path
        std::string solver_cmd = "cd .. && dune exec ocaml_solver/solver.exe data/maze.json 2>&1";
        int solver_ret = system(solver_cmd.c_str());
        if (solver_ret != 0) {
            cerr << "Warning: OCaml solver exited with code " << solver_ret << endl;
        }
    }

    return 0;
}

void Dungeon::parseFromJSON(const json& j){
    width = j["width"];
    height = j["height"];
    grid.resize(height, std::vector<Tile>(width, Tile::Floor));

    const auto& tiles = j["tiles"];
    
    //check if tiles is an array of strings (ther rows) or a flat array of single characters
    if (tiles.size() > 0 && tiles[0].is_string()) {
        std::string first = tiles[0].get<std::string>();
        
        //if first element is a long string, it's an array of row strings
        if (first.length() > 1) {
            int rowsToProcess = std::min(static_cast<int>(tiles.size()), height);
            for(int y = 0; y < rowsToProcess; y++){
                std::string row = tiles[y].get<std::string>();
                int colsToProcess = std::min(static_cast<int>(row.length()), width);
                for(int x = 0; x < colsToProcess; x++){
                    char c = row[x];
                    if(c == '#') grid[y][x] = Tile::Wall;
                    else if(c == '.') grid[y][x] = Tile::Floor;
                }
            }
        } else {
            //it's a flat array of single-character strings
            int totalTiles = width * height;
            int tilesToProcess = std::min(static_cast<int>(tiles.size()), totalTiles);
            for(int i = 0; i < tilesToProcess; i++){
                std::string tileStr = tiles[i].get<std::string>();
                if (!tileStr.empty()) {
                    char c = tileStr[0];
                    int y = i / width;
                    int x = i % width;
                    if (y < height && x < width) {
                        if(c == '#') grid[y][x] = Tile::Wall;
                        else if(c == '.') grid[y][x] = Tile::Floor;
                    }
                }
            }
        }
    }

    int ex = j["entrance"]["x"];
    int ey = j["entrance"]["y"];
    int tx = j["treasure"]["x"];
    int ty = j["treasure"]["y"];
    entrance = {ex, ey};
    treasure = {tx, ty};
    grid[ey][ex] = Tile::Entrance;
    grid[ty][tx] = Tile::Treasure;
}

void Dungeon::display(){
    for(auto& row : grid){
        for(auto tile : row){
            switch(tile){
                case Tile::Wall: cout << "#";
                break;
                case Tile::Floor: cout << ".";
                break;
                case Tile::Entrance: cout << "E";
                break;
                case Tile::Treasure: cout << "T";
                break;
            }
        }
        cout << endl;
    }
    cout << flush;  
}

json runHaskellGenerator(int seed, int width, int height){
    std::string cmd = "../bin/GenDungeon " + std::to_string(seed) +
                      " " + std::to_string(width) +
                      " " + std::to_string(height);

    int ret = system(cmd.c_str());
    if (ret != 0) {
        throw std::runtime_error("Haskell generator exited with non-zero code");
    }

    std::ifstream file("../data/maze.json");
    if (!file.is_open()) {
        throw std::runtime_error("Failed to open ../data/maze.json");
    }

    json j;
    try {
        file >> j;
    } catch (const std::exception& e) {
        throw std::runtime_error(std::string("Failed to parse maze.json: ") + e.what());
    }

    return j;
}
