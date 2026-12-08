(* --- Day 8: Word Pass ---
 * https://adventofcode.com/2026/day/8
 *)

type params = { seed : string; start : int; length : int }

let parse (input : string) : params =
  match Util.lines input with
  | [ seed_line; start_line; length_line ] ->
      let value line label = String.trim (snd (Util.split2 line label)) in
      {
        seed = snd (Util.split2 seed_line "Seed: ");
        start = int_of_string (value start_line "start: ");
        length = int_of_string (value length_line "length: ");
      }
  | _ -> failwith "unexpected input shape"

(* part 1: extend the seed — on step N, take the N letters starting at the
 * Nth letter (1-indexed), append them reversed — until the string covers
 * the password window [start, start+length-1] (1-indexed), then read it. *)
let simulate (seed : string) (start : int) (length : int) : string =
  let buf = Buffer.create ((4 * start) + length) in
  Buffer.add_string buf seed;
  let s = ref seed in
  let rec step n =
    if String.length !s < start + length - 1 then (
      for i = 0 to n - 1 do
        (* copy the [n] letters from position n in reverse order *)
        Buffer.add_char buf !s.[n - 1 + (n - 1 - i)]
      done;
      s := Buffer.contents buf;
      step (n + 1))
  in
  step 1;
  let password = Buffer.create length in
  for i = 0 to length - 1 do
    Buffer.add_char password !s.[start - 1 + i]
  done;
  Buffer.contents password

let part1 (input : string) : string =
  let { seed; start; length } = parse input in
  simulate seed start length

(* part 2: start is ~1e14, so no simulation. The extended string is
 * seed + B1 + B2 + ... where block n is the reversed copy of the n letters
 * starting at the nth letter of the previous string. A position p (0-based)
 * lands in the block with triangular-number bounds and maps back to an
 * earlier index; recursion bottoms out in the seed within a few hops. *)
let read_password (seed : string) (start : int) (length : int) : string =
  let l0 = String.length seed in
  let char_at p =
    let rec go p =
      if p < l0 then seed.[p]
      else
        let d = p - l0 in
        (* smallest j with j(j+1)/2 > d: block j holds [j(j-1)/2, j(j+1)/2) *)
        let j = ((Util.isqrt ((8 * d) + 1) - 1) / 2) + 1 in
        let q = d - (j * (j - 1) / 2) in
        go ((2 * j) - 2 - q)
    in
    go p
  in
  String.init length (fun i -> char_at (start - 1 + i))

let part2 (input : string) : string =
  let { seed; start; length } = parse input in
  read_password seed (start + 100000000000000) length
