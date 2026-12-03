(* --- Day 1: Dusty Shed ---
 * https://adventofcode.com/2026/day/1
 *)

let ids (input : string) : int list = Util.int_list input

(* id -> occurrence count *)
let counts (input : string) : (int * int) list =
  let tbl = Hashtbl.create 256 in
  List.iter
    (fun id ->
      Hashtbl.replace tbl id
        (match Hashtbl.find_opt tbl id with Some n -> n + 1 | None -> 1))
    (ids input);
  Hashtbl.fold (fun id n acc -> (n, id) :: acc) tbl []

(* [cmp] sorts (count, id) pairs; take the ids of the first three. *)
let product_of_extremes cmp input =
  match counts input |> List.sort_uniq cmp |> List.take 3 |> List.map snd with
  | [ a; b; c ] -> Printf.sprintf "%d" (a * b * c)
  | _ -> failwith "fewer than three distinct ids"

let part1 (input : string) : string =
  product_of_extremes (fun a b -> compare b a) input

let part2 (input : string) : string =
  product_of_extremes (fun a b -> compare a b) input
