(* Every day module must expose this shape so the runner can use it as-is. *)
module type S = sig
  val part1 : string -> string
  val part2 : string -> string
end

let read_file path = In_channel.with_open_bin path In_channel.input_all
let input_path day = Printf.sprintf "data/inputs/%02d.txt" day
let example_path day = Printf.sprintf "data/examples/%02d.txt" day

(* input as non-empty lines *)
let lines (input : string) : string list =
  input |> String.split_on_char '\n' |> List.filter (fun l -> l <> "")

let int_list input =
  input |> lines
  |> List.filter_map (fun line ->
      match String.trim line with "" -> None | l -> Some (int_of_string l))

(* increment a counter in a Hashtbl *)
let bump (tbl : ('k, int) Hashtbl.t) (k : 'k) : unit =
  Hashtbl.replace tbl k
    (match Hashtbl.find_opt tbl k with Some n -> n + 1 | None -> 1)

(* Hashtbl-as-set *)
let set_of (items : 'a list) : ('a, unit) Hashtbl.t =
  let s = Hashtbl.create 1024 in
  List.iter (fun x -> Hashtbl.replace s x ()) items;
  s

(* split [s] at the first occurrence of [sep] *)
let cut (s : string) (sep : string) : string * string option =
  let n = String.length s and m = String.length sep in
  let rec go i =
    if i + m > n then (s, None)
    else if String.sub s i m = sep then
      (String.sub s 0 i, Some (String.sub s (i + m) (n - i - m)))
    else go (i + 1)
  in
  go 0

(* like [cut], but fails when [sep] is absent *)
let split2 (s : string) (sep : string) : string * string =
  match cut s sep with
  | a, Some b -> (a, b)
  | _ -> invalid_arg ("missing '" ^ sep ^ "' in: " ^ s)

(* first [n] elements of a list *)
let rec take (n : int) (l : 'a list) : 'a list =
  if n <= 0 then []
  else match l with [] -> [] | x :: rest -> x :: take (n - 1) rest

(* input as a character grid *)
let grid (input : string) : char array array =
  lines input |> Array.of_list |> Array.map String.to_seq
  |> Array.map Array.of_seq

(* integer square root: largest r with r*r <= x *)
let isqrt (x : int) : int =
  let rec fix r =
    if r * r > x then fix (r - 1)
    else if (r + 1) * (r + 1) <= x then fix (r + 1)
    else r
  in
  fix (int_of_float (sqrt (float_of_int x)))
