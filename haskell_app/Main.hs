{-# LANGUAGE DeriveGeneric #-}

import System.Random (mkStdGen, randomR, StdGen)
import System.Environment (getArgs)
import Data.Aeson (ToJSON, encode)
import GHC.Generics (Generic)
import qualified Data.ByteString.Lazy.Char8 as B
import System.Exit (die)
import qualified Data.Set as S
import Data.List (foldl')
import Control.Monad (replicateM)
import System.Random (randomRIO)

type Pos = (Int, Int)

-- generate dungeon/maze structure w/ rooms and corridors
generateDungeon :: Int -> Int -> StdGen -> (S.Set Pos, StdGen)
generateDungeon w h gen0 = 
    let -- generate random rooms
        numRooms = max 5 ((w * h) `div` 250)
        (rooms, gen1) = generateRooms w h numRooms gen0
        
        -- carve out the rooms
        roomCells = S.unions $ map carveRoom rooms
        
        -- connect rooms with corridors
        (corridors, gen2) = connectRooms w h rooms gen1
        
        -- add some random passages
        (extraPassages, gen3) = addRandomPassages w h (S.union roomCells corridors) gen2
        
        allPassages = S.union roomCells (S.union corridors extraPassages)
    in (allPassages, gen3)

-- room types: (x, y, width, height)
type Room = (Int, Int, Int, Int)

-- generate random rooms that don't overlap too much
generateRooms :: Int -> Int -> Int -> StdGen -> ([Room], StdGen)
generateRooms w h 0 gen = ([], gen)
generateRooms w h n gen =
    let (roomW, gen1) = randomR (5, 10) gen  
        (roomH, gen2) = randomR (5, 10) gen1  
        maxX = max 2 (w - roomW - 2)
        maxY = max 2 (h - roomH - 2)
        (x, gen3) = if maxX > 2 then randomR (2, maxX) gen2 else (2, gen2)
        (y, gen4) = if maxY > 2 then randomR (2, maxY) gen3 else (2, gen3)
        room = (x, y, roomW, roomH)
        (rest, gen5) = generateRooms w h (n-1) gen4
    in (room : rest, gen5)

-- carve out a room (make it floor)
carveRoom :: Room -> S.Set Pos
carveRoom (x, y, w, h) = S.fromList [(x+i, y+j) | i <- [0..w-1], j <- [0..h-1]]

-- connect rooms with corridors
connectRooms :: Int -> Int -> [Room] -> StdGen -> (S.Set Pos, StdGen)
connectRooms _ _ [] gen = (S.empty, gen)
connectRooms _ _ [_] gen = (S.empty, gen)
connectRooms w h (r1:r2:rest) gen =
    let (cx1, cy1) = roomCenter r1
        (cx2, cy2) = roomCenter r2
        -- Create L-shaped corridor (wider, 2-4 cells wide)
        (corridor, gen') = createWideCorridor w h (cx1, cy1) (cx2, cy2) gen
        (moreCorridors, gen'') = connectRooms w h (r2:rest) gen'
    in (S.union corridor moreCorridors, gen'')

roomCenter :: Room -> Pos
roomCenter (x, y, w, h) = (x + w `div` 2, y + h `div` 2)

-- create a wide corridor between two points (L-shaped)
createWideCorridor :: Int -> Int -> Pos -> Pos -> StdGen -> (S.Set Pos, StdGen)
createWideCorridor w h (x1, y1) (x2, y2) gen =
    let (wide, gen') = randomR (2, 4) gen
        -- horizontal part (from x1 to x2, at y1)
        hStart = min x1 x2
        hEnd = max x1 x2
        hYStart = max 0 (y1 - wide `div` 2)
        hYEnd = min (h-1) (y1 + wide `div` 2)
        hCells = S.fromList [(x, y) | x <- [hStart .. hEnd],
                                      y <- [hYStart .. hYEnd]]
        -- vertical part (from y1 to y2, at x2)
        vStart = min y1 y2
        vEnd = max y1 y2
        vXStart = max 0 (x2 - wide `div` 2)
        vXEnd = min (w-1) (x2 + wide `div` 2)
        vCells = S.fromList [(x, y) | x <- [vXStart .. vXEnd],
                                      y <- [vStart .. vEnd]]
    in (S.union hCells vCells, gen')

-- add random passages
addRandomPassages :: Int -> Int -> S.Set Pos -> StdGen -> (S.Set Pos, StdGen)
addRandomPassages w h existing gen0 =
    let numPassages = (w + h) `div` 10  
        (passages, gen') = addPassages w h existing numPassages gen0
    in (passages, gen')

addPassages :: Int -> Int -> S.Set Pos -> Int -> StdGen -> (S.Set Pos, StdGen)
addPassages w h existing 0 gen = (S.empty, gen)
addPassages w h existing n gen =
    let (x, gen1) = randomR (2, w-3) gen
        (y, gen2) = randomR (2, h-3) gen1
        (len, gen3) = randomR (4, 12) gen2  -- this helps make longer passages
        (dir, gen4) = randomR (0, 3) gen3
        (wide, gen5) = randomR (1, 2) gen4  -- this helps make wider passages
        newCells = case dir of
            0 -> S.fromList [(x+i, y+j) | i <- [0..len-1], j <- [-wide..wide], 
                                        x+i < w-1, x+i > 0, y+j < h-1, y+j > 0]  -- horizontal
            1 -> S.fromList [(x+i, y+j) | i <- [-wide..wide], j <- [0..len-1],
                                        x+i < w-1, x+i > 0, y+j < h-1, y+j > 0]  -- vertical
            2 -> S.fromList [(x-i, y+j) | i <- [0..len-1], j <- [-wide..wide],
                                        x-i > 0, x-i < w-1, y+j < h-1, y+j > 0]  -- left
            _ -> S.fromList [(x+i, y-j) | i <- [-wide..wide], j <- [0..len-1],
                                        x+i < w-1, x+i > 0, y-j > 0, y-j < h-1]  -- up
        (more, gen6) = addPassages w h (S.union existing newCells) (n-1) gen5
    in (S.union newCells more, gen6)

-- convert set of passages to actual grid rows
buildGrid :: Int -> Int -> S.Set Pos -> [[Char]]
buildGrid w h passages = [[ if (x,y) `S.member` passages then '.' else '#' | x <- [0..w-1]] | y <- [0..h-1]]

-- make unique random indices for the monsters
generateUniqueIndices :: Int -> Int -> StdGen -> [Int] -> ([Int], StdGen)
generateUniqueIndices 0 _ gen acc = (acc, gen)
generateUniqueIndices n maxIdx gen acc =
    let (idx, gen') = randomR (0, maxIdx - 1) gen
    in if idx `elem` acc
       then generateUniqueIndices n maxIdx gen' acc
       else generateUniqueIndices (n-1) maxIdx gen' (idx : acc)

-- json record types

data Position = Position { x :: Int, y :: Int } deriving (Show, Generic)
instance ToJSON Position

data Dungeon = Dungeon {
    width :: Int,
    height :: Int,
    tiles :: [[Char]],
    entrance :: Position,
    treasure :: Position,
    monsters :: [Position]
} deriving (Show, Generic)
instance ToJSON Dungeon

-- main: args: seed width height
main :: IO ()
main = do
    args <- getArgs
    if length args < 3
        then die "Usage: GenDungeon <seed> <width> <height>"
        else return ()
    let seed = read (args !! 0) :: Int
        w = read (args !! 1) :: Int
        h = read (args !! 2) :: Int
        gen = mkStdGen seed
        (passages, gen') = generateDungeon w h gen

    -- get the list of all floor positions for placing E and T
    let floorPositions = [(x, y) | x <- [0..w-1], y <- [0..h-1], 
                                 (x, y) `S.member` passages]
    
    -- manhattan distance function
    let manhattanDist (x1, y1) (x2, y2) = abs (x1 - x2) + abs (y1 - y2)
    
    -- calculate minimum distance threshold w/ some randomness
    let (distMultiplier, gen4) = randomR (30, 50) gen'  
        minDistance = ((w + h) * distMultiplier) `div` 100  
    
    -- make sure entrance and treasure are far apart inside the maze sometimes
    let (entranceIdx, gen5) = if null floorPositions 
                              then (0, gen4)
                              else randomR (0, length floorPositions - 1) gen4
        entrancePos = if null floorPositions then (1, 1) else floorPositions !! entranceIdx
        
        -- filter positions that are far from entrance
        farPositions = filter (\pos -> manhattanDist entrancePos pos >= minDistance) floorPositions
        
        -- if no far positions, use all positions except entrance
        candidates = if null farPositions 
                     then filter (/= entrancePos) floorPositions
                     else farPositions
        
        (treasureIdx, gen6) = if null candidates
                              then (0, gen5)
                              else randomR (0, length candidates - 1) gen5
        treasurePos = if null candidates then (w-2, h-2) 
                      else candidates !! treasureIdx
    
    let cleanGrid = [[ if (x,y) `S.member` passages then '.' else '#' 
                      | x <- [0..w-1]] | y <- [0..h-1]]
    
    -- place monsters randomly on floor tiles
    let monsterPositions = filter (\pos -> pos /= entrancePos && pos /= treasurePos) floorPositions
        numMonsters = min ((w * h) `div` 150) (length monsterPositions)  
        (monsterIndices, gen7) = generateUniqueIndices numMonsters (length monsterPositions) gen6 []
        monsters = map (monsterPositions !!) monsterIndices
    
    let dungeon = Dungeon w h cleanGrid (Position (fst entrancePos) (snd entrancePos)) 
                          (Position (fst treasurePos) (snd treasurePos))
                          (map (\(x,y) -> Position x y) monsters)

    -- writes to data/maze.json relative to project root
    B.writeFile "../data/maze.json" (encode dungeon)