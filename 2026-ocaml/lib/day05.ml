(* --- Day 5: Rhythmic Factory ---
 * https://adventofcode.com/2026/day/5
 *)

(* BFS from 0 over the button ops to depth 3; sum the distinct values. *)
type button =
  | Append of int
  | Mul of int
  | Div of int
  | Replace of int * int
  | Oct
  | Bksp

let parse_button (s : string) : button =
  if s = "oct" then Oct
  else if s = "bksp" then Bksp
  else if String.length s > 0 && s.[0] = '*' then
    Mul (int_of_string (String.sub s 1 (String.length s - 1)))
  else if String.length s > 0 && s.[0] = '/' then
    Div (int_of_string (String.sub s 1 (String.length s - 1)))
  else
    match String.index_opt s '>' with
    | None -> Append (int_of_string s)
    | Some i ->
        (* s = "A->B"; '>' at index i, so A = s[.. i-1] *)
        Replace
          ( int_of_string (String.sub s 0 (i - 1)),
            int_of_string (String.sub s (i + 1) (String.length s - i - 1)) )

(* replace every occurrence of [a] with [b] in [s] *)
let replace_all (s : string) (a : string) (b : string) : string =
  let buf = Buffer.create (String.length s) in
  let alen = String.length a and n = String.length s in
  let rec go i =
    if i >= n then ()
    else if i + alen <= n && String.sub s i alen = a then (
      Buffer.add_string buf b;
      go (i + alen))
    else (
      Buffer.add_char buf s.[i];
      go (i + 1))
  in
  go 0;
  Buffer.contents buf

let apply (btn : button) (v : int) : int =
  match btn with
  | Append a -> if v = 0 then a else (v * 10) + a
  | Mul a -> v * a
  | Div a -> v / a
  | Oct -> int_of_string (Printf.sprintf "%o" v)
  | Bksp -> v / 10
  | Replace (a, b) ->
      int_of_string
        (replace_all (string_of_int v) (string_of_int a) (string_of_int b))

let buttons (input : string) : button list =
  input |> String.trim |> String.split_on_char ' '
  |> List.filter (fun t -> t <> "")
  |> List.filter_map (fun t ->
      if String.length t < 3 then None (* drop empties/newline only *)
      else Some (parse_button (String.sub t 1 (String.length t - 2))))

let part1 (input : string) : string =
  let btns = buttons input in
  let seen = Hashtbl.create 512 in
  Hashtbl.replace seen 0 ();
  let frontier = ref [ 0 ] in
  for _ = 1 to 3 do
    let next =
      List.concat_map
        (fun v ->
          List.filter_map
            (fun b ->
              let w = apply b v in
              if Hashtbl.mem seen w then None
              else (
                Hashtbl.replace seen w ();
                Some w))
            btns)
        !frontier
    in
    frontier := next
  done;
  let total = Hashtbl.fold (fun v () acc -> acc + v) seen 0 in
  string_of_int total

(* part 2: unlimited presses, but the screen caps at four digits — a button
 * that would exceed it does nothing. fixpoint over all displayable values. *)
let part2 (input : string) : string =
  let btns = buttons input in
  let seen = Hashtbl.create 1024 in
  Hashtbl.replace seen 0 ();
  let rec fix () =
    let changed = ref false in
    for v = 0 to 9999 do
      if Hashtbl.mem seen v then
        List.iter
          (fun b ->
            let w = apply b v in
            if w <= 9999 && not (Hashtbl.mem seen w) then (
              Hashtbl.replace seen w ();
              changed := true))
          btns
    done;
    if !changed then fix ()
  in
  fix ();
  string_of_int (Hashtbl.fold (fun v () acc -> acc + v) seen 0)
