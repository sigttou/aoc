(* --- Day 11: Sprawling Warehouse ---
 * https://adventofcode.com/2026/day/11
 *)

(* a two-instruction accumulator machine:
 *   acc = acc + X   /   acc = X - acc
 * either optionally guarded by "if acc < Y" / "if acc > Y"
 * (the guard is evaluated against the accumulator before the instruction). *)

type cond = NoCond | Lt of int | Gt of int
type instr = { x : int; minus : bool; cond : cond }

let parse_line (line : string) : instr =
  let body, cond =
    match Util.cut line " if acc " with
    | body, Some rest ->
        let op, y = Util.split2 rest " " in
        let c =
          match op with
          | "<" -> Lt (int_of_string y)
          | _ -> Gt (int_of_string y)
        in
        (body, c)
    | body, None -> (body, NoCond)
  in
  let _, body = Util.split2 body " = " in
  (* drop the leading "acc" *)
  let x, minus =
    if String.starts_with ~prefix:"acc + " body then
      (int_of_string (String.sub body 6 (String.length body - 6)), false)
    else (
      assert (String.ends_with ~suffix:" - acc" body);
      (int_of_string (String.sub body 0 (String.length body - 6)), true))
  in
  { x; minus; cond }

let run (prog : instr array) (start : int) : int =
  let acc = ref start in
  Array.iter
    (fun ins ->
      let blocked =
        match ins.cond with
        | NoCond -> false
        | Lt y -> not (!acc < y)
        | Gt y -> not (!acc > y)
      in
      if not blocked then
        acc := if ins.minus then ins.x - !acc else !acc + ins.x)
    prog;
  !acc

let parse (input : string) : instr array =
  Util.lines input |> Array.of_list |> Array.map parse_line

let part1 (input : string) : string = string_of_int (run (parse input) 2026)

(* part 2: count every starting accumulator value that ends at 2026.
 * running the program backward from 2026, the preimage set stays a union of
 * integer intervals: unguarded steps are shifts/reflections, guarded steps
 * split into "instruction ran" (clip + shift/reflect) and "instruction
 * skipped" (clip). count the covered integers. *)
module Iv = struct
  type t = (int * int) list

  let merge (ivs : (int * int) list) : t =
    let ivs = List.sort compare ivs in
    let rec go acc = function
      | [] -> List.rev acc
      | (a, b) :: rest -> (
          match acc with
          | (c, d) :: acc2 when a <= d + 1 ->
              go ((min a c, max b d) :: acc2) rest
          | _ -> go ((a, b) :: acc) rest)
    in
    go [] ivs

  let clip_low lo (ivs : t) : t =
    List.filter (fun (_, b) -> b >= lo) ivs
    |> List.map (fun (a, b) -> (max a lo, b))

  let clip_high hi (ivs : t) : t =
    List.filter (fun (a, _) -> a <= hi) ivs
    |> List.map (fun (a, b) -> (a, min b hi))

  let shift x (ivs : t) : t = List.map (fun (a, b) -> (a - x, b - x)) ivs
  let reflect x (ivs : t) : t = List.map (fun (a, b) -> (x - b, x - a)) ivs

  let size (ivs : t) : int =
    List.fold_left (fun acc (a, b) -> acc + (b - a + 1)) 0 ivs
end

let part2 (input : string) : string =
  let prog = Array.of_list (List.rev (Array.to_list (parse input))) in
  let ivs = ref [ (2026, 2026) ] in
  Array.iter
    (fun ins ->
      let { x; minus; cond } = ins in
      match cond with
      | NoCond -> ivs := if minus then Iv.reflect x !ivs else Iv.shift x !ivs
      | Lt y ->
          let run, skip =
            if minus then
              (* pre = x - acc; guard pre < y <=> acc > x - y *)
              (Iv.reflect x (Iv.clip_low (x - y + 1) !ivs), Iv.clip_low y !ivs)
            else
              (* pre = acc + x; guard pre < y <=> acc < y - x *)
              (Iv.shift x (Iv.clip_high (y + x - 1) !ivs), Iv.clip_low y !ivs)
          in
          ivs := Iv.merge (run @ skip)
      | Gt y ->
          let run, skip =
            if minus then
              (* pre = x - acc; guard pre > y <=> acc < x - y *)
              (Iv.reflect x (Iv.clip_high (x - y - 1) !ivs), Iv.clip_high y !ivs)
            else
              (* pre = acc + x; guard pre > y <=> acc > y - x *)
              (Iv.shift x (Iv.clip_low (y + x + 1) !ivs), Iv.clip_high y !ivs)
          in
          ivs := Iv.merge (run @ skip))
    prog;
  string_of_int (Iv.size !ivs)
