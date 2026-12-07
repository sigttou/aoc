(* --- Day 7: Lava Flows ---
 * https://adventofcode.com/2026/day/7
 *)

(* location statements of three forms; resolve all coordinates by fixpoint
 * iteration, then read off the SHOVEL. *)
type stmt =
  | At of string * int * int
  | From of string * int * int * string
  | Between of string * string * string

let parse (input : string) : stmt list =
  Util.lines input
  |> List.map (fun line ->
      let name, rest = Util.split2 line " is " in
      if String.starts_with ~prefix:"at " rest then
        let x, y =
          Util.split2 (String.sub rest 3 (String.length rest - 3)) ","
        in
        At (name, int_of_string x, int_of_string y)
      else if String.starts_with ~prefix:"between " rest then
        let ab = String.sub rest 8 (String.length rest - 8) in
        let a, b = Util.split2 ab " and " in
        Between (name, a, b)
      else
        let d, base = Util.split2 rest " from " in
        let dx, dy = Util.split2 d "," in
        From (name, int_of_string dx, int_of_string dy, base))

let resolve (stmts : stmt list) : (string, int * int) Hashtbl.t =
  let pos = Hashtbl.create 1024 in
  let rec fix () =
    let changed = ref false in
    List.iter
      (fun s ->
        match s with
        | At (n, x, y) ->
            if not (Hashtbl.mem pos n) then (
              Hashtbl.replace pos n (x, y);
              changed := true)
        | From (n, dx, dy, base) -> (
            match (Hashtbl.find_opt pos n, Hashtbl.find_opt pos base) with
            | None, Some (bx, by) ->
                Hashtbl.replace pos n (bx + dx, by + dy);
                changed := true
            | _ -> ())
        | Between (n, a, b) -> (
            match
              ( Hashtbl.find_opt pos n,
                Hashtbl.find_opt pos a,
                Hashtbl.find_opt pos b )
            with
            | None, Some (ax, ay), Some (bx, by) ->
                Hashtbl.replace pos n ((ax + bx) / 2, (ay + by) / 2);
                changed := true
            | _ -> ()))
      stmts;
    if !changed then fix ()
  in
  fix ();
  pos

let part1 (input : string) : string =
  let pos = resolve (parse input) in
  match Hashtbl.find_opt pos "SHOVEL" with
  | Some (x, y) -> Printf.sprintf "%d,%d" x y
  | None -> failwith "SHOVEL not resolvable"

(* part 2: the barrel is under "the giant X" — the location named X.
 * Its constraints only close as a *system* (cycles of midpoints/offsets),
 * so solve the linear system. Every statement gives rows with identical
 * structure per axis:
 *   at        n = c
 *   from      n - base = d
 *   between   2n - a - b = 0
 * Gaussian elimination with partial pivoting on the shared coefficient
 * matrix, then back-substitution for both axes; unconstrained columns are
 * free and take 0 (the system is consistent but rank-deficient). *)
let part2 (input : string) : string =
  let stmts = parse input in
  let names =
    List.fold_left
      (fun acc s ->
        match s with
        | At (n, _, _) -> n :: acc
        | From (n, _, _, b) -> n :: b :: acc
        | Between (n, a, b) -> n :: a :: b :: acc)
      [] stmts
    |> List.sort_uniq compare
  in
  let indexed = List.mapi (fun i n -> (n, i)) names in
  let var n =
    let rec find = function
      | [] -> invalid_arg ("unknown name " ^ n)
      | (n', i) :: rest -> if n' = n then i else find rest
    in
    find indexed
  in
  let v = List.length names in
  let rows = List.length stmts in
  (* augmented matrix: [A | rhs_x | rhs_y] *)
  let m = Array.make_matrix rows (v + 2) 0.0 in
  List.iteri
    (fun r s ->
      match s with
      | At (n, x, y) ->
          m.(r).(var n) <- 1.0;
          m.(r).(v) <- float_of_int x;
          m.(r).(v + 1) <- float_of_int y
      | From (n, dx, dy, b) ->
          m.(r).(var n) <- 1.0;
          m.(r).(var b) <- -1.0;
          m.(r).(v) <- float_of_int dx;
          m.(r).(v + 1) <- float_of_int dy
      | Between (n, a, b) ->
          m.(r).(var n) <- 2.0;
          m.(r).(var a) <- m.(r).(var a) -. 1.0;
          m.(r).(var b) <- m.(r).(var b) -. 1.0)
    stmts;
  (* forward elimination, partial pivoting; all-zero columns are free vars *)
  let pivot_of = Array.make v (-1) in
  let row = ref 0 in
  for col = 0 to v - 1 do
    let best = ref !row in
    for r = !row + 1 to rows - 1 do
      if Float.abs m.(r).(col) > Float.abs m.(!best).(col) then best := r
    done;
    if Float.abs m.(!best).(col) > 1e-9 then (
      let tmp = m.(!row) in
      m.(!row) <- m.(!best);
      m.(!best) <- tmp;
      for r = !row + 1 to rows - 1 do
        let f = m.(r).(col) /. m.(!row).(col) in
        if f <> 0.0 then
          for c = col to v + 1 do
            m.(r).(c) <- m.(r).(c) -. (f *. m.(!row).(c))
          done
      done;
      pivot_of.(col) <- !row;
      incr row)
  done;
  (* back substitution for both axes; free columns stay 0 *)
  let sx = Array.make v 0.0 and sy = Array.make v 0.0 in
  for col = v - 1 downto 0 do
    match pivot_of.(col) with
    | -1 -> ()
    | r ->
        let sxx = ref 0.0 and syy = ref 0.0 in
        for c = col + 1 to v - 1 do
          sxx := !sxx +. (m.(r).(c) *. sx.(c));
          syy := !syy +. (m.(r).(c) *. sy.(c))
        done;
        sx.(col) <- (m.(r).(v) -. !sxx) /. m.(r).(col);
        sy.(col) <- (m.(r).(v + 1) -. !syy) /. m.(r).(col)
  done;
  (* verify the solution satisfies every statement *)
  let check rx ry =
    if Float.abs rx > 1e-3 || Float.abs ry > 1e-3 then
      failwith "solve check failed"
  in
  List.iter
    (fun s ->
      match s with
      | At (n, cx, cy) ->
          check (sx.(var n) -. float_of_int cx) (sy.(var n) -. float_of_int cy)
      | From (n, dx, dy, b) ->
          check
            (sx.(var n) -. sx.(var b) -. float_of_int dx)
            (sy.(var n) -. sy.(var b) -. float_of_int dy)
      | Between (n, a, b) ->
          check
            ((2.0 *. sx.(var n)) -. sx.(var a) -. sx.(var b))
            ((2.0 *. sy.(var n)) -. sy.(var a) -. sy.(var b)))
    stmts;
  Printf.sprintf "%d,%d"
    (int_of_float (Float.round sx.(var "X")))
    (int_of_float (Float.round sy.(var "X")))
