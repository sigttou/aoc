(* --- Day 3: Foggy Forest ---
 * https://adventofcode.com/2026/day/3
 *)

let rows (input : string) : string array =
  input |> String.split_on_char '\n'
  |> List.filter (fun l -> l <> "")
  |> Array.of_list

let grid (rows : string array) : bool array array =
  Array.map
    (fun row -> Array.init (String.length row) (fun j -> row.[j] = '#'))
    rows

(* aligned square = (top row a, height d, left col j); check corners *)
let count_aligned (g : bool array array) : int =
  let r = Array.length g and c = Array.length g.(0) in
  let count = ref 0 in
  for a = 0 to r - 2 do
    for b = a + 1 to r - 1 do
      let d = b - a in
      for j = 0 to c - 1 - d do
        if g.(a).(j) && g.(b).(j) && g.(a).(j + d) && g.(b).(j + d) then
          incr count
      done
    done
  done;
  !count

let part1 (input : string) : string =
  string_of_int (count_aligned (grid (rows input)))

(* trees as (row, col) coordinates *)
let trees (rows : string array) : (int * int) array =
  Array.mapi
    (fun y row ->
      row |> String.to_seqi
      |> Seq.filter_map (fun (x, ch) -> if ch = '#' then Some (y, x) else None)
      |> List.of_seq)
    rows
  |> Array.to_list |> List.concat |> Array.of_list

(* Part 2: squares at any rotation. An ordered pair (A,B) of trees is one
 * edge; rotating it by -90 degrees yields the remaining corners. Each
 * square matches exactly 4 directed edges, so divide the count by 4. *)
let part2 (input : string) : string =
  let rows = rows input in
  let r = Array.length rows and c = String.length rows.(0) in
  let trees = trees rows in
  let set = Hashtbl.create 1024 in
  Array.iter (fun tree -> Hashtbl.replace set tree ()) trees;
  let member (y, x) =
    y >= 0 && y < r && x >= 0 && x < c && Hashtbl.mem set (y, x)
  in
  let matches = ref 0 in
  Array.iter
    (fun (ay, ax) ->
      Array.iter
        (fun (by, bx) ->
          if (ay, ax) <> (by, bx) then
            let dy = by - ay and dx = bx - ax in
            (* edge rotated -90 degrees: (dy, dx) -> (dx, -dy) *)
            let ry = dx and rx = -dy in
            if member (by + ry, bx + rx) && member (ay + ry, ax + rx) then
              incr matches)
        trees)
    trees;
  string_of_int (!matches / 4)
