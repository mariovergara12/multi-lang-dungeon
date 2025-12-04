open Yojson.Basic.Util

type cell = Wall | Floor | Entrance | Treasure | Monster

type maze = {
  width : int;
  height : int;
  grid : cell array array;
  entrance : int * int;
  treasure : int * int;
}

(* parse json and build maze *)
let parse_maze json =
  let width = json |> member "width" |> to_int in
  let height = json |> member "height" |> to_int in
  let tiles = json |> member "tiles" |> to_list |> List.map to_string in
  let ex = json |> member "entrance" |> member "x" |> to_int in
  let ey = json |> member "entrance" |> member "y" |> to_int in
  let tx = json |> member "treasure" |> member "x" |> to_int in
  let ty = json |> member "treasure" |> member "y" |> to_int in
  
  let grid = Array.make_matrix height width Floor in
  
  (* parse the tiles *)
  List.iteri (fun y row_str ->
    String.iteri (fun x c ->
      grid.(y).(x) <- if c = '#' then Wall else Floor
    ) row_str
  ) tiles;
  
  (* parse monsters and place them on the grid *)
  let monsters = try json |> member "monsters" |> to_list with _ -> [] in
  List.iter (fun monster_json ->
    let mx = monster_json |> member "x" |> to_int in
    let my = monster_json |> member "y" |> to_int in
    if mx >= 0 && mx < width && my >= 0 && my < height then
      grid.(my).(mx) <- Monster
  ) monsters;
  
  grid.(ey).(ex) <- Entrance;
  grid.(ty).(tx) <- Treasure;
  
  { width; height; grid; entrance = (ex, ey); treasure = (tx, ty) }

(* get neighbors of a cell to avoid walls and monsters *)
let neighbors maze (x, y) =
  let candidates = [(x+1, y); (x-1, y); (x, y+1); (x, y-1)] in
  List.filter (fun (nx, ny) ->
    nx >= 0 && nx < maze.width && 
    ny >= 0 && ny < maze.height &&
    let cell = maze.grid.(ny).(nx) in
    cell = Floor || cell = Treasure || cell = Entrance
    (* Avoid: Wall and Monster *)
  ) candidates

(* BFS to find path from e to t *)
let find_path maze =
  let visited = Hashtbl.create (maze.width * maze.height) in
  let parent = Hashtbl.create (maze.width * maze.height) in
  let queue = Queue.create () in
  
  Queue.add maze.entrance queue;
  Hashtbl.add visited maze.entrance true;
  
  let rec bfs () =
    if Queue.is_empty queue then None
    else
      let current = Queue.pop queue in
      if current = maze.treasure then (
        (* reconstruct path from t back to e *)
        let path = ref [] in
        let rec build_path pos =
          path := pos :: !path;
          if pos = maze.entrance then
            ()  (* stop at entrance *)
          else if Hashtbl.mem parent pos then
            build_path (Hashtbl.find parent pos)
          else
            ()  (* stop if no parent found *)
        in
        build_path maze.treasure;
        Some (List.rev !path)
      ) else (
        List.iter (fun neighbor ->
          if not (Hashtbl.mem visited neighbor) then (
            Hashtbl.add visited neighbor true;
            Hashtbl.add parent neighbor current;
            Queue.add neighbor queue
          )
        ) (neighbors maze current);
        bfs ()
      )
  in
  bfs ()

(* ansi color codes for terminal *)
let ansi_green = "\027[32m"
let ansi_yellow = "\027[33m"
let ansi_cyan = "\027[36m"
let ansi_red = "\027[31m"
let ansi_reset = "\027[0m"
let ansi_bold = "\027[1m"

(* show path clearly with different character and colors *)
let display_maze maze path_opt =
  let path_set = match path_opt with
    | Some path -> 
        List.fold_left (fun acc pos -> 
          if pos <> maze.entrance && pos <> maze.treasure then
            Hashtbl.add acc pos true;
          acc
        ) (Hashtbl.create (maze.width * maze.height)) path
    | None -> Hashtbl.create 0
  in
  
  Printf.printf "%s=== DUNGEON MAP ===%s\n\n" ansi_bold ansi_reset;
  
  for y = 0 to maze.height - 1 do
    for x = 0 to maze.width - 1 do
      let cell = maze.grid.(y).(x) in
      let (ch, color) = match cell with
        | Wall -> ('#', ansi_reset)
        | Floor -> 
            if Hashtbl.mem path_set (x, y) then 
              ('+', ansi_green)
            else 
              ('.', ansi_reset)
        | Entrance -> ('E', ansi_cyan)
        | Treasure -> ('T', ansi_yellow)
        | Monster -> ('M', ansi_red)
      in
      Printf.printf "%s%c%s" color ch ansi_reset
    done;
    print_newline ()
  done;
  
  match path_opt with
  | Some path -> 
      Printf.printf "\n%sPath found!%s Length: %s%d%s steps\n" 
        ansi_bold ansi_reset ansi_green (List.length path - 1) ansi_reset;
      Printf.printf "%sLegend:%s # = Wall, . = Floor, %s+%s = Path, %sE%s = Entrance, %sT%s = Treasure, %sM%s = Monster\n"
        ansi_bold ansi_reset ansi_green ansi_reset ansi_cyan ansi_reset ansi_yellow ansi_reset ansi_red ansi_reset
  | None -> 
      Printf.printf "\n%sNo path found!%s\n" ansi_red ansi_reset

(* main function *)
let () =
  if Array.length Sys.argv < 2 then (
    Printf.eprintf "Usage: %s <maze.json>\n" Sys.argv.(0);
    exit 1
  ) else (
    let filename = Sys.argv.(1) in
    let json = Yojson.Basic.from_file filename in
    let maze = parse_maze json in
    let path = find_path maze in
    display_maze maze path
  )