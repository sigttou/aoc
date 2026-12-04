(* --- Day 4: Perilous Pier ---
 * https://adventofcode.com/2026/day/4
 *)

(* the printer repeats its instructions cyclically, so a barcode of length n
 * costs its minimal period p: the smallest p where each residue class mod p
 * holds at most one distinct non-? color. *)
let period_fits (p : int) (b : string) : bool =
  let n = String.length b in
  (* seen = the one color already required by this class, if any *)
  let rec class_ok seen i =
    i >= n
    ||
    match b.[i] with
    | '?' -> class_ok seen (i + p)
    | c -> (
        match seen with
        | None -> class_ok (Some c) (i + p)
        | Some d -> Char.equal c d && class_ok seen (i + p))
  in
  let rec all_classes k = k >= p || (class_ok None k && all_classes (k + 1)) in
  all_classes 0

let min_period (b : string) : int =
  let rec find p = if period_fits p b then p else find (p + 1) in
  find 1

let barcodes (input : string) : string list =
  input |> String.split_on_char '\n' |> List.filter (fun l -> l <> "")

let part1 (input : string) : string =
  Printf.sprintf "%d"
    (List.fold_left (fun acc b -> acc + min_period b) 0 (barcodes input))

(* part 2: the "document" is one barcode; the newlines are noise *)
let part2 (input : string) : string =
  input |> String.split_on_char '\n' |> String.concat "" |> min_period
  |> string_of_int
