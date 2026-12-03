(* --- Day 2: Fulminating Farmland ---
 * https://adventofcode.com/2026/day/2
 *)

(* Robot walks an infinite "roygbv" strip, starting at index 0 (red);
 * each instruction jumps to the next waypoint of that color. *)

let colors = "roygbv"
let residue c = String.index colors c
let mod6 x = ((x mod 6) + 6) mod 6 (* OCaml mod goes negative *)

(* distance from strip index [p] to the next waypoint of color [c] *)
let distance_to_next p c = mod6 (residue c - (p mod 6) - 1) + 1
let chars (s : string) : char list = List.init (String.length s) (String.get s)

let travel (prog : string) : int * int =
  let rec go p total = function
    | [] -> (p, total)
    | c :: rest ->
        let d = distance_to_next p c in
        go (p + d) (total + d) rest
  in
  go 0 0 (chars prog)

let part1 (input : string) : string =
  let _, total = travel (String.trim input) in
  string_of_int total

(* rearrange greedily: always take the remaining color with the longest jump *)
let part2 (input : string) : string =
  let prog = String.trim input in
  let counts = Array.make 6 0 in
  String.iter (fun c -> counts.(residue c) <- counts.(residue c) + 1) prog;
  let rec go p total n =
    if n = 0 then total
    else
      let pick = ref 0 and best = ref 0 in
      for k = 0 to 5 do
        if counts.(k) > 0 then
          let d = distance_to_next p colors.[k] in
          if d > !best then (
            best := d;
            pick := k)
      done;
      counts.(!pick) <- counts.(!pick) - 1;
      go (p + !best) (total + !best) (n - 1)
  in
  Printf.sprintf "%d" (go 0 0 (String.length prog))
